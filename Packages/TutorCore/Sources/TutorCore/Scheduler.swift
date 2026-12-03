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
        let focus = (state.focus[subject] ?? []).filter { state.skills[$0] != nil }
        let order: [String]
        let open: Set<String>
        if !focus.isEmpty {
            order = focus; open = Set(focus)
        } else {
            guard let plan = state.plans[subject] else { return [] }
            order = plan.orderedSkillKeys.filter { state.skills[$0] != nil }
            let unlockedUnits = plan.units.filter { $0.startDate <= now }
            // Skills in units that have started, plus the next unit with anything left to learn, however far
            // ahead its date: a learner ahead of the plan always has something new.
            let nextUnit = plan.units.first { u in
                u.startDate > now && u.skillKeys.contains { state.skills[$0] != nil && !state.state($0).isMastered }
            }
            open = Set(unlockedUnits.flatMap(\.skillKeys) + (nextUnit?.skillKeys ?? []))
        }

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
            guard open.contains(key), !focus.isEmpty || prerequisitesMet(key, state: state) else { continue }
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

    /// Prerequisites of these skills, outside them, that are not ready yet: what a focused session skips over.
    public static func missingPrerequisites(of keys: [String], state: TutorState) -> [String] {
        let inside = Set(keys)
        var seen = Set<String>()
        return keys.flatMap { state.skills[$0]?.prerequisites ?? [] }.filter {
            !inside.contains($0) && state.skills[$0] != nil && !state.state($0).isReady && seen.insert($0).inserted
        }
    }

    static func prerequisitesMet(_ key: String, state: TutorState) -> Bool {
        guard let skill = state.skills[key] else { return false }
        // Prerequisites that never made it into the skill graph don't block.
        return skill.prerequisites.allSatisfy { state.skills[$0] == nil || state.state($0).isReady }
    }
}
