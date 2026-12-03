import Foundation
import Testing
@testable import TutorCore

@Suite struct MistakesTests {
    func attempt(_ key: String, _ score: Double, _ hour: Double, subject: Subject = .math) -> Attempt {
        let ex = Exercise(skillKey: key, subject: subject, difficulty: 2, mode: .handwriting, prompt: "\(key) \(hour)", referenceAnswer: "")
        return Attempt(exercise: ex, grade: Grade(score: score, verdict: score >= 0.8 ? .correct : .incorrect, feedback: ""),
                       usedHint: false, seconds: 10, at: t0 + hour * 3600)
    }

    @Test func aMistakeIsFixedByTwoRightAnswersInARow() {
        var s = sampleState()
        s.attempts = [attempt("a", 0.2, 1), attempt("a", 1, 2), attempt("a", 1, 3),
                      attempt("b", 0, 1.5), attempt("b", 1, 2.5), attempt("b", 0.5, 3.5),
                      attempt("c", 0, 1, subject: .language)]
        let log = Mistakes.log(.math, state: s)
        #expect(log.map(\.attempt.prompt) == ["b 3.5", "b 1.5", "a 1.0"])
        #expect(log.map(\.fixed) == [false, false, true])
        #expect(Mistakes.toRevise(.math, state: s) == ["b"])
        #expect(Mistakes.log(.math, skills: ["a"], state: s).count == 1)
    }

    @Test func gradeTextSaysPassedOrFailedWithMarks() {
        let r = ExamResult(id: UUID(), scope: ExamScope(course: "c", module: 0, section: 0), title: "", score: 4.5,
                           total: 8, passed: false, at: t0, weakSkills: [])
        #expect(r.gradeText == "Failed, 4 of 8 (56%)")
    }
}
