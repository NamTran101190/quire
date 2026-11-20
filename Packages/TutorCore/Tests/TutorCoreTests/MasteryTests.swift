import Foundation
import Testing
@testable import TutorCore

let day: TimeInterval = 86_400
let t0 = Date(timeIntervalSince1970: 1_800_000_000)

@Suite struct MasteryTests {
    @Test func correctAnswersRaiseMasteryWrongOnesLowerIt() {
        let s = SkillState()
        let up = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: false, at: t0)
        let down = Mastery.update(up, score: 0, mode: .handwriting, difficulty: 2, usedHint: false, at: t0)
        #expect(up.pKnown > s.pKnown)
        #expect(down.pKnown < up.pKnown)
    }

    @Test func partialCreditSitsBetween() {
        let s = SkillState()
        let full = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: false, at: t0).pKnown
        let half = Mastery.update(s, score: 0.5, mode: .handwriting, difficulty: 2, usedHint: false, at: t0).pKnown
        let none = Mastery.update(s, score: 0, mode: .handwriting, difficulty: 2, usedHint: false, at: t0).pKnown
        #expect(none < half && half < full)
    }

    @Test func hintWeakensEvidence() {
        let s = SkillState()
        let plain = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: false, at: t0).pKnown
        let hinted = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: true, at: t0).pKnown
        #expect(hinted < plain)
    }

    @Test func multipleChoiceCountsLessThanHandwriting() {
        let s = SkillState()
        let hw = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: false, at: t0).pKnown
        let mc = Mastery.update(s, score: 1, mode: .multipleChoice, difficulty: 2, usedHint: false, at: t0).pKnown
        #expect(mc < hw)
    }

    @Test func steadySuccessReachesMasteryAndSpacesReviews() {
        var s = SkillState()
        for i in 0..<8 {
            s = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 3, usedHint: false, at: t0 + Double(i) * day)
        }
        #expect(s.isMastered)
        #expect(s.intervalDays > 5)
        #expect(s.nextReview! > t0 + 7 * day)
    }

    @Test func difficultyFollowsRecentSuccess() {
        var s = SkillState()
        for _ in 0..<3 { s = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: false, at: t0) }
        #expect(s.difficulty == 3)
        for _ in 0..<3 { s = Mastery.update(s, score: 0, mode: .handwriting, difficulty: 3, usedHint: false, at: t0) }
        #expect(s.difficulty == 2)
    }

    @Test func failureResetsInterval() {
        var s = SkillState()
        for _ in 0..<4 { s = Mastery.update(s, score: 1, mode: .handwriting, difficulty: 2, usedHint: false, at: t0) }
        s = Mastery.update(s, score: 0.2, mode: .handwriting, difficulty: 2, usedHint: false, at: t0)
        #expect(s.intervalDays == 0)
        #expect(s.nextReview == t0)
    }
}
