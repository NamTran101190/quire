#if DEBUG
import Foundation
import PencilKit
import TutorCore

/// Sample learner for checking screens in the simulator. Synthetic data, never saved over real data.
enum DemoData {
    static func state(now: Date = .now) -> TutorState {
        let day: TimeInterval = 86_400
        var s = TutorState()
        s.profile = Profile(nativeLanguage: "Vietnamese", targetLanguage: "English",
                            dailyMinutes: [.language: 20, .math: 15], restDaysPerWeek: 2)

        let english: [(String, String, [String])] = [
            ("past-simple-irregular", "Past simple, irregular verbs", []),
            ("present-perfect-vs-past", "Present perfect vs past simple", ["past-simple-irregular"]),
            ("present-perfect-continuous", "Present perfect continuous", ["present-perfect-vs-past"]),
            ("articles-countable", "Articles with countable nouns", []),
            ("articles-uncountable", "Articles with uncountable nouns", ["articles-countable"]),
            ("linking-contrast", "Linking words for contrast", []),
            ("linking-cause", "Linking words for cause and effect", []),
            ("comparatives", "Comparatives and superlatives", []),
            ("task1-trends", "Task 1: describing trends", ["comparatives"]),
            ("task1-charts", "Task 1: comparing charts", ["task1-trends"]),
            ("task2-opinion", "Task 2: opinion essays", ["linking-contrast"]),
            ("task2-discussion", "Task 2: discussion essays", ["task2-opinion"]),
        ]
        let math: [(String, String, [String])] = [
            ("order-of-operations", "Order of operations with fractions", []),
            ("like-terms", "Combining like terms", ["order-of-operations"]),
            ("distributing", "Distributing over brackets", ["like-terms"]),
            ("two-step", "One-step and two-step equations", []),
            ("distributing-negative", "Distributing a negative number", ["distributing"]),
            ("both-sides", "Variables on both sides", ["two-step"]),
            ("equations-fractions", "Equations with fractions", ["distributing"]),
            ("rearranging", "Rearranging formulas", ["both-sides"]),
            ("inequality-line", "Inequalities on a number line", []),
            ("inequality-solve", "Solving inequalities", ["inequality-line"]),
            ("inequality-negative", "Multiplying inequalities by a negative", ["inequality-solve"]),
            ("compound-inequality", "Compound inequalities", ["inequality-solve"]),
            ("rates", "Word problems: rates", []),
            ("mixtures", "Word problems: mixtures", []),
            ("ages", "Word problems: ages", []),
            ("perimeter", "Word problems: perimeter", []),
        ]
        s.merge(english.map { Skill(key: $0.0, subject: .language, title: $0.1, summary: "", prerequisites: $0.2) })
        s.merge(math.map { Skill(key: $0.0, subject: .math, title: $0.1, summary: "", prerequisites: $0.2) })

        s.goals[.language] = Goal(subject: .language, statement: "IELTS Writing 6.5", targetDate: now + 115 * day, startDate: now - 50 * day)
        s.goals[.math] = Goal(subject: .math, statement: "Finish Algebra 1", targetDate: now + 130 * day, startDate: now - 110 * day)
        s.plans[.language] = LearningPlan(subject: .language, summary: "Grammar first, then the two writing tasks.", strategy: "", units: [
            PlanUnit(title: "Tenses", skillKeys: ["past-simple-irregular", "present-perfect-vs-past", "present-perfect-continuous"], startDate: now - 50 * day, endDate: now - 20 * day, focus: ""),
            PlanUnit(title: "Articles and Linking", skillKeys: ["articles-countable", "articles-uncountable", "linking-contrast", "linking-cause"], startDate: now - 19 * day, endDate: now + 12 * day, focus: ""),
            PlanUnit(title: "Writing Task 1", skillKeys: ["comparatives", "task1-trends", "task1-charts"], startDate: now + 13 * day, endDate: now + 60 * day, focus: ""),
            PlanUnit(title: "Writing Task 2", skillKeys: ["task2-opinion", "task2-discussion"], startDate: now + 61 * day, endDate: now + 115 * day, focus: ""),
        ], createdAt: now - 50 * day, revision: 2)
        s.plans[.math] = LearningPlan(subject: .math, summary: "", strategy: "", units: [
            PlanUnit(title: "Expressions", skillKeys: ["order-of-operations", "like-terms", "distributing"], startDate: now - 110 * day, endDate: now - 60 * day, focus: ""),
            PlanUnit(title: "Linear Equations", skillKeys: ["two-step", "distributing-negative", "both-sides", "equations-fractions", "rearranging"], startDate: now - 59 * day, endDate: now + 16 * day, focus: ""),
            PlanUnit(title: "Inequalities", skillKeys: ["inequality-line", "inequality-solve", "inequality-negative", "compound-inequality"], startDate: now + 17 * day, endDate: now + 70 * day, focus: ""),
            PlanUnit(title: "Word Problems", skillKeys: ["rates", "mixtures", "ages", "perimeter"], startDate: now + 71 * day, endDate: now + 125 * day, focus: ""),
        ], createdAt: now - 110 * day, revision: 3)

        func learned(_ key: String, at: Date, retained: Date? = nil, due: Date? = nil) {
            var st = SkillState()
            st.pKnown = 0.97; st.attempts = 7; st.difficulty = 3; st.intervalDays = 10
            st.learnedAt = at; st.retainedAt = retained; st.lastPracticed = retained ?? at
            st.nextReview = due ?? now + 10 * day
            s.skillStates[key] = st
        }
        func learning(_ key: String, p: Double, attempts: Int = 3) {
            var st = SkillState()
            st.pKnown = p; st.attempts = attempts; st.recentScores = [0.6, 0.8]; st.lastPracticed = now - day; st.nextReview = now
            s.skillStates[key] = st
        }
        learned("past-simple-irregular", at: now - 40 * day, retained: now - 25 * day)
        learned("present-perfect-vs-past", at: now - 30 * day, retained: now - 12 * day, due: now - day)
        learned("present-perfect-continuous", at: now - 22 * day, due: now - 2 * day)
        learned("articles-countable", at: now - 9 * day)
        learned("linking-contrast", at: now - 3 * day)
        learning("articles-uncountable", p: 0.6)
        learning("linking-cause", p: 0.4, attempts: 2)

        learned("order-of-operations", at: now - 90 * day, retained: now - 70 * day)
        learned("like-terms", at: now - 80 * day, retained: now - 50 * day)
        learned("distributing", at: now - 65 * day, retained: now - 20 * day, due: now - day)
        learned("two-step", at: now - 45 * day, retained: now - 28 * day)
        learned("both-sides", at: now - 14 * day)
        var neg = SkillState()
        neg.pKnown = 0.7; neg.attempts = 9; neg.recentScores = [0.3, 0.7]; neg.learnedAt = now - 30 * day; neg.needsReview = true
        neg.lastPracticed = now - 2 * day; neg.nextReview = now
        s.skillStates["distributing-negative"] = neg
        learning("equations-fractions", p: 0.45)

        // Practice days over the last two weeks, with two rest days.
        let mathTags = ["sign-error", "sign-error", "distribution-error", "sign-error", "fraction-clearing"]
        let englishTags = ["verb-form", "article-missing", "verb-form", "verb-form", "since-for"]
        for back in stride(from: 13, through: 1, by: -1) where back != 4 && back != 9 {
            let date = now - Double(back) * day
            for (i, key) in ["equations-fractions", "distributing-negative", "both-sides"].enumerated() {
                let tag = mathTags[(back + i) % mathTags.count]
                s.attempts.append(attempt(key, .math, at: date + Double(i) * 300, score: i == 1 ? 0.5 : 0.9, tags: i == 1 ? [tag] : []))
            }
            for (i, key) in ["articles-uncountable", "linking-cause", "linking-contrast"].enumerated() {
                let tag = englishTags[(back + i) % englishTags.count]
                s.attempts.append(attempt(key, .language, at: date + 3600 + Double(i) * 300, score: i == 0 ? 0.5 : 0.9, tags: i == 0 ? [tag] : []))
            }
        }

        s.materials = [
            Material(subject: .math, title: "Algebra 1 workbook, chapters 3 to 5", kind: .pdf, fileName: "demo.pdf", addedAt: now - 110 * day,
                     skillKeys: math.map(\.0)),
            Material(subject: .language, title: "Scan, 14 November", kind: .pdf, fileName: "demo2.pdf", addedAt: now - 6 * day,
                     skillKeys: Array(english.prefix(4).map(\.0))),
            Material(subject: .language, title: "IELTS band descriptors", kind: .text, fileName: "demo3.txt", addedAt: now - 50 * day,
                     skillKeys: Array(english.suffix(6).map(\.0))),
        ]

        // Ready exercises for whatever comes first.
        for subject in Subject.allCases {
            for (n, item) in Scheduler.next(subject: subject, state: s, now: now, limit: 4).enumerated() {
                for k in 0..<3 {
                    s.queue.append(exercise(item, subject, first: n == 0 && k == 0, title: s.skills[item.key]?.title ?? item.key))
                }
            }
        }
        return s
    }

