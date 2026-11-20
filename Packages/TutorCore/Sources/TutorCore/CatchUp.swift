import Foundation

/// Ways to get back on pace when behind. The tutor proposes; the learner picks one,
/// then the plan is rebuilt. Nothing changes until `apply`.
public enum CatchUp {
    public enum Option: Sendable, Equatable {
        /// New minutes a day. Keeps the date and every skill.
        case moreMinutes(Int)
        /// Not-started skills nothing else needs, last in the plan first. Keeps the date and the minutes.
        case dropSkills([String])
        /// New target date. Keeps every skill and the minutes.
        case moveDate(Date)
    }

    /// Options from the pace so far. Empty when on track, or with no learned skills to measure a pace from.
    public static func options(subject: Subject, state: TutorState, now: Date = .now,
                               calendar: Calendar = .current) -> [Option] {
        let r = Pacing.report(subject: subject, state: state, now: now)
        guard r.status == .behind, r.mastered > 0, let goal = state.goals[subject] else { return [] }
        let elapsedDays = max(1, now.timeIntervalSince(goal.startDate) / 86_400)
        let remainingDays = goal.targetDate.timeIntervalSince(now) / 86_400
        let rate = Double(r.mastered) / elapsedDays
        let remaining = Double(r.total - r.mastered)
        var out: [Option] = []

        let minutes = state.profile.dailyMinutes[subject] ?? 20
        if remainingDays >= 1 {
            let needed = Double(minutes) * (remaining / remainingDays) / rate
            let rounded = Int((needed / 5).rounded(.up)) * 5
            // More than three times the current time is not a real option.
            if rounded > minutes, rounded <= minutes * 3 { out.append(.moreMinutes(rounded)) }
        }

        let shortfall = Int((Double(r.total) - r.projected).rounded(.up))
        let droppable = optionalSkills(subject: subject, state: state)
        if shortfall > 0, remainingDays >= 1, droppable.count >= shortfall {
            out.append(.dropSkills(Array(droppable.prefix(shortfall))))
        }

        let daysNeeded = (remaining / rate).rounded(.up)
        let date = calendar.startOfDay(for: now.addingTimeInterval(daysNeeded * 86_400))
        if date > goal.targetDate { out.append(.moveDate(date)) }
        return out
    }

    public static func apply(_ option: Option, subject: Subject, to state: inout TutorState) {
        switch option {
        case .moreMinutes(let m): state.profile.dailyMinutes[subject] = m
        case .dropSkills(let keys): state.goals[subject]?.droppedSkillKeys += keys
        case .moveDate(let d): state.goals[subject]?.targetDate = d
        }
    }

    /// Not-started plan skills that no kept skill depends on, last in the plan first.
    /// Dropping a skill can free its prerequisites, so each pick looks again from the end.
    static func optionalSkills(subject: Subject, state: TutorState) -> [String] {
        let order = state.plans[subject]?.orderedSkillKeys ?? []
        var kept = Set(order)
        var out: [String] = []
        while let key = order.last(where: { key in
            kept.contains(key) && state.state(key).attempts == 0
                && !kept.contains { $0 != key && state.skills[$0]?.prerequisites.contains(key) == true }
        }) {
            kept.remove(key)
            out.append(key)
        }
        return out
    }
}
