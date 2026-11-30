import Foundation

/// Model calls: material to skills, skills to plan, skill to exercises, answer to grade.
/// Pure request/response; the caller owns state.
public struct Tutor: Sendable {
    public var llm: any LLMClient

    public init(llm: any LLMClient) { self.llm = llm }

    // MARK: Ingest

    struct ExtractedSkills: Decodable { var skills: [ExtractedSkill] }
    struct ExtractedSkill: Decodable {
        var key: String; var title: String; var summary: String
        var prerequisites: [String]; var examples: [String]
    }

    public func extractSkills(from material: LLMInput, title: String, subject: Subject,
                              profile: Profile, existing: [Skill]) async throws -> [Skill] {
        let known = existing.map { "- \($0.key): \($0.title)" }.joined(separator: "\n")
        let prompt = """
        Material title: \(title)
        Subject: \(subjectLine(subject, profile))

        Skills already in the learner's map (reuse these keys when the material covers the same thing):
        \(known.isEmpty ? "(none)" : known)

        Break this material into small, testable skills in teaching order. One skill = one thing a
        learner can practise and be checked on in a few minutes (e.g. "present perfect vs past simple",
        "factorising quadratics with a = 1"). Use short kebab-case keys. List prerequisites by key.
        Give 2-4 short verbatim examples from the material for each skill.
        """
        let out = try await llm.call(ExtractedSkills.self, system: Prompts.system(profile),
                                     input: [material, .text(prompt)], schema: Schemas.skills, effort: .high)
        return out.skills.map {
            Skill(key: $0.key, subject: subject, title: $0.title, summary: $0.summary,
                  prerequisites: $0.prerequisites, examples: $0.examples)
        }
    }

    // MARK: Plan

    struct PlanOut: Decodable {
        var summary: String; var strategy: String
        var units: [PlanUnit]
    }

    public func makePlan(goal: Goal, state: TutorState, now: Date = .now, progressNote: String? = nil) async throws -> LearningPlan {
        let profile = state.profile
        let dropped = Set(goal.droppedSkillKeys)
        let skills = state.skills(for: goal.subject).filter { !dropped.contains($0.key) }.map { s in
            let st = state.state(s.key)
            return "- \(s.key) | \(s.title) | prereqs: \(s.prerequisites.joined(separator: ",")) | mastery: \(Int(st.pKnown * 100))%"
        }.joined(separator: "\n")
        let prompt = """
        Goal: \(goal.statement)
        Subject: \(subjectLine(goal.subject, profile))
        Today: \(DayFormat.string(now)). Target date: \(DayFormat.string(goal.targetDate)).
        Time available: \(profile.dailyMinutes[goal.subject] ?? 20) minutes a day.

        Skills (key | title | prerequisites | current mastery):
        \(skills)
        \(progressNote.map { "\nProgress so far and what the learner struggles with:\n\($0)\n" } ?? "")
        Build a plan that reaches the goal by the target date. Group skills into units in dependency
        order, with start and end dates between today and the target date. Leave the last ~10% of the
        time for mixed review. Only use the skill keys listed. Skills already at 95%+ need no unit.
        "strategy" is 2-4 sentences of instructions to the exercise writer: what to emphasise, how to
        mix review, which mistakes to target.
        """
        let out = try await llm.call(PlanOut.self, system: Prompts.system(profile),
                                     input: [.text(prompt)], schema: Schemas.plan, effort: .high)
        let valid = Set(state.skills.keys).subtracting(dropped)
        let units = out.units.map { u in
            var u = u
            u.skillKeys = u.skillKeys.filter(valid.contains)
            return u
        }.filter { !$0.skillKeys.isEmpty }
        let revision = (state.plans[goal.subject]?.revision ?? 0) + 1
        return LearningPlan(subject: goal.subject, summary: out.summary, strategy: out.strategy,
                            units: units, createdAt: now, revision: revision)
    }