    /// `-demo -lessons`: a new Calculus 1 unit with a Big Picture video and a lesson on its first skill.
    /// Clips and wording come from the test digests of Professor Leonard's Calculus 1 lectures.
    static func lessonState(now: Date = .now) -> TutorState {
        let day: TimeInterval = 86_400
        var s = TutorState()
        s.profile = Profile(nativeLanguage: "English", targetLanguage: "English", dailyMinutes: [.math: 20])
        let lecture = "Calculus 1 Lecture 0.1: Lines, Angle of Inclination, and the Distance Formula"
        let slope = Lesson(
            clip: VideoClip(videoID: "fYyARMqiaag", start: 70, end: 360, title: lecture, channel: "Professor Leonard"),
            rule: "m = (y₂ − y₁) / (x₂ − x₁)",
            why: "Slope is the rise over the run between any two points on the line.",
            example: WorkedExample(problem: "Through (−2, −3) and (8, 2):", steps: ["m = (2 − (−3)) / (8 − (−2))"], answer: "m = 5 / 10 = 1/2"),
            mistake: "Subtracting a negative. Keep it in brackets: 2 − (−3) is 5, not −1.")
        let topics: [(String, String)] = [
            ("slope-formula", "Slope from two points"), ("point-slope", "Point-slope form of a line"),
            ("parallel-perpendicular", "Parallel and perpendicular lines"), ("what-is-a-function", "What a function is"),
            ("natural-domain", "Natural domain"), ("vertical-line-test", "Vertical line test"),
            ("piecewise", "Piecewise functions and absolute value"),
        ]
        s.merge(topics.enumerated().map { i, t in
            Skill(key: t.0, subject: .math, title: t.1, summary: "", prerequisites: i == 0 ? [] : [topics[i - 1].0],
                  lesson: i == 0 ? slope : nil)
        })
        s.goals[.math] = Goal(subject: .math, statement: "Calculus 1", targetDate: now + 120 * day, startDate: now)
        s.plans[.math] = LearningPlan(subject: .math, summary: "", strategy: "", units: [
            PlanUnit(title: "Calculus 1: the core ideas", skillKeys: topics.map(\.0), startDate: now, endDate: now + 30 * day, focus: "",
                     intuition: VideoClip(videoID: "WUvTyaaNkzM", start: 0, end: 1025, title: "The essence of calculus", channel: "3Blue1Brown")),
        ], createdAt: now, revision: 1)
        for k in 0..<3 {
            s.queue.append(Exercise(skillKey: "slope-formula", subject: .math, difficulty: 2, mode: .handwriting,
                                    prompt: k == 0 ? "Find the slope of the line through (−1, 5) and (3, −3)." : "Find the slope of the line through (2, 7) and (−4, 1).",
                                    referenceAnswer: k == 0 ? "m = −2" : "m = 1",
                                    solutionSteps: k == 0 ? ["m = (−3 − 5) / (3 − (−1))", "m = −8 / 4"] : ["m = (1 − 7) / (−4 − 2)", "m = −6 / −6"],
                                    hint: "Label the points first: (x₁, y₁) and (x₂, y₂)."))
        }
        // -lessonsAt lesson|practice skips the earlier stages, for checking screens without taps.
        let at = Launch.value("-lessonsAt")
        if at == "lesson" || at == "practice" { s.markBigPictureDone(s.plans[.math]!.units[0].intuition!) }
        if at == "practice" { s.markLessonSeen("slope-formula") }
        return s
    }

