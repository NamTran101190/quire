import Foundation

/// Plans for subjects with imported courses: units in path order, dated by minutes a day, and a goal
/// that follows the path. No model call: the courses already fix the content and its order.
public enum CoursePlan {
    /// True when the subject's plan holds at least one imported course.
    public static func hasCourses(_ subject: Subject, state: TutorState) -> Bool {
        state.outlines.values.contains { $0.subject == subject }
    }

    /// The course a plan unit belongs to, when all its skills come from one imported course.
    static func course(of unit: PlanUnit, state: TutorState) -> String? {
        let ids = Set(unit.skillKeys.compactMap { k in state.courses.keys.first { k.hasPrefix($0 + ".") } })
        return ids.count == 1 && unit.skillKeys.allSatisfy({ k in ids.contains { k.hasPrefix($0 + ".") } }) ? ids.first : nil
    }

    /// Course ids in learning order: the subject's path first, then any other imported course by id.
    static func order(_ subject: Subject, state: TutorState) -> [String] {
        let path = LearningPath.current(subject, state: state)?.courseIDs ?? []
        let others = state.outlines.values.filter { $0.subject == subject && !path.contains($0.id) }.map(\.id).sorted()
        return path.filter { state.outlines[$0] != nil } + others
    }

    /// Units that have started keep their dates. The rest follow in path order, course units before the
    /// learner's own material, each as long as its skills take at the daily minutes.
    public static func relayout(_ subject: Subject, state: inout TutorState, now: Date = .now) {
        guard var plan = state.plans[subject] else { return }
        let kept = plan.units.filter { $0.startDate <= now }
        let future = plan.units.filter { $0.startDate > now }
        let rank = Dictionary(uniqueKeysWithValues: order(subject, state: state).enumerated().map { ($1, $0) })
        let indexed = future.enumerated().map { (i: $0, u: $1, c: course(of: $1, state: state)) }
        let sorted = indexed.sorted { a, b in
            let ra = a.c.flatMap { rank[$0] } ?? Int.max, rb = b.c.flatMap { rank[$0] } ?? Int.max
            return ra != rb ? ra < rb : a.i < b.i
        }
        let minutes = max(5, state.profile.dailyMinutes[subject] ?? 20)
        let cal = Calendar.current
        var start = max(now, kept.map(\.endDate).max() ?? now)
        let laid = sorted.map { item -> PlanUnit in
            var u = item.u
            let days = item.c != nil
                ? max(2, Int((Double(u.skillKeys.count * CourseBundle.minutesPerSkill) / Double(minutes)).rounded(.up)))
                : max(1, cal.dateComponents([.day], from: u.startDate, to: u.endDate).day ?? 1)
            u.startDate = start
            u.endDate = cal.date(byAdding: .day, value: days, to: start) ?? start
            start = u.endDate
            return u
        }
        plan.units = kept + laid
        plan.revision += 1
        state.plans[subject] = plan
    }

    /// An automatic goal ("Finish ...") names the path's last imported course and ends with the plan.
    /// A goal the learner wrote keeps its words and date. With `whenStale`, only a goal that names another
    /// course changes, so a date the learner set on an up-to-date goal stays.
    public static func syncGoal(_ subject: Subject, state: inout TutorState, whenStale: Bool = false) {
        guard let goal = state.goals[subject], goal.statement.hasPrefix("Finish "),
              let last = order(subject, state: state).last, let title = state.outlines[last]?.title,
              let end = state.plans[subject]?.units.last?.endDate,
              !(whenStale && goal.statement == "Finish \(title)") else { return }
        state.goals[subject]?.statement = "Finish \(title)"
        state.goals[subject]?.targetDate = end
    }

    /// Course units that have not started are out of path order (courses imported in another order).
    public static func needsRelayout(_ subject: Subject, state: TutorState, now: Date = .now) -> Bool {
        let rank = Dictionary(uniqueKeysWithValues: order(subject, state: state).enumerated().map { ($1, $0) })
        let ranks = (state.plans[subject]?.units ?? []).filter { $0.startDate > now }
            .compactMap { course(of: $0, state: state).flatMap { rank[$0] } }
        return ranks != ranks.sorted()
    }
}