    /// Rework the plan from evidence: pacing, mastery, recurring errors.
    public func replan(subject: Subject, state: TutorState, now: Date = .now) async throws -> LearningPlan? {
        guard let goal = state.goals[subject] else { return nil }
        let r = Pacing.report(subject: subject, state: state, now: now)
        let errors = Pacing.topErrors(subject: subject, state: state)
        let note = """
        Status: \(r.status.rawValue). Mastered \(r.mastered) of \(r.total) skills with \(Int(r.timeUsed * 100))% of the time used.
        Projected at target date: \(Int(r.projected)) of \(r.total).
        Accuracy last 7 days: \(r.accuracy7d.map { "\(Int($0 * 100))%" } ?? "n/a").
        Most frequent errors: \(errors.isEmpty ? "none" : errors.joined(separator: ", ")).
        Previous strategy: \(state.plans[subject]?.strategy ?? "none")
        If behind: cut scope to the skills that matter most for the goal, or say plainly in the summary
        that the date is not realistic at this pace. If ahead: pull later units forward.
        """
        return try await makePlan(goal: goal, state: state, now: now, progressNote: note)
    }

    // MARK: Exercises

    struct ExercisesOut: Decodable { var exercises: [ExerciseOut] }
    struct ExerciseOut: Decodable {
        var mode: AnswerMode; var prompt: String; var choices: [String]; var correctChoice: Int
        var referenceAnswer: String; var solutionSteps: [String]; var hint: String
    }

    public func generateExercises(for item: ScheduledSkill, state: TutorState, count: Int = 4) async throws -> [Exercise] {
        guard let skill = state.skills[item.key] else { return [] }
        let profile = state.profile
        let errors = Pacing.topErrors(subject: skill.subject, skillKey: skill.key, state: state)
        let recentPrompts = state.attempts.filter { $0.skillKey == skill.key }.suffix(10).map(\.prompt)
        let prompt = """
        Subject: \(subjectLine(skill.subject, profile))
        Skill: \(skill.title) (\(skill.key))
        What it covers: \(skill.summary)
        Examples from the learner's material:
        \(skill.examples.map { "- \($0)" }.joined(separator: "\n"))

        Why now: \(item.reason.rawValue). Difficulty: \(item.difficulty) on a 1-5 scale.
        Mastery estimate: \(Int(state.state(skill.key).pKnown * 100))%.
        Learner's recurring mistakes on this skill: \(errors.isEmpty ? "none yet" : errors.joined(separator: ", ")).
        Tutor strategy: \(state.plans[skill.subject]?.strategy ?? "none")
        \(recentPrompts.isEmpty ? "" : "Do not repeat these recent prompts:\n" + recentPrompts.map { "- \($0)" }.joined(separator: "\n"))

        Write \(count) exercises. The learner answers on an iPad with Apple Pencil, so prefer
        "handwriting": math shows working, language asks for a written sentence, translation, or
        gap-fill. Use "multipleChoice" for at most one quick check (then give 3-4 choices and the
        0-based correctChoice; otherwise choices is empty and correctChoice is -1).
        If there are recurring mistakes, at least one exercise must target them directly.
        Instructions to the learner go in \(profile.nativeLanguage); language content stays in \(profile.targetLanguage).
        """
        let out = try await llm.call(ExercisesOut.self, system: Prompts.system(profile),
                                     input: [.text(prompt)], schema: Schemas.exercises, effort: .medium)
        return out.exercises.map {
            Exercise(skillKey: skill.key, subject: skill.subject, difficulty: item.difficulty, mode: $0.mode,
                     prompt: $0.prompt, choices: $0.choices,
                     correctChoice: $0.mode == .multipleChoice && $0.choices.indices.contains($0.correctChoice) ? $0.correctChoice : nil,
                     referenceAnswer: $0.referenceAnswer, solutionSteps: $0.solutionSteps, hint: $0.hint)
        }
    }

    // MARK: Grading

    public enum Answer: Sendable {
        case handwriting(png: Data)
        case choice(Int)
    }