    static func attempt(_ key: String, _ subject: Subject, at: Date, score: Double, tags: [String]) -> Attempt {
        let ex = Exercise(skillKey: key, subject: subject, difficulty: 2, mode: .handwriting, prompt: "Sample", referenceAnswer: "")
        let grade = Grade(score: score, verdict: score >= 0.8 ? .correct : .partial, feedback: "", errorTags: tags)
        return Attempt(exercise: ex, grade: grade, usedHint: false, seconds: 90, at: at)
    }

    static func exercise(_ item: ScheduledSkill, _ subject: Subject, first: Bool, title: String) -> Exercise {
        if subject == .math {
            return Exercise(skillKey: item.key, subject: .math, difficulty: item.difficulty, mode: .handwriting,
                            prompt: first ? "Solve for x. Show each step on its own line.\n(x + 3) / 4 = (2x − 1) / 3"
                                          : "Practise \(title.lowercased()). Show each step on its own line.",
                            referenceAnswer: "x = 13/5",
                            solutionSteps: ["3(x + 3) = 4(2x − 1)", "3x + 9 = 8x − 4", "13 = 5x"],
                            hint: "Clear both fractions first: multiply each side by 12.")
        }
        return Exercise(skillKey: item.key, subject: .language, difficulty: item.difficulty, mode: .handwriting,
                        prompt: first ? "Write one sentence about something you started in the past and still do. Use since or for."
                                      : "Write two sentences that use \(title.lowercased()).",
                        referenceAnswer: "I have been learning English since 2019.",
                        solutionSteps: ["I have learned English since 2019."],
                        hint: "Think about which form of the verb follows \"have\".")
    }
}

