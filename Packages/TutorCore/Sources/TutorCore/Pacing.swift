import Foundation

/// Compares progress with the goal's timeline and decides when the plan needs rework.
public struct PacingReport: Sendable, Equatable {
    public enum Status: String, Sendable { case notStarted, onTrack, ahead, behind }
    public var status: Status
    public var mastered: Int
    public var total: Int
    /// Share of the goal's time used, 0...1.
    public var timeUsed: Double
    /// Mastered skills expected by the target date at the current rate.
    public var projected: Double
    public var accuracy7d: Double?

    public var masteredShare: Double { total == 0 ? 0 : Double(mastered) / Double(total) }
}

public enum Pacing {
    /// How far mastery may trail elapsed time before the plan counts as behind.
    static let tolerance = 0.10

    public static func report(subject: Subject, state: TutorState, now: Date = .now) -> PacingReport {
        let keys = state.plans[subject]?.orderedSkillKeys ?? []
        let mastered = keys.filter { state.state($0).isMastered }.count
        let recent = state.attempts.filter { $0.subject == subject && $0.at > now.addingTimeInterval(-7 * 86_400) }
        let accuracy = recent.isEmpty ? nil : recent.map(\.grade.score).reduce(0, +) / Double(recent.count)

        guard let goal = state.goals[subject], !keys.isEmpty else {
            return PacingReport(status: .notStarted, mastered: mastered, total: keys.count,
                                timeUsed: 0, projected: Double(mastered), accuracy7d: accuracy)
        }
        let span = max(86_400, goal.targetDate.timeIntervalSince(goal.startDate))
        let used = min(1, max(0, now.timeIntervalSince(goal.startDate) / span))
        let elapsedDays = max(1, now.timeIntervalSince(goal.startDate) / 86_400)
        let remainingDays = max(0, goal.targetDate.timeIntervalSince(now) / 86_400)
        let rate = Double(mastered) / elapsedDays
        let projected = min(Double(keys.count), Double(mastered) + rate * remainingDays)

        let share = Double(mastered) / Double(keys.count)
        let status: PacingReport.Status
        if state.attempts.contains(where: { $0.subject == subject }) == false {
            status = .notStarted
        } else if share + tolerance < used {
            status = .behind
        } else if share > used + 2 * tolerance {
            status = .ahead
        } else {
            status = .onTrack
        }
        return PacingReport(status: status, mastered: mastered, total: keys.count,
                            timeUsed: used, projected: projected, accuracy7d: accuracy)
    }

    /// Re-plan when off track, at most every few days, and only with enough new evidence.
    public static func shouldReplan(subject: Subject, state: TutorState, now: Date = .now,
                                    minDays: Double = 3, minAttempts: Int = 15) -> Bool {
        let r = report(subject: subject, state: state, now: now)
        guard r.status == .behind || r.status == .ahead else { return false }
        let since = state.lastReplan[subject] ?? state.goals[subject]?.startDate ?? .distantPast
        guard now.timeIntervalSince(since) >= minDays * 86_400 else { return false }
        let newAttempts = state.attempts.filter { $0.subject == subject && $0.at > since }.count
        return newAttempts >= minAttempts
    }

    /// The learner's most frequent error tags, for remediation prompts.
    public static func topErrors(subject: Subject, skillKey: String? = nil, state: TutorState, limit: Int = 5) -> [String] {
        var counts: [String: Int] = [:]
        for a in state.attempts.suffix(200) where a.subject == subject && (skillKey == nil || a.skillKey == skillKey) {
            for t in a.grade.errorTags { counts[t, default: 0] += 1 }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit).map(\.key)
    }
}
