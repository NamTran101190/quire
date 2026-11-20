import Foundation
@testable import TutorCore

/// A three-skill math course: a -> b -> c, one unit open now, one later.
func sampleState(now: Date = t0) -> TutorState {
    var s = TutorState()
    s.merge([
        Skill(key: "a", subject: .math, title: "A", summary: ""),
        Skill(key: "b", subject: .math, title: "B", summary: "", prerequisites: ["a"]),
        Skill(key: "c", subject: .math, title: "C", summary: "", prerequisites: ["b"]),
    ])
    s.goals[.math] = Goal(subject: .math, statement: "pass", targetDate: now + 30 * day, startDate: now)
    s.plans[.math] = LearningPlan(
        subject: .math, summary: "", strategy: "",
        units: [
            PlanUnit(title: "U1", skillKeys: ["a", "b"], startDate: now, endDate: now + 10 * day, focus: ""),
            PlanUnit(title: "U2", skillKeys: ["c"], startDate: now + 11 * day, endDate: now + 30 * day, focus: ""),
        ],
        createdAt: now, revision: 1)
    return s
}

func mastered(at now: Date = t0) -> SkillState {
    var st = SkillState()
    st.pKnown = 0.97
    st.attempts = 6
    st.intervalDays = 4
    st.nextReview = now + 4 * day
    return st
}

/// Returns canned JSON per schema and records what it was asked.
final class FakeLLM: LLMClient, @unchecked Sendable {
    var responses: [String]
    var prompts: [String] = []
    init(_ responses: [String]) { self.responses = responses }

    func structured(system: String, input: [LLMInput], schema: JSONValue, effort: Effort) async throws -> Data {
        prompts.append(input.compactMap { if case .text(let t) = $0 { t } else { nil } }.joined(separator: "\n"))
        return Data(responses.removeFirst().utf8)
    }
}