extension DemoData {
    static func pendingImport(_ state: TutorState) -> PendingImport {
        let found = [
            Skill(key: "quadratics-factor", subject: .math, title: "Factorising quadratics", summary: "", prerequisites: ["distributing"]),
            Skill(key: "quadratics-formula", subject: .math, title: "The quadratic formula", summary: "", prerequisites: ["quadratics-factor"]),
            Skill(key: "completing-square", subject: .math, title: "Completing the square", summary: "", prerequisites: ["quadratics-factor"]),
            Skill(key: "distributing", subject: .math, title: "Distributing over brackets", summary: ""),
        ]
        return PendingImport(material: Material(subject: .math, title: "Chapter 6: quadratics", kind: .pdf, fileName: "demo4.pdf"),
                             review: SkillReview(found: found, map: state))
    }
}

/// Canned model answers, chosen by what the prompt asks for.
struct DemoLLM: LLMClient {
    func structured(system: String, input: [LLMInput], schema: JSONValue, effort: Effort) async throws -> Data {
        try await Task.sleep(for: .milliseconds(600))
        let text = input.compactMap { if case .text(let t) = $0 { t } else { nil } }.joined(separator: "\n")
        let json: String
        if text.contains("as they confirmed it") {
            json = Self.mathGrade(confirmed: true)
        } else if text.contains("handwritten answer") {
            json = text.contains("mathematical working") ? Self.mathGrade(confirmed: false) : Self.englishGrade
        } else if text.contains("exercises. The learner answers") {
            json = #"{"exercises":[{"mode":"handwriting","prompt":"Write the next step of your working on its own line.","choices":[],"correctChoice":-1,"referenceAnswer":"x = 2","solutionSteps":["Step one","Step two"],"hint":"Start from the left side."}]}"#
        } else if text.contains("Break this material") {
            json = #"{"skills":[{"key":"quadratics-factor","title":"Factorising quadratics","summary":"","prerequisites":["distributing"],"examples":["x^2 + 5x + 6"]},{"key":"quadratics-formula","title":"The quadratic formula","summary":"","prerequisites":["quadratics-factor"],"examples":[]},{"key":"distributing","title":"Distributing over brackets","summary":"","prerequisites":[],"examples":["3(x + 2)"]}]}"#
        } else if text.contains("Build a plan") {
            let keys = text.split(separator: "\n").compactMap { line -> String? in
                guard line.hasPrefix("- "), line.contains(" | ") else { return nil }
                return String(line.dropFirst(2).split(separator: " | ").first ?? "")
            }
            let today = DayFormat.string(.now)
            let end = DayFormat.string(.now.addingTimeInterval(90 * 86_400))
            let list = keys.map { "\"\($0)\"" }.joined(separator: ",")
            json = #"{"summary":"One unit at a time, with review mixed in.","strategy":"Mix review.","units":[{"title":"Everything","skillKeys":[\#(list)],"startDate":"\#(today)","endDate":"\#(end)","focus":"All skills"}]}"#
        } else {
            throw LLMError.api("The demo model has no answer for this request.")
        }
        return Data(json.utf8)
    }

