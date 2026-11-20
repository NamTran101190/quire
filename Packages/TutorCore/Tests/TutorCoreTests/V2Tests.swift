import Foundation
import Testing
@testable import TutorCore

let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}()

func attempt(_ key: String = "a", at date: Date, score: Double = 1) -> Attempt {
    let ex = Exercise(skillKey: key, subject: .math, difficulty: 2, mode: .handwriting, prompt: "p", referenceAnswer: "r")
    return Attempt(exercise: ex, grade: Grade(score: score, verdict: score >= 0.8 ? .correct : .incorrect, feedback: ""),
                   usedHint: false, seconds: 10, at: date)
}

@Suite struct SkillStatusTests {
    func update(_ s: SkillState, _ score: Double, _ at: Date) -> SkillState {
        Mastery.update(s, score: score, mode: .handwriting, difficulty: 3, usedHint: false, at: at)
    }

    @Test func movesFromLearningToLearnedToRetained() {
        var s = SkillState()
        #expect(s.status == .notStarted)
        s = update(s, 1, t0)
        #expect(s.status == .learning)
        var i = 1.0
        while !s.isMastered { s = update(s, 1, t0 + i * day); i += 1 }
        #expect(s.status == .learned)
        let learned = s.learnedAt!
        s = update(s, 1, learned + 3 * day)
        #expect(s.status == .learned)
        s = update(s, 1, learned + 8 * day)
        #expect(s.status == .retained)
    }

    @Test func failedCheckShowsNeedsReviewAndLearnedDateStays() {
        var s = SkillState()
        var i = 0.0
        while !s.isMastered { s = update(s, 1, t0 + i * day); i += 1 }
        let learned = s.learnedAt
        s = update(s, 0, t0 + 20 * day)
        #expect(s.status == .needsReview)
        #expect(s.learnedAt == learned)
        // A pass while still below mastery keeps it in review.
        s = update(s, 1, t0 + 21 * day)
        if !s.isMastered { #expect(s.status == .needsReview) }
        i = 22
        while !s.isMastered { s = update(s, 1, t0 + i * day); i += 1 }
        #expect(s.status == .retained)
    }
}

@Suite struct ReadingTests {
    let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "Solve", referenceAnswer: "x = 2")
    let unsure = Grade(score: 1, verdict: .correct, lines: [
        LineReading(text: "10 = 5x", note: "Follows from line 1."),
        LineReading(text: "x = 2", alternatives: ["x = z"]),
    ], feedback: "Right.")

