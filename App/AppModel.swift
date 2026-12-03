import Foundation
import Observation
import TutorCore

/// App-wide state and actions. Views read `state`; every change is saved.
@MainActor @Observable
final class AppModel {
    var state = TutorState()
    var apiKey: String = Keychain.read("anthropic-api-key") ?? ""
    /// Short labels for work in progress, shown as a status pill.
    var busy: [String] = []
    var error: String?
    /// Material read and waiting for the learner to review its skills.
    var pendingImport: PendingImport?
    /// Set after skills are added: offers the quick check for that subject.
    var offerCheck: Subject?

    private let store: Store
    private let llmOverride: (any LLMClient)?
    private var refilling: Set<String> = []

    init(store: Store = .documents(), llm: (any LLMClient)? = nil) {
        self.store = store
        self.llmOverride = llm
    }

    var tutor: Tutor { Tutor(llm: llmOverride ?? ClaudeClient(apiKey: apiKey)) }
    /// The model that grades answers, chosen in Settings. Kept on this iPad, not in the learner's state.
    var graderModel: GraderModel = GraderModel(rawValue: UserDefaults.standard.string(forKey: "graderModel") ?? "") ?? .sonnet {
        didSet { UserDefaults.standard.set(graderModel.rawValue, forKey: "graderModel") }
    }
    var grader: Tutor { Tutor(llm: llmOverride ?? ClaudeClient(apiKey: apiKey, model: graderModel.rawValue)) }
    /// Reading a whole book at high effort can pass 32,000 output tokens, thinking included.
    var reader: Tutor { Tutor(llm: llmOverride ?? ClaudeClient(apiKey: apiKey, maxTokens: 64_000)) }

    func load() async {
        do { state = try await store.load() } catch { self.error = "Could not load saved data: \(error.localizedDescription)" }
        await importCourses()
        // Plans from before goals followed the path: course units in import order, a goal naming the first course.
        var fixed = state
        for subject in Subject.allCases where CoursePlan.hasCourses(subject, state: fixed) {
            if CoursePlan.needsRelayout(subject, state: fixed) { CoursePlan.relayout(subject, state: &fixed) }
            CoursePlan.syncGoal(subject, state: &fixed, whenStale: true)
        }
        let reserve = Exams.reserved(fixed.bank)
        fixed.queue.removeAll { reserve.contains($0.id) }  // queued before questions were held back for exams
        if fixed != state { state = fixed; save() }
    }

    /// Courses copied into Documents/Courses (`<id>.quire.json`) join the plan; newer versions update it.
    func importCourses() async {
        let added = await store.courseFiles().compactMap { try? CourseBundle.decode($0) }
            .sorted { $0.id < $1.id }
            .filter { $0.apply(to: &state) }
        guard !added.isEmpty else { return }
        for subject in Set(added.map(\.subject)) {
            CoursePlan.relayout(subject, state: &state)
            CoursePlan.syncGoal(subject, state: &state)
        }
        save()
        for subject in Set(added.map(\.subject)) { refill(subject) }
        offerCheck = added.first?.subject
    }

    /// Where a course's audio clip lives on this device.
    func audioURL(_ clip: AudioClip) -> URL { courseFileURL(clip.file) }
    /// Where a course file (audio, picture, book page) lives on this device.
    func courseFileURL(_ path: String) -> URL { store.coursesDir.appendingPathComponent(path) }

    func save() {
        let snapshot = state
        Task { try? await store.save(snapshot) }
    }

    func setAPIKey(_ key: String) {
        apiKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        Keychain.write("anthropic-api-key", apiKey)
    }

    private func run<T>(_ label: String, _ work: () async throws -> T) async -> T? {
        busy.append(label)
        defer { if let i = busy.firstIndex(of: label) { busy.remove(at: i) } }
        do { return try await work() } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }

    // MARK: Library

    /// Read new material and hold its skills for review. Nothing joins the map until `finishImport`.
    func readMaterial(data: Data, kind: MaterialKind, title: String, subject: Subject) async {
        await run("Reading \(title)") {
            let ext = kind == .pdf ? "pdf" : kind == .image ? "jpg" : "txt"
            let fileName = try await store.saveMaterial(data, ext: ext)
            let input: LLMInput = switch kind {
            case .pdf: .pdf(data)
            case .image: .image(data, mediaType: "image/jpeg")
            case .text: .text(String(decoding: data, as: UTF8.self))
            }
            let found = try await reader.extractSkills(from: input, title: title, subject: subject,
                                                      profile: state.profile, existing: state.skills(for: subject))
            pendingImport = PendingImport(material: Material(subject: subject, title: title, kind: kind, fileName: fileName),
                                          review: SkillReview(found: found, map: state))
        }
    }