    static func mathGrade(confirmed: Bool) -> String {
        let alt = confirmed ? "[]" : #"["x = z"]"#
        return #"""
        {"score":0.5,"verdict":"partial","lines":[
          {"text":"3(x+3) = 4(2x−1)","alternatives":[],"note":"","slip":false},
          {"text":"3x + 9 = 8x − 1","alternatives":[],"note":"First slip. Check 4 × (−1).","slip":true},
          {"text":"10 = 5x","alternatives":[],"note":"Follows from line 2.","slip":false},
          {"text":"x = 2","alternatives":\#(alt),"note":"Follows from line 2.","slip":false}],
         "feedback":"Line 1 is right. On line 2, look again at how 4 multiplies −1. Fix that line on the page and the rest follows.",
         "stepIssues":[{"location":"line 2","issue":"4 × (−1) is not −1","fix":"3x + 9 = 8x − 4"}],
         "errorTags":["sign-error"],"misconception":""}
        """#
    }

    static let englishGrade = #"""
    {"score":0.6,"verdict":"partial","lines":[
      {"text":"I have learn English","alternatives":[],"note":"First slip. The verb after \"have\".","slip":true},
      {"text":"since 2019 year.","alternatives":[],"note":"Good use of \"since\".","slip":false}],
     "feedback":"After \"have\", which form of \"learn\" goes there? Fix it on the page.",
     "stepIssues":[{"location":"line 1","issue":"verb form after have","fix":"I have learned English since 2019."}],
     "errorTags":["verb-form"],"misconception":""}
    """#
}

/// Four lines of pretend handwriting, so margin notes can be checked without a Pencil.
enum DemoInk {
    static func drawing(lines: Int = 4) -> PKDrawing {
        var strokes: [PKStroke] = []
        let ink = PKInk(.pen, color: .black)
        for line in 0..<lines {
            let baseY = 260.0 + Double(line) * 90
            var x = 56.0
            for word in 0..<(line == 3 ? 3 : 5) {
                let width = 30.0 + Double((word * 7 + line * 3) % 4) * 14
                var points: [PKStrokePoint] = []
                for i in 0...24 {
                    let t = Double(i) / 24
                    let px = x + t * width
                    let py = baseY - 22 * abs(sin(t * .pi * 2.5)) - 4
                    points.append(PKStrokePoint(location: CGPoint(x: px, y: py), timeOffset: t, size: CGSize(width: 3, height: 3),
                                                opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2))
                }
                strokes.append(PKStroke(ink: ink, path: PKStrokePath(controlPoints: points, creationDate: .now)))
                x += width + 22
            }
        }
        return PKDrawing(strokes: strokes)
    }
}
#endif
