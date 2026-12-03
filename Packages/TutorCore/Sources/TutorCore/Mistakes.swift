import Foundation

/// A first try that lost marks, from practice, a quiz or an exam.
public struct Mistake: Sendable, Equatable, Identifiable {
    public var attempt: Attempt
    /// The learner has since got this skill right twice in a row.
    public var fixed: Bool
    public var id: UUID { attempt.id }
}

/// The mistake log: missed first tries, and the skills worth revising because of them.
public enum Mistakes {
    /// A score below this is a mistake, the same line exams use to count an answer right.
    public static let rightAt = 0.8

    /// Mistakes on the given skills (all skills of the subject when nil), newest first.
    public static func log(_ subject: Subject, skills: [String]? = nil, state: TutorState) -> [Mistake] {
        let wanted = skills.map(Set.init)
        var byKey: [String: [Attempt]] = [:]
        for a in state.attempts where a.subject == subject && wanted?.contains(a.skillKey) ?? true {
            byKey[a.skillKey, default: []].append(a)
        }
        var out: [Mistake] = []
        for (_, attempts) in byKey {
            let sorted = attempts.sorted { $0.at < $1.at }
            for (i, a) in sorted.enumerated() where a.grade.score < rightAt {
                let after = sorted[(i + 1)...].suffix(2)
                out.append(Mistake(attempt: a, fixed: after.count == 2 && after.allSatisfy { $0.grade.score >= rightAt }))
            }
        }
        return out.sorted { $0.attempt.at > $1.attempt.at }
    }

    /// Skills with mistakes not yet fixed, most open mistakes first: what to revise.
    public static func toRevise(_ subject: Subject, skills: [String]? = nil, state: TutorState) -> [String] {
        let open = log(subject, skills: skills, state: state).filter { !$0.fixed }
        var counts: [String: Int] = [:], last: [String: Date] = [:]
        for m in open {
            counts[m.attempt.skillKey, default: 0] += 1
            last[m.attempt.skillKey] = max(last[m.attempt.skillKey] ?? .distantPast, m.attempt.at)
        }
        return counts.keys.sorted { a, b in counts[a] != counts[b] ? counts[a]! > counts[b]! : last[a]! > last[b]! }
    }
}

extension ExamResult {
    /// The share of marks earned, 0...1.
    public var fraction: Double { score / Double(max(1, total)) }
    /// "Passed, 7 of 8 (88%)" or "Failed, 4 of 8 (50%)".
    public var gradeText: String {
        "\(passed ? "Passed" : "Failed"), \(marks) of \(total) (\(Int((fraction * 100).rounded()))%)"
    }
}

extension Exams {
    /// The most recent result for a scope.
    public static func last(_ scope: ExamScope, state: TutorState) -> ExamResult? {
        state.examResults.last { $0.scope == scope }
    }
}