    func finishImport(_ pending: PendingImport) {
        var material = pending.material
        material.skillKeys = pending.review.apply(to: &state)
        state.materials.append(material)
        pendingImport = nil
        save()
        if !material.skillKeys.isEmpty { offerCheck = material.subject }
    }

    func cancelImport() { pendingImport = nil }

    func deleteMaterial(_ m: Material) {
        state.materials.removeAll { $0.id == m.id }
        save()
    }

    /// Skills in the map that the subject's plan does not cover yet.
    func unplannedSkills(_ subject: Subject) -> [Skill] {
        guard let plan = state.plans[subject] else { return [] }
        let planned = Set(plan.orderedSkillKeys).union(state.goals[subject]?.droppedSkillKeys ?? [])
        return state.skills(for: subject).filter { !planned.contains($0.key) }
    }

    // MARK: Plan

    func setGoal(subject: Subject, statement: String, targetDate: Date, minutes: Int) async {
        var goal = state.goals[subject] ?? Goal(subject: subject, statement: statement, targetDate: targetDate)
        goal.statement = statement
        goal.targetDate = targetDate
        state.goals[subject] = goal
        let minutesChanged = state.profile.dailyMinutes[subject] != minutes
        state.profile.dailyMinutes[subject] = minutes
        save()
        // Courses fix the content and order: re-date them; only a plan of the learner's own material needs the model.
        if CoursePlan.hasCourses(subject, state: state) {
            if minutesChanged { CoursePlan.relayout(subject, state: &state) }
            save()
            refill(subject)
            return
        }
        await rebuildPlan(subject)
    }

    func rebuildPlan(_ subject: Subject) async {
        guard let goal = state.goals[subject] else { return }
        let hasHistory = state.attempts.contains { $0.subject == subject }
        let snapshot = state
        let plan: LearningPlan?? = await run("Planning \(subject.title)") {
            if hasHistory { return try await self.tutor.replan(subject: subject, state: snapshot) }
            return try await self.tutor.makePlan(goal: goal, state: snapshot)
        }
        guard let plan = plan ?? nil else { return }
        state.plans[subject] = plan
        state.lastReplan[subject] = .now
        Learner.pruneQueue(&state)
        save()
        refill(subject)
    }

    func applyCatchUp(_ option: CatchUp.Option, subject: Subject) async {
        CatchUp.apply(option, subject: subject, to: &state)
        save()
        await rebuildPlan(subject)
    }

    // MARK: Practice

    /// The subject Path and Library show, picked with the switcher. Kept on this iPad.
    var subject: Subject = Subject(rawValue: UserDefaults.standard.string(forKey: "subject") ?? "") ?? .language {
        didSet { UserDefaults.standard.set(subject.rawValue, forKey: "subject") }
    }

    /// How answers are given, chosen in Settings. Kept on this iPad.
    var answerMode: AnswerSetting = AnswerSetting(rawValue: UserDefaults.standard.string(forKey: "answerMode") ?? "") ?? .ai {
        didSet { UserDefaults.standard.set(answerMode.rawValue, forKey: "answerMode") }
    }
    /// Switch to multiple choice when an AI grading call fails (no credit, no connection, API down).
    var fallbackToChoice: Bool = UserDefaults.standard.object(forKey: "fallbackToChoice") as? Bool ?? true {
        didSet { UserDefaults.standard.set(fallbackToChoice, forKey: "fallbackToChoice") }
    }
    /// Set when AI grading failed; cleared by the next grade that works, or by a new launch.
    var aiUnavailable = false
    /// Practice and exams use picking versions of exercises, graded on the iPad.
    var usesChoice: Bool { answerMode == .choice || (fallbackToChoice && aiUnavailable) }

