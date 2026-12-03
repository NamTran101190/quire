import Foundation
import Testing
@testable import TutorCore

@Suite struct PathTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// Two chapters: chapter 1 has two sections, chapter 2 none (one section per skill).
    func bundle() -> CourseBundle {
        let ex = (1...12).map { i in
            let skill = ["pa.1.1.1", "pa.1.1.2", "pa.1.2.1", "pa.2.1.1"][i % 4]
            let mc = i % 2 == 0 ? #", "mc": {"options": ["\#(i)", "x", "y", "z"]}"# : ""
            return #"{"id": "00000000-0000-0000-0000-0000000000\#(String(format: "%02d", i))", "skill": "\#(skill)", "difficulty": 3, "prompt": "q\#(i)", "answer": "\#(i)"\#(mc)}"#
        }.joined(separator: ",")
        let json = """
        {"format": "quire-curriculum", "version": 1, "id": "pa", "title": "Pre-algebra", "subject": "math", "credit": "",
         "units": [{"title": "Whole Numbers", "focus": "", "skills": ["pa.1.1.1", "pa.1.1.2", "pa.1.2.1"], "intuition": null,
                    "sections": [{"title": "1.1 Intro", "skills": ["pa.1.1.1", "pa.1.1.2"]}, {"title": "1.2 Add", "skills": ["pa.1.2.1"]}]},
                   {"title": "Fractions", "focus": "", "skills": ["pa.2.1.1"], "intuition": null}],
         "skills": [
          {"key": "pa.1.1.1", "title": "Read numbers", "summary": "", "prerequisites": [], "examples": [], "lesson": null},
          {"key": "pa.1.1.2", "title": "Round numbers", "summary": "", "prerequisites": [], "examples": [], "lesson": null},
          {"key": "pa.1.2.1", "title": "Add", "summary": "", "prerequisites": [], "examples": [], "lesson": null},
          {"key": "pa.2.1.1", "title": "Add fractions", "summary": "", "prerequisites": [], "examples": [], "lesson": null}],
         "exercises": [\(ex)],
         "sources": [{"id": "book", "kind": "book", "title": "OpenStax Prealgebra 2e", "detail": "Book", "file": "book.pdf"},
                     {"id": "leo", "kind": "videos", "title": "Leonard", "detail": "2 videos",
                      "videos": [{"id": "abc", "title": "Lecture 1", "seconds": 600}]}]}
        """
        return try! CourseBundle.decode(Data(json.utf8))
    }

    func imported() -> TutorState {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        return s
    }

    @Test func focusedSessionOffersOnlyTheChosenSkillsPastDatesAndPrerequisites() throws {
        var s = imported()
        s.skills["pa.2.1.1"]?.prerequisites = ["pa.1.2.1"]
        #expect(!Scheduler.next(subject: .math, state: s, now: now, limit: 50).contains { $0.key == "pa.2.1.1" })
        #expect(Scheduler.missingPrerequisites(of: ["pa.2.1.1"], state: s) == ["pa.1.2.1"])
        s.focus[.math] = ["pa.2.1.1"]
        #expect(Scheduler.next(subject: .math, state: s, now: now, limit: 50).map(\.key) == ["pa.2.1.1"])
        Learner.stockFromBank(subject: .math, state: &s, now: now)
        #expect(Learner.nextExercise(subject: .math, state: s, now: now)?.skillKey == "pa.2.1.1")
        // One-off: never saved.
        let saved = try JSONDecoder().decode(TutorState.self, from: JSONEncoder().encode(s))
        #expect(saved.focus.isEmpty)
    }

    func course(_ id: String, _ title: String) -> CourseBundle {
        let json = """
        {"format": "quire-curriculum", "version": 1, "id": "\(id)", "title": "\(title)", "subject": "math", "credit": "",
         "units": [{"title": "\(title) 1", "focus": "", "skills": ["\(id).1"], "intuition": null},
                   {"title": "\(title) 2", "focus": "", "skills": ["\(id).2"], "intuition": null}],
         "skills": [{"key": "\(id).1", "title": "a", "summary": "", "prerequisites": [], "examples": [], "lesson": null},
                    {"key": "\(id).2", "title": "b", "summary": "", "prerequisites": [], "examples": [], "lesson": null}],
         "exercises": []}
        """
        return try! CourseBundle.decode(Data(json.utf8))
    }

    @Test func coursePlanFollowsThePathAndTheGoalNamesItsLastCourse() {
        var s = TutorState()
        // Imported out of path order, as a batch import sorted by id does.
        course("algebra", "Algebra").apply(to: &s, now: now)
        course("prealgebra", "Pre-algebra").apply(to: &s, now: now)
        #expect(s.goals[.math]?.statement == "Finish Algebra")
        let later = now.addingTimeInterval(-1)  // nothing has started yet
        #expect(CoursePlan.needsRelayout(.math, state: s, now: later))
        CoursePlan.relayout(.math, state: &s, now: later)
        #expect(s.plans[.math]!.units.map(\.title) == ["Pre-algebra 1", "Pre-algebra 2", "Algebra 1", "Algebra 2"])
        #expect(!CoursePlan.needsRelayout(.math, state: s, now: later))
        CoursePlan.syncGoal(.math, state: &s)
        #expect(s.goals[.math]?.statement == "Finish Algebra")
        #expect(s.goals[.math]?.targetDate == s.plans[.math]!.units.last!.endDate)
        // Fewer minutes a day: longer units, a later end (one-skill units never go under 2 days).
        let end = s.plans[.math]!.units.last!.endDate
        s.profile.dailyMinutes[.math] = 5
        CoursePlan.relayout(.math, state: &s, now: later)
        #expect(s.plans[.math]!.units.last!.endDate > end)
        // A date the learner set on an up-to-date goal survives a launch-time sync.
        s.goals[.math]?.targetDate = end
        CoursePlan.syncGoal(.math, state: &s, whenStale: true)
        #expect(s.goals[.math]?.targetDate == end)
        // A goal the learner wrote is left alone.
        s.goals[.math]?.statement = "Be ready for the exam"
        CoursePlan.syncGoal(.math, state: &s)
        #expect(s.goals[.math]?.statement == "Be ready for the exam")
    }

    @Test func importKeepsModulesSectionsAndSources() {
        let s = imported()
        let o = s.outlines["pa"]
        #expect(o?.modules.map(\.title) == ["Whole Numbers", "Fractions"])
        #expect(o?.modules[0].sections.map(\.title) == ["1.1 Intro", "1.2 Add"])
        #expect(o?.modules[1].sections.map(\.title) == ["Add fractions"])  // no sections: one per skill
        #expect(o?.sources.map(\.kind) == [.book, .videos])
        #expect(o?.sources[1].videos.first?.seconds == 600)
        #expect(s.bank.filter { $0.choiceOptions != nil }.count == 6)
    }

    @Test func pathUsesImportedMilestonesAndRemembersTheChoice() {
        var s = imported()
        s.outlines["prealgebra"] = s.outlines["pa"]
        let path = LearningPath.current(.math, state: s)
        #expect(path?.id == "math-foundations")
        #expect(path?.milestones(s).count == 1)
        #expect(LearningPath.current(.language, state: s) == nil)
    }

    @Test func quizSpreadsAcrossTheSectionsSkills() throws {
        let s = imported()
        let paper = try #require(Exams.make(ExamScope(course: "pa", module: 0, section: 0), state: s))
        #expect(paper.exercises.count == 6)  // 3 exercises each for pa.1.1.1 and pa.1.1.2; quiz size is 8
        #expect(Set(paper.exercises.map(\.skillKey)) == ["pa.1.1.1", "pa.1.1.2"])
        #expect(paper.timeLimit == 16 * 60)
        #expect(paper.title == "Quiz: 1.1 Intro")
    }

    @Test func choiceOnlyPaperUsesPickingVersions() throws {
        let s = imported()
        let paper = try #require(Exams.make(ExamScope(course: "pa", module: 0), state: s, choiceOnly: true))
        #expect(paper.exercises.allSatisfy { $0.mode == .multipleChoice && $0.isChoiceVersion == true })
        let e = paper.exercises[0]
        #expect(e.choices.count == 4)
        #expect(e.choices[e.correctChoice!] == e.referenceAnswer)
    }

    @Test func choiceVersionIsStableAndKeepsTheRightAnswer() throws {
        let e = try #require(imported().bank.first { $0.choiceOptions != nil })
        let a = try #require(e.choiceVersion), b = try #require(e.choiceVersion)
        #expect(a.choices == b.choices)
        #expect(a.choices[a.correctChoice!] == e.choiceOptions!.options[0])
    }

    @Test func passingRecordsAttemptsAndMarksSkillsReady() throws {
        var s = imported()
        let scope = ExamScope(course: "pa", module: 0, section: 1)
        let paper = try #require(Exams.make(scope, state: s))
        let grades = Dictionary(uniqueKeysWithValues: paper.exercises.map { ($0.id, Grade(score: 1, verdict: .correct, feedback: "")) })
        let r = Exams.finish(paper, grades: grades, seconds: 60, into: &s, now: now)
        #expect(r.passed)
        #expect(s.attempts.count == paper.exercises.count)
        #expect(s.state("pa.1.2.1").pKnown >= Mastery.readyAt)
        #expect(Exams.passed(scope, state: s))
        #expect(Exams.recommended(LearningPath(id: "t", title: "", subject: .math, courseIDs: ["pa"]), state: s)
                == ExamScope(course: "pa", module: 0))
    }

    @Test func failingListsWeakSkillsAndUnansweredScoreZero() throws {
        var s = imported()
        let scope = ExamScope(course: "pa", module: 0, section: 0)
        let paper = try #require(Exams.make(scope, state: s))
        let first = paper.exercises[0]
        let r = Exams.finish(paper, grades: [first.id: Grade(score: 1, verdict: .correct, feedback: "")],
                             seconds: 60, into: &s, now: now)
        #expect(!r.passed)
        #expect(r.marks == 1 && r.total == paper.exercises.count)
        #expect(!r.weakSkills.isEmpty)
        #expect(s.attempts.count == 1)
    }

    @Test func choiceOnlyFlagSetByPickingAndClearedByWriting() throws {
        var s = imported()
        let e = try #require(s.bank.first { $0.choiceOptions != nil })
        let picked = try #require(e.choiceVersion)
        try Learner.record(picked, grade: Grade(score: 1, verdict: .correct, feedback: ""), usedHint: false, seconds: 5, into: &s, now: now)
        #expect(s.choiceOnlySkills.contains(e.skillKey))
        let written = Grade(score: 1, verdict: .correct, lines: [LineReading(text: "4")], feedback: "")
        try Learner.record(e, grade: written, usedHint: false, seconds: 5, into: &s, now: now)
        #expect(!s.choiceOnlySkills.contains(e.skillKey))
    }

    @Test func practiceNeverSeesHeldBackQuestionsAndPapersSkipPractisedOnes() throws {
        var s = imported()
        let reserve = Exams.reserved(s.bank)
        #expect(reserve.count == 4)  // 3 exercises per skill: one of each held back
        s.focus[.math] = ["pa.1.1.1", "pa.1.1.2"]
        Learner.stockFromBank(subject: .math, state: &s, now: now, minQueued: 5)
        #expect(!s.queue.isEmpty && s.queue.allSatisfy { !reserve.contains($0.id) })
        // Answer every practice question on the section: the quiz uses only the held-back ones.
        for e in s.queue { try Learner.record(e, grade: Grade(score: 1, verdict: .correct, feedback: ""), usedHint: false, seconds: 5, into: &s, now: now) }
        let scope = ExamScope(course: "pa", module: 0, section: 0)
        let paper = try #require(Exams.make(scope, state: s))
        #expect(Set(paper.exercises.map(\.id)).isSubset(of: reserve))
        #expect(paper.exercises.count == 2)
        // A retake may reuse earlier exam questions, never practice ones.
        Exams.finish(paper, grades: [:], seconds: 60, into: &s, now: now + 60)
        let retake = try #require(Exams.make(scope, state: s))
        #expect(Set(retake.exercises.map(\.id)) == Set(paper.exercises.map(\.id)))
    }

    @Test func aSectionWithEveryHeldSkillReadyOffersItsQuiz() {
        var s = imported()
        s.selectedPaths[.math] = nil
        s.outlines["prealgebra"] = s.outlines["pa"]
        #expect(Exams.ready(.math, state: s, now: now).isEmpty)
        for k in ["pa.1.1.1", "pa.1.1.2"] { var st = s.state(k); st.pKnown = 0.9; s.skillStates[k] = st }
        #expect(Exams.ready(.math, state: s, now: now) == [ExamScope(course: "pa", module: 0, section: 0)])
    }

    @Test func paperNeverRepeatsAnExerciseID() throws {
        var s = imported()
        var twin = s.bank[0]
        twin.prompt = "a different exercise with the same id"
        s.bank.append(twin)
        let paper = try #require(Exams.make(ExamScope(course: "pa", module: 0), state: s))
        #expect(Set(paper.exercises.map(\.id)).count == paper.exercises.count)
    }

    @Test func newerVersionDropsSkillsItNoLongerHas() throws {
        var s = imported()
        s.skills["pa.9.nederland"] = Skill(key: "pa.9.nederland", subject: .math, title: "Old part", summary: "")
        s.bank.append(Exercise(skillKey: "pa.9.nederland", subject: .math, difficulty: 3, mode: .handwriting, prompt: "q", referenceAnswer: "a"))
        s.skills["other.1"] = Skill(key: "other.1", subject: .math, title: "Another course", summary: "")
        var b = bundle()
        b.version = 2
        #expect(b.apply(to: &s, now: now))
        #expect(s.skills["pa.9.nederland"] == nil)
        #expect(!s.bank.contains { $0.skillKey == "pa.9.nederland" })
        #expect(s.skills["other.1"] != nil)
        #expect(s.skills["pa.1.1.1"] != nil)
    }

    @Test func oldStateWithoutPathFieldsStillLoads() throws {
        let s = try JSONDecoder().decode(TutorState.self, from: Data("{}".utf8))
        #expect(s.outlines.isEmpty && s.examResults.isEmpty && s.choiceOnlySkills.isEmpty)
    }
}
