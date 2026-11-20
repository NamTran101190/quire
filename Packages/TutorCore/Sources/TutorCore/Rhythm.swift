import Foundation

/// The run of practice days, with rest days built in: up to `Profile.restDaysPerWeek`
/// days off each week keep the run going. Nothing here limits practice.
public struct Rhythm: Sendable, Equatable {
    public enum Mark: String, Sendable { case practised, rest, missed, today, upcoming, none }
    public struct Day: Sendable, Equatable {
        public var date: Date
        public var mark: Mark
    }

    /// Practice days in the current run. Rest days keep the run but are not counted.
    public var streak: Int
    public var restDaysLeft: Int
    /// The calendar week holding today.
    public var week: [Day]

    public static func report(state: TutorState, now: Date = .now, calendar: Calendar = .current) -> Rhythm {
        let allowance = max(0, state.profile.restDaysPerWeek)
        let practised = Set(state.attempts.map { calendar.startOfDay(for: $0.at) })
        let today = calendar.startOfDay(for: now)
        guard let first = practised.min() else {
            return Rhythm(streak: 0, restDaysLeft: allowance, week: week(today, calendar) { $0 == today ? .today : ($0 < today ? .none : .upcoming) })
        }

        // Rest days used per week, counted from the first practice day up to yesterday.
        var restUsed: [Date: Int] = [:]
        var marks: [Date: Mark] = [:]
        var d = first
        while d < today {
            if practised.contains(d) {
                marks[d] = .practised
            } else {
                let w = weekStart(d, calendar)
                if restUsed[w, default: 0] < allowance {
                    restUsed[w, default: 0] += 1
                    marks[d] = .rest
                } else {
                    marks[d] = .missed
                }
            }
            d = calendar.date(byAdding: .day, value: 1, to: d)!
        }

        // Count back from today; an unpractised today does not break the run yet.
        var streak = practised.contains(today) ? 1 : 0
        d = calendar.date(byAdding: .day, value: -1, to: today)!
        while let m = marks[d], m != .missed {
            if m == .practised { streak += 1 }
            d = calendar.date(byAdding: .day, value: -1, to: d)!
        }

        let left = max(0, allowance - restUsed[weekStart(today, calendar), default: 0])
        let days = week(today, calendar) { day in
            if day == today { return practised.contains(today) ? .practised : .today }
            if day > today { return .upcoming }
            return marks[day] ?? .none
        }
        return Rhythm(streak: streak, restDaysLeft: left, week: days)
    }

    static func weekStart(_ d: Date, _ calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: d)!.start
    }

    static func week(_ today: Date, _ calendar: Calendar, mark: (Date) -> Mark) -> [Day] {
        let start = weekStart(today, calendar)
        return (0..<7).map { i in
            let day = calendar.date(byAdding: .day, value: i, to: start)!
            return Day(date: day, mark: mark(day))
        }
    }
}
