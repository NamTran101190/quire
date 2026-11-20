import Foundation

public struct ScheduledSkill: Sendable, Equatable {
    public enum Reason: String, Sendable { case review, learn, remediate, diagnostic }
    public var key: String
    public var reason: Reason
    public var difficulty: Int

    public init(key: String, reason: Reason, difficulty: Int) {
        self.key = key; self.reason = reason; self.difficulty = difficulty
    }
}

/// Picks what to practise next from the plan and the learner model.
public enum Scheduler {
    /// Ordered list of skills to practise now.
    /// Order: struggling skills first, then due reviews, then the next new skills
    /// whose prerequisites are met. Reviews are capped so new learning keeps moving.
    public static func next(subject: Subject, state: TutorState, now: Date = .now, limit: Int = 4) -> [ScheduledSkill] {
        guard let plan = state.plans[subject] else { return [] }
        let order = plan.orderedSkillKeys.filter { state.skills[$0] != nil }
        let unlockedUnits = plan.units.filter { $0.startDate <= now }
        // Skills in units that have started, plus the next unit so a fast learner can run ahead.
        let nextUnit = plan.units.first { $0.startDate > now }
        let open = Set(unlockedUnits.flatMap(\.skillKeys) + (nextUnit?.skillKeys ?? []))

        var remediate: [ScheduledSkill] = []
        var review: [ScheduledSkill] = []
        var learn: [ScheduledSkill] = []

        for key in order {
            let s = state.state(key)
            if s.isMastered {
                if let due = s.nextReview, due <= now {
                    review.append(.init(key: key, reason: .review, difficulty: s.difficulty))
                }
                continue
            }
            if s.attempts >= 3, let last = s.recentScores.last, last < 0.5 {
                remediate.append(.init(key: key, reason: .remediate, difficulty: s.difficulty))
                continue
            }
            guard open.contains(key), prerequisitesMet(key, state: state) else { continue }
            learn.append(.init(key: key, reason: .learn, difficulty: s.difficulty))
        }

        // Most overdue first.
        review.sort { (state.state($0.key).nextReview ?? now) < (state.state($1.key).nextReview ?? now) }
        let reviewCap = max(1, limit / 3)
        var result = Array(remediate.prefix(2))
        result += review.prefix(reviewCap)
        result += learn
        result += review.dropFirst(reviewCap)
        return Array(result.prefix(limit))
    }

    static func prerequisitesMet(_ key: String, state: TutorState) -> Bool {
        guard let skill = state.skills[key] else { return false }
        // Prerequisites that never made it into the skill graph don't block.
        return skill.prerequisites.allSatisfy { state.skills[$0] == nil || state.state($0).isReady }
    }
}
