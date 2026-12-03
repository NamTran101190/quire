import PencilKit
import SwiftUI
import TutorCore

@main
struct QuireApp: App {
    @State private var model = Launch.makeModel()

    var body: some Scene {
        WindowGroup {
            root
                .tint(.indigo)
                .environment(model)
                .task { await Launch.prepare(model) }
        }
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if let clip = Launch.clip { VideoClipPreview(clip: clip, autoplay: Launch.args.contains("-autoplay")) } else { RootView() }
        #else
        RootView()
        #endif
    }
}

/// Launch options. Release builds always start normally; debug builds accept
/// `-demo` (sample data, canned model, separate store), `-stage <pdf>` (real model, separate store,
/// reads the PDF as math material on first run), `-tab <name>`, `-session <subject>`, `-courses` (with `-demo`: import the bundles in the demo store) and `-clip`.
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
        if let t = value("-tab") {  // path-math, library-language: also pick the subject
            if t.hasSuffix("-math") { model.subject = .math } else if t.hasSuffix("-language") { model.subject = .language }
        }
        if args.contains("-landscape"),
           let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        if isDemo {
            model.state = args.contains("-lessons") ? DemoData.lessonState() : DemoData.state()
            if args.contains("-review") { model.pendingImport = DemoData.pendingImport(model.state) }
            if args.contains("-courses") {  // bundles in the demo store's Courses/
                model.state.queue.removeAll { $0.subject == .language }  // start on the course, not demo items
                await model.importCourses()
                if session != nil || value("-exam") != nil || args.contains("-noCheck") { model.offerCheck = nil }
                if args.contains("-ready"), let path = LearningPath.current(.math, state: model.state),
                   let m = Exams.recommended(path, state: model.state),
                   let section = model.state.outlines[m.course]?.modules[m.module].sections.first {  // first quiz looks due
                    for k in section.skillKeys { var st = model.state.state(k); st.pKnown = 0.9; model.state.skillStates[k] = st }
                }
                if args.contains("-results"), let path = LearningPath.current(.math, state: model.state),
                   let m = Exams.recommended(path, state: model.state) {  // quiz 1 passed, quiz 2 and the exam failed
                    for (scope, right) in [(ExamScope(course: m.course, module: m.module, section: 0), 0.9),
                                           (ExamScope(course: m.course, module: m.module, section: 1), 0.5), (m, 0.6)] {
                        guard let paper = Exams.make(scope, state: model.state) else { continue }
                        let grades = Dictionary(paper.exercises.enumerated().map { i, e in
                            let ok = Double(i) < right * Double(paper.exercises.count)
                            return (e.id, Grade(score: ok ? 1 : 0, verdict: ok ? .correct : .incorrect,
                                                feedback: ok ? "" : "Answer: \(e.referenceAnswer)", errorTags: ok ? [] : ["sign-error"]))
                        }, uniquingKeysWith: { a, _ in a })
                        Exams.finish(paper, grades: grades, seconds: 300, into: &model.state, now: .now - 86_400 * 2)
                    }
                }
                if value("-lessonsAt") == "lesson" {  // skip the Big Picture videos, which the simulator cannot play
                    for unit in model.state.plans[.language]?.units ?? [] { if let c = unit.intuition { model.state.markBigPictureDone(c) } }
                }
                if value("-lessonsAt") == "paper" {  // skip Big Picture and lessons: open straight on an exercise
                    for unit in model.state.plans[.language]?.units ?? [] {
                        if let c = unit.intuition { model.state.markBigPictureDone(c) }
                        for k in unit.skillKeys { model.state.markLessonSeen(k) }
                    }
                }
            }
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
        case "progress": .progress
        case "settings": .settings
        case "path", "path-math", "path-language": .path
        case "library", "library-math", "library-language": .library
        default: nil
        }
    }
    static var session: SessionRequest? {
        value("-session").flatMap(Subject.init(rawValue:)).map { SessionRequest(subjects: [$0]) }
    }
    /// `-clip <video id> <start s> <end s>` opens the video clip preview; `-autoplay` starts it.
    static var clip: VideoClip? {
        guard let i = args.firstIndex(of: "-clip"), args.indices.contains(i + 2), let start = Int(args[i + 2]) else { return nil }
        return VideoClip(videoID: args[i + 1], start: start, end: args.indices.contains(i + 3) ? Int(args[i + 3]) : nil)
    }
    #else
    @MainActor static func demoDrawing() -> PKDrawing? { nil }
    static let autoCheck = false
    static let autoPick = false
    static let tab: AppTab? = nil
    static let session: SessionRequest? = nil
    #endif
}