    public func grade(_ exercise: Exercise, answer: Answer, profile: Profile) async throws -> Grade {
        switch answer {
        case .choice(let i):
            // Local and instant: no model call for multiple choice.
            let right = i == exercise.correctChoice
            return Grade(score: right ? 1 : 0, verdict: right ? .correct : .incorrect,
                         feedback: right ? "Correct." : "Answer: \(exercise.referenceAnswer)",
                         errorTags: right ? [] : ["wrong-choice"])
        case .handwriting(let png):
            let prompt = """
            Exercise: \(exercise.prompt)
            Reference answer: \(exercise.referenceAnswer)
            Reference steps: \(exercise.solutionSteps.joined(separator: " | "))

            \(exercise.audio != nil ? Self.dictationRule : "")
            \(exercise.sentenceWord.map(Self.sentenceRule) ?? "")
            The image is the learner's handwritten answer. \(Self.expectedContent(exercise.subject))
            \(Handwriting.graderNote(profile))
            They may cross out work or rewrite a line below a mistake instead of erasing: grade their
            latest attempt, and ignore crossed-out work.
            First read what is written (math in plain text or LaTeX) into "lines", one entry per written
            line, top to bottom. If a character could be read two ways (2 or z, 1 or l, 0 or o, 7 or 1),
            put your best reading in "text" and the whole line as the other reading in "alternatives";
            otherwise leave "alternatives" empty. Give each line a short margin "note" ("First slip.",
            "Follows from line 2.") or leave it empty; a note never gives the fix. Set "slip" on the first
            line with a mistake only.
            Then grade your best reading, checking each line of working, not only the final answer. Accept any correct method or wording, not just
            the reference. Partial credit for right method with a slip. In feedback, point at the first
            wrong step and say what is wrong, but do not give the fix: put the fix in that step's "fix"
            field, which the learner sees only if they ask for help.
            If the writing is unreadable, say so in feedback and score 0 with errorTags ["illegible"].
            errorTags are short kebab-case labels reused across exercises (e.g. "sign-error",
            "verb-tense", "article-missing"). Feedback: 1-3 sentences in \(profile.nativeLanguage), warm and direct.
            """
            return try await llm.call(Grade.self, system: Prompts.system(profile),
                                      input: [.image(png, mediaType: "image/png"), .text(prompt)],
                                      schema: Schemas.grade, effort: .low)
        }
    }

    /// The learner picked a reading for each unsure line (index -> chosen text).
    /// If every pick matches the grader's reading, the grade stands; otherwise grade again from the
    /// confirmed text, without the image, so the verdict matches what the learner wrote.
    public func confirm(_ grade: Grade, picks: [Int: String], exercise: Exercise, profile: Profile) async throws -> Grade {
        var lines = grade.lines
        var changed = false
        for i in lines.indices where lines[i].isUnsure {
            let pick = picks[i] ?? lines[i].text
            if pick != lines[i].text { changed = true }
            lines[i].text = pick
            lines[i].alternatives = []
        }
        guard changed else {
            var g = grade
            g.lines = lines
            return g
        }
        let prompt = """
        Exercise: \(exercise.prompt)
        Reference answer: \(exercise.referenceAnswer)
        Reference steps: \(exercise.solutionSteps.joined(separator: " | "))

        The learner's handwritten answer, as they confirmed it, line by line:
        \(lines.enumerated().map { "\($0.offset + 1). \($0.element.text)" }.joined(separator: "\n"))

        \(exercise.audio != nil ? Self.dictationRule : "")
        \(exercise.sentenceWord.map(Self.sentenceRule) ?? "")
        Grade this text exactly as given. Return the same lines in "lines" with empty "alternatives",
        a short margin "note" per line (never the fix), and "slip" true on the first line with a mistake only. Check each line of working, not only the
        final answer. Accept any correct method or wording. Partial credit for right method with a slip.
        In feedback, point at the first wrong step without giving the fix; put the fix in that step's
        "fix" field. errorTags are short kebab-case labels. Feedback: 1-3 sentences in \(profile.nativeLanguage), warm and direct.
        """
        var out = try await llm.call(Grade.self, system: Prompts.system(profile),
                                     input: [.text(prompt)], schema: Schemas.grade, effort: .low)
        // The learner's reading is final: keep it even if the model rewrites a line.
        if out.lines.count == lines.count {
            for i in lines.indices { out.lines[i].text = lines[i].text }
        } else {
            out.lines = lines
        }
        for i in out.lines.indices { out.lines[i].alternatives = [] }
        return out
    }

    /// The Delft method's dictation bar: 80% of words right passes.
    static let dictationRule = """
    This is a dictation: the learner heard the reference sentence read aloud and wrote what they heard. \
    Do not accept other wordings: compare word by word with the reference. A word counts as right only if \
    spelled exactly; ignore capitals and punctuation. score = right words / reference words. Verdict: \
    correct when every word is right, partial when at least 80% are, otherwise incorrect. Mark each wrong \
    or missing word as a step issue, with the right spelling in "fix". errorTags name the kind of slip \
    ("spelling", "missed-word", "word-boundary", "verb-ending").
    """

