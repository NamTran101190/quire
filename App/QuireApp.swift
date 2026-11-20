import PencilKit
import SwiftUI
import TutorCore

@main
struct QuireApp: App {
    @State private var model = Launch.makeModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(.indigo)
                .environment(model)
                .task { await Launch.prepare(model) }
        }
    }
}

/// Launch options. Release builds always start normally; debug builds accept
/// `-demo` (sample data, canned model, separate store), `-stage <pdf>` (real model, separate store,
/// reads the PDF as math material on first run), `-tab <name>` and `-session <subject>`.
enum Launch {
    @MainActor static func makeModel() -> AppModel {
        #if DEBUG
        if isDemo {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("QuireDemo", isDirectory: true)
            return AppModel(store: Store(root: root), llm: DemoLLM())
        }
        if stagePath != nil {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            return AppModel(store: Store(root: support.appendingPathComponent("QuireStage", isDirectory: true)))
        }
        #endif
        return AppModel()
    }

    @MainActor static func prepare(_ model: AppModel) async {
        #if DEBUG
        if args.contains("-landscape"),
           let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        if isDemo {
            model.state = DemoData.state()
            if args.contains("-review") { model.pendingImport = DemoData.pendingImport(model.state) }
            return
        }
        if let path = stagePath {
            await model.load()
            await stage(path, into: model)
            return
        }
        #endif
        await model.load()
    }

    #if DEBUG
    static let args = ProcessInfo.processInfo.arguments
    static func value(_ flag: String) -> String? {
        args.firstIndex(of: flag).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
    }
    static var isDemo: Bool { args.contains("-demo") }
    static var stagePath: String? { value("-stage") }

    /// Read the staged PDF once, as math material, unless the staging store already has it.
    @MainActor static func stage(_ path: String, into model: AppModel) async {
        let url = URL(fileURLWithPath: path)
        let title = "Algebraic Skills"
        guard !model.state.materials.contains(where: { $0.title == title }) else { return }
        guard !model.apiKey.isEmpty else {
            model.error = "Add your Anthropic API key in Settings, then run Quire Stage again to read the staged PDF."
            return
        }
        guard let data = try? Data(contentsOf: url) else {
            model.error = "No staged PDF at \(path)."
            return
        }
        await model.readMaterial(data: data, kind: .pdf, title: title, subject: .math)
    }
    @MainActor static func demoDrawing() -> PKDrawing? { args.contains("-demoInk") ? DemoInk.drawing() : nil }
    static var autoCheck: Bool { args.contains("-autoCheck") }
    static var autoPick: Bool { args.contains("-autoPick") }
    static var tab: AppTab? {
        switch value("-tab") {
        case "library": .library
        case "progress": .progress
        case "settings": .settings
        case "plan-math": .plan(.math)
        case "plan-language": .plan(.language)
        default: nil
        }
    }
    static var session: SessionRequest? {
        value("-session").flatMap(Subject.init(rawValue:)).map { SessionRequest(subjects: [$0]) }
    }
    #else
    @MainActor static func demoDrawing() -> PKDrawing? { nil }
    static let autoCheck = false
    static let autoPick = false
    static let tab: AppTab? = nil
    static let session: SessionRequest? = nil
    #endif
}
