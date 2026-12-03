import Foundation

extension Exams {
    /// Course exercises held back for quizzes and exams, so a paper never shows a question met in
    /// practice. About a third of each skill's exercises, spread across difficulties, kept apart for
    /// written and for picking versions. A skill with one exercise keeps it for practice.
    public static func reserved(_ bank: [Exercise]) -> Set<UUID> {
        var groups: [String: [Exercise]] = [:]
        for e in bank { groups["\(e.skillKey)|\(e.mode == .multipleChoice || (e.choiceOptions?.options.count ?? 0) >= 2)", default: []].append(e) }
        var out = Set<UUID>()
        for (_, list) in groups where list.count >= 2 {
            let sorted = list.sorted { $0.difficulty != $1.difficulty ? $0.difficulty < $1.difficulty : $0.id.uuidString < $1.id.uuidString }
            for (i, e) in sorted.enumerated() where i % 3 == 1 { out.insert(e.id) }
        }
        return out
    }

    /// Exercises answered in practice, not in a quiz or exam. Exam answers are recorded at the
    /// result's own time, which tells them apart.
    public static func practised(_ state: TutorState) -> Set<UUID> {
        let examTimes = Set(state.examResults.map(\.at))
        return Set(state.attempts.filter { !examTimes.contains($0.at) }.map(\.exerciseID))
    }

    /// Quizzes and exams the learner looks ready for, in path order: a section whose skills are all
    /// ready, or a module whose quizzes are all passed. Passed papers and ones waiting for a retake day
    /// are left out.
    public static func ready(_ subject: Subject, state: TutorState, now: Date = .now) -> [ExamScope] {
        guard let path = LearningPath.current(subject, state: state) else { return [] }
        func open(_ s: ExamScope) -> Bool {
            !passed(s, state: state) && (retakeDate(s, state: state).map { $0 <= now } ?? true)
        }
        var out: [ExamScope] = []
        for outline in path.milestones(state) {
            for (m, module) in outline.modules.enumerated() {
                var quizzesPassed = true
                for (i, section) in module.sections.enumerated() {
                    let q = ExamScope(course: outline.id, module: m, section: i)
                    if passed(q, state: state) { continue }
                    quizzesPassed = false
                    if !section.skillKeys.isEmpty, section.skillKeys.allSatisfy({ state.state($0).isReady }), open(q) { out.append(q) }
                }
                let exam = ExamScope(course: outline.id, module: m)
                if quizzesPassed, !module.sections.isEmpty, open(exam) { out.append(exam) }
            }
        }
        return out
    }
}