    /// Vocabulary in context: the learner recalls the word and uses it in a sentence of their own.
    static func sentenceRule(_ word: String) -> String {
        """
        The learner was given only the English meaning and had to write their own Dutch sentence using the \
        word "\(word)". The reference is one example; accept any sentence. Correct: the word is there, in any \
        fitting form (conjugated verb, plural, diminutive), with this meaning and the right article, and the \
        sentence is correct Dutch. Partial: the word is right but the sentence has a grammar or spelling slip, \
        or the article is wrong. Incorrect: the word is missing, misspelled beyond one letter, or used with \
        another meaning. A one-word answer is incorrect. errorTags name the slip ("article", "word-order", \
        "verb-ending", "spelling", "wrong-word", "no-sentence").
        """
    }

    /// Telling the reader what kind of writing to expect removes many misreads (2 vs z, 1 vs l, 0 vs o).
    static func expectedContent(_ subject: Subject) -> String {
        switch subject {
        case .math:
            return "Expect mathematical working: digits, variables (usually x, y, n), operators and fractions. Read a lone character as a digit or variable that fits the working, not as an English letter."
        case .language:
            return "Expect ordinary written sentences in the target language. Read characters as letters and punctuation that form real words."
        }
    }

    func subjectLine(_ subject: Subject, _ profile: Profile) -> String {
        subject == .language
            ? "\(profile.targetLanguage) as a foreign language (learner's native language: \(profile.nativeLanguage))"
            : "Mathematics"
    }
}

enum Prompts {
    static func system(_ profile: Profile) -> String {
        """
        You are a patient, exacting personal tutor for one adult learner whose native language is \
        \(profile.nativeLanguage) and who is learning \(profile.targetLanguage) and mathematics. \
        You work only from the learner's own material and progress data. Keep explanations short. \
        Never invent facts about the learner.
        """
    }
}

enum Schemas {
    static let skills = Schema.object([
        "skills": Schema.array(Schema.object([
            "key": Schema.string("kebab-case id, stable across materials"),
            "title": Schema.string(),
            "summary": Schema.string("one or two sentences"),
            "prerequisites": Schema.array(Schema.string()),
            "examples": Schema.array(Schema.string()),
        ])),
    ])

    static let plan = Schema.object([
        "summary": Schema.string("2-3 sentences the learner reads"),
        "strategy": Schema.string("instructions to the exercise writer"),
        "units": Schema.array(Schema.object([
            "title": Schema.string(),
            "skillKeys": Schema.array(Schema.string()),
            "startDate": Schema.date("yyyy-MM-dd"),
            "endDate": Schema.date("yyyy-MM-dd"),
            "focus": Schema.string("one sentence"),
        ])),
    ])

    static let exercises = Schema.object([
        "exercises": Schema.array(Schema.object([
            "mode": Schema.enumeration(["handwriting", "multipleChoice"]),
            "prompt": Schema.string(),
            "choices": Schema.array(Schema.string()),
            "correctChoice": Schema.integer("0-based index, -1 when not multiple choice"),
            "referenceAnswer": Schema.string(),
            "solutionSteps": Schema.array(Schema.string()),
            "hint": Schema.string("nudge, not the answer"),
        ])),
    ])

    static let grade = Schema.object([
        "score": Schema.number("0 to 1"),
        "verdict": Schema.enumeration(["correct", "partial", "incorrect"]),
        "lines": Schema.array(Schema.object([
            "text": Schema.string("best reading of one written line"),
            "alternatives": Schema.array(Schema.string("the whole line read another way")),
            "note": Schema.string("short margin note, empty if none"),
            "slip": Schema.boolean("true only on the first line with a mistake"),
        ])),
        "feedback": Schema.string(),
        "stepIssues": Schema.array(Schema.object([
            "location": Schema.string("which line or step"),
            "issue": Schema.string(),
            "fix": Schema.string(),
        ])),
        "errorTags": Schema.array(Schema.string()),
        "misconception": Schema.string("empty if none"),
    ])
}
