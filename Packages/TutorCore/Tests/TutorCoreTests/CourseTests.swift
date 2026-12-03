import Foundation
import Testing
@testable import TutorCore

@Suite struct CourseTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func bundle(version: Int = 1, rule: String = "Add the numerators.") -> CourseBundle {
        let json = """
        {"format": "quire-curriculum", "version": \(version), "id": "pa", "title": "Pre-algebra", "subject": "math",
         "credit": "OpenStax",
         "units": [{"title": "Whole Numbers", "focus": "", "skills": ["pa.1", "pa.2"], "intuition": null},
                   {"title": "Fractions", "focus": "", "skills": ["pa.3"],
                    "intuition": {"videoID": "v9", "start": 0, "end": 600, "title": "Why fractions", "channel": "3Blue1Brown"}}],
         "skills": [
          {"key": "pa.1", "title": "Add whole numbers", "summary": "", "prerequisites": [], "examples": ["2 + 3"], "lesson": null},
          {"key": "pa.2", "title": "Subtract whole numbers", "summary": "", "prerequisites": ["pa.1"], "examples": [], "lesson": null},
          {"key": "pa.3", "title": "Add fractions", "summary": "", "prerequisites": ["pa.2"], "examples": [],
           "lesson": {"clip": {"videoID": "v1", "start": 70, "end": 360, "title": "Fractions", "channel": "Professor Leonard"},
                      "rule": "\(rule)", "why": "", "example": null, "mistake": "", "sourceRef": "OpenStax"}}],
         "exercises": [
          {"id": "00000000-0000-0000-0000-000000000001", "skill": "pa.1", "difficulty": 2, "prompt": "2 + 3", "answer": "5"},
          {"id": "00000000-0000-0000-0000-000000000002", "skill": "pa.1", "difficulty": 2, "prompt": "4 + 4", "answer": "8"},
          {"id": "00000000-0000-0000-0000-000000000003", "skill": "pa.1", "difficulty": 3, "prompt": "17 + 25", "answer": "42"},
          {"id": "00000000-0000-0000-0000-000000000004", "skill": "pa.1", "difficulty": 5, "prompt": "hard", "answer": "x"},
          {"id": "00000000-0000-0000-0000-000000000005", "skill": "pa.3", "difficulty": 2, "prompt": "1/4 + 2/4", "answer": "3/4"}]}
        """
        return try! CourseBundle.decode(Data(json.utf8))
    }

    @Test func languageCourseSetsTargetLanguageAndKeepsAudio() throws {
        let json = """
        {"format": "quire-curriculum", "version": 1, "id": "nva", "title": "Nederlands voor anderstaligen",
         "subject": "language", "credit": "Delftse methode", "language": "Dutch",
         "units": [{"title": "Les 1", "focus": "", "skills": ["nva.1.dictee"], "intuition": null}],
         "skills": [{"key": "nva.1.dictee", "title": "Dictee", "summary": "", "prerequisites": [], "examples": [],
                     "lesson": {"audio": {"file": "nva/les01.m4a", "start": 0}, "rule": "Hallo, ik ben Inge.",
                                "why": "", "mistake": "", "sourceRef": ""}}],
         "exercises": [{"id": "00000000-0000-0000-0000-000000000009", "skill": "nva.1.dictee", "difficulty": 3,
                        "prompt": "Listen and write what you hear.", "answer": "Hallo, ik ben Inge.",
                        "audio": {"file": "nva/les01.m4a", "start": 2.5, "end": 4.1}}]}
        """
        var s = TutorState()
        s.profile.targetLanguage = "English"
        #expect(try CourseBundle.decode(Data(json.utf8)).apply(to: &s, now: now))
        #expect(s.profile.targetLanguage == "Dutch")
        #expect(s.bank.first?.audio == AudioClip(file: "nva/les01.m4a", start: 2.5, end: 4.1))
        #expect(s.skills["nva.1.dictee"]?.lesson?.audio?.file == "nva/les01.m4a")
        #expect(s.plans[.language]?.units.count == 1)
    }

    @Test func multipleChoiceAndPicturesComeThrough() throws {
        let json = """
        {"format": "quire-curriculum", "version": 1, "id": "twr", "title": "Tweede ronde", "subject": "language",
         "credit": "", "units": [{"title": "17", "focus": "", "skills": ["twr.17.nederland"], "intuition": null}],
         "skills": [{"key": "twr.17.nederland", "title": "Nederland", "summary": "", "prerequisites": [], "examples": [],
                     "lesson": {"rule": "De Deltawerken...", "why": "", "mistake": "", "sourceRef": "",
                                "images": ["twr/fig/a.jpg"], "pages": ["twr/pages/p106.jpg"]}}],
         "exercises": [{"id": "00000000-0000-0000-0000-000000000010", "skill": "twr.17.nederland", "difficulty": 3,
                        "prompt": "Wanneer was de watersnoodramp?", "answer": "1953",
                        "choices": ["1916", "1953", "1932", "1986"], "correct": 1}]}
        """
        var s = TutorState()
        try CourseBundle.decode(Data(json.utf8)).apply(to: &s, now: now)
        let ex = try #require(s.bank.first)
        #expect(ex.mode == .multipleChoice)
        #expect(ex.choices.count == 4 && ex.correctChoice == 1)
        #expect(s.skills["twr.17.nederland"]?.lesson?.images == ["twr/fig/a.jpg"])
        #expect(s.skills["twr.17.nederland"]?.lesson?.pages == ["twr/pages/p106.jpg"])
    }

    @Test func dictationIsGradedWordByWord() async throws {
        let llm = FakeLLM([#"{"score":1,"verdict":"correct","lines":[],"feedback":"","stepIssues":[],"errorTags":[],"misconception":""}"#])
        let ex = Exercise(skillKey: "nva.1.dictee", subject: .language, difficulty: 3, mode: .handwriting,
                          prompt: "Listen and write what you hear.", referenceAnswer: "Hallo, ik ben Inge.",
                          audio: AudioClip(file: "nva/les01.m4a", start: 2.5, end: 4.1))
        _ = try await Tutor(llm: llm).grade(ex, answer: .handwriting(png: Data()), profile: Profile())
        #expect(llm.prompts[0].contains("This is a dictation"))
        let plain = FakeLLM([#"{"score":1,"verdict":"correct","lines":[],"feedback":"","stepIssues":[],"errorTags":[],"misconception":""}"#])
        var other = ex; other.audio = nil
        _ = try await Tutor(llm: plain).grade(other, answer: .handwriting(png: Data()), profile: Profile())
        #expect(!plain.prompts[0].contains("This is a dictation"))
    }

    @Test func rejectsOtherJSON() {
        #expect(throws: (any Error).self) { try CourseBundle.decode(Data(#"{"format": "x"}"#.utf8)) }
    }

    @Test func importAddsSkillsBankAndDatedPlan() {
        var s = TutorState()
        s.profile.dailyMinutes[.math] = 15
        #expect(bundle().apply(to: &s, now: now))
        #expect(s.skills.count == 3)
        #expect(s.skills["pa.3"]?.lesson?.clip?.start == 70)
        #expect(s.bank.count == 5)
        #expect(s.bank.allSatisfy { $0.mode == .handwriting && $0.subject == .math })
        let units = s.plans[.math]!.units
        #expect(units.map(\.title) == ["Whole Numbers", "Fractions"])
        // 2 skills x 15 min at 15 min a day is 2 days; the next unit starts when it ends.
        #expect(units[0].startDate == now)
        #expect(units[1].startDate == units[0].endDate)
        #expect(units[1].intuition?.videoID == "v9")
        #expect(s.goals[.math]?.targetDate == units[1].endDate)
        #expect(s.courses["pa"] == 1)
    }

    @Test func courseGoesBeforeUnitsFromOwnMaterial() {
        var s = TutorState()
        let past = now.addingTimeInterval(-86_400 * 7)
        s.skills["alg.factor"] = Skill(key: "alg.factor", subject: .math, title: "Factoring", summary: "")
        s.plans[.math] = LearningPlan(subject: .math, summary: "", strategy: "", units: [
            PlanUnit(title: "Factoring toolkit", skillKeys: ["alg.factor"], startDate: past, endDate: past.addingTimeInterval(86_400), focus: "")
        ], createdAt: past, revision: 1)
        s.goals[.math] = Goal(subject: .math, statement: "Pass math", targetDate: past, startDate: past)
        bundle().apply(to: &s, now: now)
        let units = s.plans[.math]!.units
        #expect(units.map(\.title) == ["Whole Numbers", "Fractions", "Factoring toolkit"])
        #expect(units[0].startDate == now)
        #expect(units[2].startDate == units[1].endDate)
        #expect(units[2].endDate == units[2].startDate.addingTimeInterval(86_400))
        #expect(Learner.nextExercise(subject: .math, state: { var t = s; Learner.stockFromBank(subject: .math, state: &t, now: now); return t }(), now: now)?.skillKey == "pa.1")
        #expect(s.goals[.math]?.statement == "Pass math")
        #expect(s.goals[.math]?.targetDate == units[2].endDate)
    }

    @Test func secondCourseFollowsTheFirst() {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        var b = bundle()
        b.id = "alg"; b.title = "Algebra"
        b.units = [.init(title: "Equations", focus: "", skills: ["alg.1"], intuition: nil)]
        b.skills = [.init(key: "alg.1", title: "Solve", summary: "", prerequisites: [], examples: [], lesson: nil)]
        b.exercises = []
        b.apply(to: &s, now: now)
        let units = s.plans[.math]!.units
        #expect(units.map(\.title) == ["Whole Numbers", "Fractions", "Equations"])
        #expect(units[2].startDate == units[1].endDate)
    }

    @Test func sameVersionIsANoOp() {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        #expect(!bundle().apply(to: &s, now: now))
        #expect(s.bank.count == 5)
        #expect(s.plans[.math]!.units.count == 2)
    }

    @Test func newerVersionUpdatesLessonsKeepsProgressAndDates() {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        var known = SkillState(); known.pKnown = 0.9
        s.skillStates["pa.1"] = known
        let dates = s.plans[.math]!.units.map(\.startDate)
        #expect(bundle(version: 2, rule: "Same denominator: add the tops.").apply(to: &s, now: now.addingTimeInterval(86_400 * 5)))
        #expect(s.skills["pa.3"]?.lesson?.rule == "Same denominator: add the tops.")
        #expect(s.skillStates["pa.1"]?.pKnown == 0.9)
        #expect(s.bank.count == 5)
        #expect(s.plans[.math]!.units.map(\.startDate) == dates)
    }

    @Test func practiceDrawsFromBankBeforeGenerating() {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        let short = Learner.stockFromBank(subject: .math, state: &s, now: now)
        // pa.1 is the first open skill at difficulty 2: three bank exercises within 1 of it, not the difficulty-5 one,
        // less the one held back for exams.
        let queued = s.queue.filter { $0.skillKey == "pa.1" }
        #expect(queued.count == 2)
        #expect(!queued.contains { Exams.reserved(s.bank).contains($0.id) })
        #expect(!queued.contains { $0.difficulty == 5 })
        #expect(!short.contains { $0.key == "pa.1" })
        #expect(Learner.nextExercise(subject: .math, state: s, now: now)?.skillKey == "pa.1")
    }

    @Test func fallbackExercisesComeAfterPrimaryOnes() {
        // OpenStax is the fallback: its exercises wait even when they sit closer to the skill's difficulty.
        var b = bundle()
        b.exercises = (1...5).map { i in
            CourseBundle.BundleExercise(id: UUID(uuidString: "00000000-0000-0000-0000-00000000001\(i)")!, skill: "pa.1",
                                        difficulty: i <= 2 ? 2 : 3, prompt: "q\(i)", answer: "a", fallback: i <= 2 ? true : nil)
        }
        var s = TutorState()
        b.apply(to: &s, now: now)
        #expect(s.bank.filter { $0.isFallback == true }.count == 2)
        Learner.stockFromBank(subject: .math, state: &s, now: now)
        let queued = s.queue.filter { $0.skillKey == "pa.1" }
        #expect(queued.count == 3)  // two of the five are held back for exams, so one fallback is needed
        #expect(queued.prefix(2).allSatisfy { $0.isFallback != true })
    }

    @Test func usedBankExercisesAreNotQueuedAgain() throws {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        Learner.stockFromBank(subject: .math, state: &s, now: now)
        let first = s.queue.first { $0.skillKey == "pa.1" }!
        let grade = Grade(score: 1, verdict: .correct, lines: [], feedback: "", stepIssues: [], errorTags: [], misconception: "")
        try Learner.record(first, grade: grade, usedHint: false, seconds: 30, into: &s, now: now)
        s.queue.removeAll()
        Learner.stockFromBank(subject: .math, state: &s, now: now)
        #expect(!s.queue.contains { $0.id == first.id })
    }

    @Test func skillWithoutBankExercisesIsReportedShort() {
        var s = TutorState()
        bundle().apply(to: &s, now: now)
        s.bank.removeAll { $0.skillKey == "pa.1" }
        let short = Learner.stockFromBank(subject: .math, state: &s, now: now)
        #expect(short.contains { $0.key == "pa.1" })
    }

    @Test func sentenceWordComesThroughAndChangesTheGrading() async throws {
        let json = """
        {"format": "quire-curriculum", "version": 1, "id": "nva", "title": "NVA", "subject": "language", "credit": "",
         "units": [{"title": "1", "focus": "", "skills": ["nva.01.woorden"], "intuition": null}],
         "skills": [{"key": "nva.01.woorden", "title": "Woorden", "summary": "", "prerequisites": [], "examples": [], "lesson": null}],
         "exercises": [{"id": "00000000-0000-0000-0000-000000000020", "skill": "nva.01.woorden", "difficulty": 2,
                        "prompt": "Write your own Dutch sentence with the word for: teacher", "answer": "Ik ben de docent.",
                        "sentence": "de docent"}]}
        """
        var s = TutorState()
        try CourseBundle.decode(Data(json.utf8)).apply(to: &s, now: now)
        let ex = try #require(s.bank.first)
        #expect(ex.sentenceWord == "de docent")
        let reply = #"{"score":1,"verdict":"correct","lines":[],"feedback":"","stepIssues":[],"errorTags":[],"misconception":""}"#
        let llm = FakeLLM([reply])
        _ = try await Tutor(llm: llm).grade(ex, answer: .handwriting(png: Data()), profile: Profile())
        #expect(llm.prompts[0].contains("own Dutch sentence using the word \"de docent\""))
        var plain = ex; plain.sentenceWord = nil
        let other = FakeLLM([reply])
        _ = try await Tutor(llm: other).grade(plain, answer: .handwriting(png: Data()), profile: Profile())
        #expect(!other.prompts[0].contains("own Dutch sentence using"))
    }
}