    func nextExercise(_ subject: Subject) -> Exercise? {
        guard usesChoice else { return Learner.nextExercise(subject: subject, state: state) }
        let used = Set(state.attempts.map(\.exerciseID)).union(Exams.reserved(state.bank))  // held back for exams
        for item in Scheduler.next(subject: subject, state: state) {
            if let e = state.queue.first(where: { $0.skillKey == item.key && $0.choiceVersion != nil })?.choiceVersion { return e }
            let banked = state.bank.filter { $0.skillKey == item.key && !used.contains($0.id) && $0.choiceVersion != nil }
            if let e = banked.min(by: { abs($0.difficulty - item.difficulty) < abs($1.difficulty - item.difficulty) })?.choiceVersion {
                return e
            }
        }
        return nil
    }

    /// Keep a few exercises ready so feedback-to-next is instant.
    func refill(_ subject: Subject) {
        let before = state.queue.count
        let short = Learner.stockFromBank(subject: subject, state: &state)
        if state.queue.count != before { save() }
        guard !usesChoice else { return }  // writing exercises needs the model
        for item in short where !refilling.contains(item.key) {
            refilling.insert(item.key)
            let snapshot = state
            Task {
                defer { refilling.remove(item.key) }
                if let new = await run("Writing exercises", { try await self.tutor.generateExercises(for: item, state: snapshot) }) {
                    state.queue.append(contentsOf: new)
                    save()
                }
            }
        }
    }

    var isRefilling: Bool { !refilling.isEmpty }

    /// Grade an answer without recording it. The session commits the first try on Next,
    /// so retries after feedback and misreads never count toward mastery.
    func submit(_ exercise: Exercise, answer: Tutor.Answer) async -> Grade? {
        let profile = state.profile
        if case .choice = answer { return try? await grader.grade(exercise, answer: answer, profile: profile) }
        let g = await run("Checking") { try await self.grader.grade(exercise, answer: answer, profile: profile) }
        noteAI(worked: g != nil)
        return g
    }

    /// After an AI call: remember whether grading works, and say so when practice switches to picking.
    private func noteAI(worked: Bool) {
        if worked { aiUnavailable = false; return }
        guard !aiUnavailable else { return }
        aiUnavailable = true
        if fallbackToChoice, answerMode == .ai {
            error = (error.map { $0 + "\n\n" } ?? "") + "Practice switches to multiple choice until AI grading works again."
        }
    }

    /// Try AI grading again after it failed (Settings, or the banner in a session).
    func retryAI() { aiUnavailable = false }

    func confirm(_ grade: Grade, picks: [Int: String], exercise: Exercise) async -> Grade? {
        let profile = state.profile
        return await run("Checking") { try await self.grader.confirm(grade, picks: picks, exercise: exercise, profile: profile) }
    }

    /// Called when the learner moves on, so a retry after feedback doesn't count twice.
    func commit(_ exercise: Exercise, grade: Grade?, usedHint: Bool, seconds: Double) {
        if let grade {
            do {
                try Learner.record(exercise, grade: grade, usedHint: usedHint, seconds: seconds, into: &state)
            } catch {
                // A reading the learner never confirmed must not count toward mastery.
                state.queue.removeAll { $0.id == exercise.id }
            }
        } else {
            state.queue.removeAll { $0.id == exercise.id }
        }
        Learner.pruneQueue(&state)
        save()
        refill(exercise.subject)
    }

    func markLessonSeen(_ skillKey: String) {
        state.markLessonSeen(skillKey)
        save()
    }

    func markBigPictureDone(_ clip: VideoClip) {
        state.markBigPictureDone(clip)
        save()
    }

    /// The learner corrected a reading: each character the grader got wrong is a handwriting misread.
    /// It feeds handwriting state only, never `SkillState`.
    func noteMisread(read: String, intended: String) {
        let pairs = Handwriting.misreadGlyphs(read: read, intended: intended)
        guard !pairs.isEmpty else { return }
        for p in pairs { Handwriting.recordMisread(intended: p.intended, readAs: p.read, into: &state.glyphs) }
        save()
    }

    /// How often this mistake showed up in the last 30 days.
    func recentCount(of tag: String, subject: Subject, now: Date = .now) -> Int {
        state.attempts.filter { $0.subject == subject && $0.at > now.addingTimeInterval(-30 * 86_400) && $0.grade.errorTags.contains(tag) }.count
    }

    // MARK: Paths and exams

