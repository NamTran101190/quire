import Foundation

public enum Effort: String, Sendable { case low, medium, high, xhigh, max }

/// A piece of user content sent to the model.
public enum LLMInput: Sendable {
    case text(String)
    case pdf(Data)
    case image(Data, mediaType: String)

    var json: JSONValue {
        switch self {
        case .text(let t):
            return ["type": "text", "text": .string(t)]
        case .pdf(let d):
            return ["type": "document",
                    "source": ["type": "base64", "media_type": "application/pdf", "data": .string(d.base64EncodedString())]]
        case .image(let d, let mediaType):
            return ["type": "image",
                    "source": ["type": "base64", "media_type": .string(mediaType), "data": .string(d.base64EncodedString())]]
        }
    }
}

public enum LLMError: Error, Equatable, LocalizedError {
    case missingAPIKey
    case http(status: Int, body: String)
    case api(String)
    case refused(String?)
    case truncated
    case badOutput(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey: "Add your Anthropic API key in Settings."
        case .http(let s, let b): "API error \(s): \(b.prefix(300))"
        case .api(let m): "API error: \(m)"
        case .refused(let c): "The model declined this request\(c.map { " (\($0))" } ?? "")."
        case .truncated: "The response was cut off. Try a smaller document."
        case .badOutput(let m): "Could not read the model's answer: \(m)"
        }
    }
}

/// The one thing the tutor needs from a model: JSON matching a schema.
public protocol LLMClient: Sendable {
    func structured(system: String, input: [LLMInput], schema: JSONValue, effort: Effort) async throws -> Data
}

extension LLMClient {
    func call<T: Decodable>(_ type: T.Type, system: String, input: [LLMInput], schema: JSONValue, effort: Effort) async throws -> T {
        let data = try await structured(system: system, input: input, schema: schema, effort: effort)
        do { return try JSONDecoder.llm.decode(T.self, from: data) }
        catch { throw LLMError.badOutput(String(describing: error)) }
    }
}

extension JSONDecoder {
    /// Model output uses plain `yyyy-MM-dd` dates.
    static let llm: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            if let date = DayFormat.parse(s) { return date }
            if let date = ISO8601DateFormatter().date(from: s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "bad date \(s)"))
        }
        return d
    }()
}

public enum DayFormat {
    public static func string(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
    public static func parse(_ s: String) -> Date? {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)
    }
}

/// Claude Messages API over raw HTTP (there is no official Swift SDK).
/// Streams the response so long PDF extractions don't hit request timeouts.
public struct ClaudeClient: LLMClient {
    public var apiKey: String
    public var model: String
    public var maxTokens: Int
    var session: URLSession

    public static let defaultModel = "claude-opus-5-5"
    var hasFallback: Bool { !model.hasPrefix("claude-haiku") }
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    public init(apiKey: String, model: String = ClaudeClient.defaultModel, maxTokens: Int = 32_000,
                session: URLSession = .shared) {
        self.apiKey = apiKey; self.model = model; self.maxTokens = maxTokens; self.session = session
    }

    public func request(system: String, input: [LLMInput], schema: JSONValue, effort: Effort) throws -> URLRequest {
        guard !apiKey.isEmpty else { throw LLMError.missingAPIKey }
        // Adaptive thinking is always on for this model; effort sets its depth.
        var fields: [String: JSONValue] = [
            "model": .string(model),
            "max_tokens": .number(Double(maxTokens)),
            "stream": true,
            "system": .string(system),
            "messages": [["role": "user", "content": .array(input.map(\.json))]],
            "output_config": [
                "effort": .string(effort.rawValue),
                "format": ["type": "json_schema", "schema": schema],
            ],
        ]
        // On a safety decline, the API retries on a fallback model inside the same call.
        // Haiku has no server-side fallback and rejects the field.
        if hasFallback { fields["fallbacks"] = "default" }
        let body = JSONValue.object(fields)
        var req = URLRequest(url: Self.endpoint)
        req.httpMethod = "POST"
        req.timeoutInterval = 600
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        if hasFallback { req.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta") }
        req.httpBody = try JSONEncoder().encode(body)
        return req
    }

    public func structured(system: String, input: [LLMInput], schema: JSONValue, effort: Effort) async throws -> Data {
        let req = try request(system: system, input: input, schema: schema, effort: effort)
        let (bytes, response) = try await session.bytes(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status != 200 {
            var body = ""
            for try await line in bytes.lines { body += line }
            throw LLMError.http(status: status, body: body)
        }
        var acc = StreamAccumulator()
        for try await line in bytes.lines { try acc.consume(line) }
        return try acc.finish()
    }
}

/// Collects the final JSON text from a Messages API event stream.
public struct StreamAccumulator: Sendable {
    var text = ""
    var stopReason: String?
    var refusalCategory: String?

    public init() {}

    public mutating func consume(_ line: String) throws {
        guard line.hasPrefix("data:") else { return }
        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard let data = payload.data(using: .utf8),
              let event = try? JSONDecoder().decode(JSONValue.self, from: data) else { return }
        switch event["type"]?.stringValue {
        case "content_block_start":
            // A fallback block marks a switch to the fallback model, which answers from scratch.
            if event["content_block"]?["type"]?.stringValue == "fallback" { text = "" }
        case "content_block_delta":
            if event["delta"]?["type"]?.stringValue == "text_delta",
               let t = event["delta"]?["text"]?.stringValue { text += t }
        case "message_delta":
            if let r = event["delta"]?["stop_reason"]?.stringValue { stopReason = r }
            if let c = event["delta"]?["stop_details"]?["category"]?.stringValue { refusalCategory = c }
        case "error":
            throw LLMError.api(event["error"]?["message"]?.stringValue ?? payload)
        default:
            break
        }
    }

    public func finish() throws -> Data {
        switch stopReason {
        case "refusal": throw LLMError.refused(refusalCategory)
        case "max_tokens": throw LLMError.truncated
        default: break
        }
        guard let data = text.data(using: .utf8), !text.isEmpty else { throw LLMError.badOutput("empty response") }
        return data
    }
}