    @Test func gradeDecodesLinesAndUnsureMakesItPending() async throws {
        let llm = FakeLLM([#"""
        {"score":1,"verdict":"correct","lines":[{"text":"x = 2","alternatives":["x = z"],"note":""}],
         "feedback":"ok","stepIssues":[],"errorTags":[],"misconception":""}
        """#])
        let g = try await Tutor(llm: llm).grade(ex, answer: .handwriting(png: Data()), profile: Profile())
        #expect(g.isPending)
        #expect(g.transcription == "x = 2")
    }

    @Test func pendingGradeCannotBeRecorded() {
        var s = sampleState()
        #expect(throws: Learner.RecordError.readingNotConfirmed) {
            try Learner.record(ex, grade: unsure, usedHint: false, seconds: 5, into: &s, now: t0)
        }
        #expect(s.attempts.isEmpty)
        #expect(s.skillStates["a"] == nil)
    }

    @Test func confirmingTheGradersReadingKeepsTheGrade() async throws {
        let llm = FakeLLM([])
        let g = try await Tutor(llm: llm).confirm(unsure, picks: [1: "x = 2"], exercise: ex, profile: Profile())
        #expect(!g.isPending)
        #expect(g.verdict == .correct)
        #expect(llm.prompts.isEmpty)
    }

    @Test func confirmingAnotherReadingGradesTheText() async throws {
        let llm = FakeLLM([#"""
        {"score":0.5,"verdict":"partial","lines":[{"text":"10 = 5x","alternatives":[],"note":""},{"text":"x = 2","alternatives":["?"],"note":"Check the last step."}],
         "feedback":"Look at the last line.","stepIssues":[],"errorTags":["final-step"],"misconception":""}
        """#])
        let g = try await Tutor(llm: llm).confirm(unsure, picks: [1: "x = z"], exercise: ex, profile: Profile())
        #expect(llm.prompts[0].contains("2. x = z"))
        #expect(g.lines.map(\.text) == ["10 = 5x", "x = z"])
        #expect(!g.isPending)
        #expect(g.verdict == .partial)
    }
}

@Suite struct SkillReviewTests {
    func found() -> [Skill] {
        [Skill(key: "like-terms", subject: .math, title: "Like terms", summary: "", examples: ["2x+3x"]),
         Skill(key: "collect", subject: .math, title: "Collecting terms", summary: "", examples: ["x+x"]),
         Skill(key: "distribute", subject: .math, title: "Distribute", summary: "", prerequisites: ["collect"]),
         Skill(key: "a", subject: .math, title: "A again", summary: "", examples: ["new"])]
    }

    @Test func marksSkillsAlreadyInTheMap() {
        let r = SkillReview(found: found(), map: sampleState())
        #expect(r.isInMap("a"))
        #expect(!r.isInMap("collect"))
    }

    @Test func mergeCombinesAndRewiresPrerequisites() {
        var r = SkillReview(found: found(), map: sampleState())
        r.merge("collect", into: "like-terms")
        #expect(r.skills.map(\.key) == ["like-terms", "distribute", "a"])
        #expect(r.skills[0].examples == ["2x+3x", "x+x"])
        #expect(r.skills[1].prerequisites == ["like-terms"])
    }

    @Test func mergeIntoAMapSkillAddsExamplesOnApply() {
        var s = sampleState()
        var r = SkillReview(found: found(), map: s)
        r.merge("like-terms", into: "b")
        r.apply(to: &s)
        #expect(s.skills["like-terms"] == nil)
        #expect(s.skills["b"]!.examples.contains("2x+3x"))
        #expect(s.skills["b"]!.title == "B")
    }

    @Test func removeAndRename() {
        var s = sampleState()
        var r = SkillReview(found: found(), map: s)
        r.remove("collect")
        r.rename("a", to: "  Basics ")
        r.rename("distribute", to: "")
        let keys = r.apply(to: &s)
        #expect(keys == ["like-terms", "distribute", "a"])
        #expect(s.skills["distribute"]!.prerequisites.isEmpty)
        #expect(s.skills["distribute"]!.title == "Distribute")
        #expect(s.skills["a"]!.title == "Basics")
    }
}

@Suite struct DiagnosticTests {
    /// A chain a -> b -> c -> d -> e.
    func chain() -> TutorState {
        var s = TutorState()
        let keys = ["a", "b", "c", "d", "e"]
        s.merge(keys.enumerated().map { i, k in
            Skill(key: k, subject: .math, title: k, summary: "", prerequisites: i == 0 ? [] : [keys[i - 1]])
        })
        return s
    }

    @Test func asksTheMiddleAndSettlesWhatAnAnswerImplies() {
        let s = chain()
        // Given out of order on purpose: prerequisites still come first.
        let keys = ["e", "d", "c", "b", "a"]
        #expect(Diagnostic.next(keys, state: s, results: [:]) == "c")
        // Right on c settles a and b.
        #expect(Diagnostic.next(keys, state: s, results: ["c": .right]) == "e")
        // Wrong on d settles e.
        #expect(Diagnostic.next(keys, state: s, results: ["c": .right, "d": .wrong]) == nil)
        #expect(Diagnostic.next(keys, state: s, results: ["c": .dontKnow]) == "b")
    }

    @Test func stopsAtTheLength() {
        #expect(Diagnostic.next(["a", "b", "c"], state: chain(), results: ["a": .right], length: 1) == nil)
    }

    @Test func rightAnswersMakeSkillAndPrerequisitesReady() {
        var s = chain()
        Diagnostic.apply(["c": .right, "e": .wrong], into: &s)
        #expect(["a", "b", "c"].allSatisfy { s.state($0).isReady })
        #expect(!s.state("d").isReady && !s.state("e").isReady)
        #expect(s.state("c").status == .notStarted)
        #expect(Diagnostic.Result(score: 0.9) == .right)
    }
}

@Suite struct CatchUpTests {
    /// Ten independent skills over 30 days, 3 learned at the halfway point: behind.
    func behind() -> (TutorState, Date) {
        var s = TutorState()
        let keys = (0..<10).map { "s\($0)" }
        s.merge(keys.map { Skill(key: $0, subject: .math, title: $0, summary: "") })
        s.goals[.math] = Goal(subject: .math, statement: "g", targetDate: t0 + 30 * day, startDate: t0)
        s.plans[.math] = LearningPlan(subject: .math, summary: "", strategy: "",
                                      units: [PlanUnit(title: "U", skillKeys: keys, startDate: t0, endDate: t0 + 30 * day, focus: "")],
                                      createdAt: t0, revision: 1)
        for k in keys.prefix(3) { s.skillStates[k] = mastered() }
        s.attempts = [attempt("s0", at: t0 + day)]
        return (s, t0 + 15 * day)
    }

    @Test func offersMinutesSkillsAndDate() {
        let (s, now) = behind()
        let options = CatchUp.options(subject: .math, state: s, now: now, calendar: utc)
        #expect(options == [
            .moreMinutes(50),
            .dropSkills(["s9", "s8", "s7", "s6"]),
            .moveDate(utc.startOfDay(for: now + 35 * day)),
        ])
    }

    @Test func keepsSkillsOthersNeed() {
        var (s, now) = behind()
        s.skills["s8"]!.prerequisites = ["s9"]
        let options = CatchUp.options(subject: .math, state: s, now: now, calendar: utc)
        #expect(options.contains(.dropSkills(["s8", "s9", "s7", "s6"])))
    }

    @Test func nothingWhenOnTrack() {
        let (s, _) = behind()
        #expect(CatchUp.options(subject: .math, state: s, now: t0 + 2 * day, calendar: utc).isEmpty)
    }

    @Test func droppedSkillsLeaveThePlan() async throws {
        var s = sampleState()
        CatchUp.apply(.dropSkills(["c"]), subject: .math, to: &s)
        CatchUp.apply(.moreMinutes(30), subject: .math, to: &s)
        #expect(s.profile.dailyMinutes[.math] == 30)
        let llm = FakeLLM([#"""
        {"summary":"s","strategy":"st","units":[
          {"title":"U","skillKeys":["a","c"],"startDate":"2027-01-15","endDate":"2027-01-20","focus":"f"}]}
        """#])
        let plan = try await Tutor(llm: llm).makePlan(goal: s.goals[.math]!, state: s, now: t0)
        #expect(!llm.prompts[0].contains("- c |"))
        #expect(plan.units[0].skillKeys == ["a"])
    }
}

@Suite struct RhythmTests {
    // t0 is Friday 15 Jan 2027; the week runs Monday 11 to Sunday 17.
    let mon = t0 - 4 * day, tue = t0 - 3 * day, thu = t0 - day

    @Test func restDayKeepsTheRun() {
        var s = TutorState()
        s.attempts = [attempt(at: mon), attempt(at: tue), attempt(at: thu)]
        let r = Rhythm.report(state: s, now: t0, calendar: utc)
        #expect(r.streak == 3)
        #expect(r.restDaysLeft == 1)
        #expect(r.week.map(\.mark) == [.practised, .practised, .rest, .practised, .today, .upcoming, .upcoming])
    }

    @Test func runEndsWhenRestDaysRunOut() {
        var s = TutorState()
        s.attempts = [attempt(at: mon), attempt(at: t0)]
        let r = Rhythm.report(state: s, now: t0 + 3600, calendar: utc)
        #expect(r.streak == 1)
        #expect(r.restDaysLeft == 0)
        #expect(r.week.map(\.mark) == [.practised, .rest, .rest, .missed, .practised, .upcoming, .upcoming])
    }

    @Test func noPracticeYet() {
        let r = Rhythm.report(state: TutorState(), now: t0, calendar: utc)
        #expect(r.streak == 0 && r.restDaysLeft == 2)
        #expect(r.week[4].mark == .today && r.week[0].mark == .none)
    }
}

@Suite struct InkLinesTests {
    @Test func strokesOnOneLineMerge() {
        // "x = 2": x, two bars of =, and 2, all around y 100 to 140.
        let lines = InkLines.group([100...140, 112...118, 124...130, 98...142])
        #expect(lines == [98...142])
    }

    @Test func separateLinesStaySeparate() {
        let lines = InkLines.group([200...240, 100...140, 105...150, 300...338])
        #expect(lines == [100...150, 200...240, 300...338])
    }

    @Test func descenderAndDotStayOnTheirLine() {
        // A "g" dipping toward the next line, and the dot of an "i" just above the line.
        let lines = InkLines.group([100...140, 110...165, 92...97, 170...210])
        #expect(lines.count == 2)
        #expect(lines[1] == 170...210)
    }
}