    func selectPath(_ path: LearningPath) {
        state.selectedPaths[path.subject] = path.id
        save()
    }

    func examPaper(_ scope: ExamScope) -> ExamPaper? { Exams.make(scope, state: state, choiceOnly: usesChoice) }

    /// Grade a handed-in paper, a few answers at a time. A missing grade means its call failed.
    func gradeExam(_ paper: ExamPaper, answers: [UUID: Tutor.Answer]) async -> [UUID: Grade] {
        let profile = state.profile, grader = grader
        busy.append("Marking")
        defer { if let i = busy.firstIndex(of: "Marking") { busy.remove(at: i) } }
        var out: [UUID: Grade] = [:]
        var failed = false
        await withTaskGroup(of: (UUID, Grade?).self) { group in
            var pending = paper.exercises.filter { answers[$0.id] != nil }[...]
            func addNext() {
                guard let e = pending.popFirst(), let a = answers[e.id] else { return }
                group.addTask { (e.id, try? await grader.grade(e, answer: a, profile: profile)) }
            }
            for _ in 0..<4 { addNext() }
            for await (id, g) in group {
                if let g { out[id] = g } else { failed = true }
                addNext()
            }
        }
        if answers.values.contains(where: { if case .handwriting = $0 { true } else { false } }) { noteAI(worked: !failed) }
        return out
    }

    func finishExam(_ paper: ExamPaper, grades: [UUID: Grade], seconds: Double) -> ExamResult {
        let r = Exams.finish(paper, grades: grades, seconds: seconds, into: &state)
        Learner.pruneQueue(&state)
        save()
        refill(state.outlines[paper.scope.course]?.subject ?? .math)
        return r
    }

    // MARK: Quick check

    func diagnosticExercise(_ key: String) async -> Exercise? {
        // A course's own exercise, middle difficulty, beats writing one.
        let reserve = Exams.reserved(state.bank)
        let banked = state.bank.filter { $0.skillKey == key && !reserve.contains($0.id) }
        if let ex = banked.first(where: { $0.difficulty == 3 }) ?? banked.first { return ex }
        let snapshot = state
        let item = ScheduledSkill(key: key, reason: .diagnostic, difficulty: 3)
        return await run("Writing a question") {
            try await self.tutor.generateExercises(for: item, state: snapshot, count: 1).first
        } ?? nil
    }

    func finishDiagnostic(_ results: [String: Diagnostic.Result]) {
        Diagnostic.apply(results, into: &state)
        save()
    }

    // MARK: Today

    struct SubjectSession {
        var subject: Subject
        var minutes: Int
        var reviews: Int
        var nextSkill: String?
        /// Exercises in this subject's part of the session, at about two minutes each.
        var count: Int { max(3, minutes / 2) }
    }

    func session(_ subject: Subject, now: Date = .now) -> SubjectSession? {
        guard state.plans[subject] != nil else { return nil }
        let items = Scheduler.next(subject: subject, state: state, now: now, limit: 50)
        let reviews = items.filter { $0.reason == .review }.count
        let learn = items.first { $0.reason == .learn || $0.reason == .remediate }
        return SubjectSession(subject: subject, minutes: state.profile.dailyMinutes[subject] ?? 20, reviews: reviews,
                              nextSkill: learn.flatMap { state.skills[$0.key]?.title })
    }
}

/// How the learner answers: written and graded by Claude, or picked from options and graded on the iPad.
enum AnswerSetting: String, CaseIterable {
    case ai, choice
}

/// Which Claude model grades answers. Sonnet is the default: in a test on 62 recorded answers it
/// agreed with Opus's verdict on 58 of them, at half the price.
enum GraderModel: String, CaseIterable {
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"
    case opus = "claude-opus-5-5"

    var title: String {
        switch self {
        case .sonnet: "Sonnet"
        case .haiku: "Haiku"
        case .opus: "Opus"
        }
    }

    var note: String {
        switch self {
        case .sonnet: "Sonnet grades at half the cost of Opus."
        case .haiku: "Haiku costs about 1/40 of Opus. It can miss what an exercise asks for."
        case .opus: "Opus is the most careful grader and the most expensive."
        }
    }
}

struct PendingImport: Identifiable {
    let id = UUID()
    var material: Material
    var review: SkillReview
}
