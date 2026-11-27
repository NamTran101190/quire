import Foundation

/// Saves the whole learner state as one JSON file, plus imported material files.
public actor Store {
    public let root: URL
    var stateURL: URL { root.appendingPathComponent("state.json") }
    public var materialsDir: URL { root.appendingPathComponent("materials", isDirectory: true) }

    public init(root: URL) { self.root = root }

    public static func documents() -> Store {
        Store(root: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tutor", isDirectory: true))
    }

    public func load() throws -> TutorState {
        guard FileManager.default.fileExists(atPath: stateURL.path) else { return TutorState() }
        return try Self.decoder.decode(TutorState.self, from: Data(contentsOf: stateURL))
    }

    public func save(_ state: TutorState) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Self.encoder.encode(state).write(to: stateURL, options: .atomic)
    }

    public func saveMaterial(_ data: Data, ext: String) throws -> String {
        try FileManager.default.createDirectory(at: materialsDir, withIntermediateDirectories: true)
        let name = "\(UUID().uuidString).\(ext)"
        try data.write(to: materialsDir.appendingPathComponent(name), options: .atomic)
        return name
    }

    /// Course bundles waiting in `Courses/` (copied there from the Mac or the Files app).
    public nonisolated var coursesDir: URL { root.appendingPathComponent("Courses", isDirectory: true) }

    public func courseFiles() -> [Data] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: coursesDir, includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.lastPathComponent.hasSuffix(".quire.json") }.compactMap { try? Data(contentsOf: $0) }
    }

    public func materialData(_ fileName: String) throws -> Data {
        try Data(contentsOf: materialsDir.appendingPathComponent(fileName))
    }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
