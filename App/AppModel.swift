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

    func load() async {
        do { state = try await store.load() } catch { self.error = "Could not load saved data: \(error.localizedDescription)" }
        await importCourses()
    }

    /// Courses copied into Documents/Courses (`<id>.quire.json`) join the plan; newer versions update it.
    func importCourses() async {
        let added = await store.courseFiles().compactMap { try? CourseBundle.decode($0) }
            .sorted { $0.id < $1.id }
            .filter { $0.apply(to: &state) }
        guard !added.isEmpty else { return }
        save()
        for subject in Set(added.map(\.subject)) { refill(subject) }
        offerCheck = added.first?.subject
    }

    /// Where a course's audio clip lives on this device.
    func audioURL(_ clip: AudioClip) -> URL { store.coursesDir.appendingPathComponent(clip.file) }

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
            let found = try await tutor.extractSkills(from: input, title: title, subject: subject,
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
        state.profile.dailyMinutes[subject] = minutes
        save()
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

    func nextExercise(_ subject: Subject) -> Exercise? {
        Learner.nextExercise(subject: subject, state: state)
    }

    /// Keep a few exercises ready so feedback-to-next is instant.
    func refill(_ subject: Subject) {
        let before = state.queue.count
        let short = Learner.stockFromBank(subject: subject, state: &state)
        if state.queue.count != before { save() }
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
        return await run("Checking") { try await self.tutor.grade(exercise, answer: answer, profile: profile) }
    }

    func confirm(_ grade: Grade, picks: [Int: String], exercise: Exercise) async -> Grade? {
        let profile = state.profile
        return await run("Checking") { try await self.tutor.confirm(grade, picks: picks, exercise: exercise, profile: profile) }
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

    // MARK: Quick check

    func diagnosticExercise(_ key: String) async -> Exercise? {
        // A course's own exercise, middle difficulty, beats writing one.
        let banked = state.bank.filter { $0.skillKey == key }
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

struct PendingImport: Identifiable {
    let id = UUID()
    var material: Material
    var review: SkillReview
}
