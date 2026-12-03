import Foundation

public enum Subject: String, Codable, CodingKeyRepresentable, Sendable, CaseIterable, Identifiable {
    case language, math
    public var id: String { rawValue }
    public var title: String { self == .language ? "Language" : "Math" }
}

public struct Profile: Codable, Sendable, Equatable {
    /// Language feedback and explanations are written in.
    public var nativeLanguage: String
    /// Language being learned.
    public var targetLanguage: String
    public var dailyMinutes: [Subject: Int]
    /// Days a week the learner can skip without breaking their run.
    public var restDaysPerWeek: Int
    public var writingStyle: WritingStyle
    /// How the learner writes characters that are easy to confuse. Sent to the grader.
    public var lookAlikes: LookAlikeForms

    public init(nativeLanguage: String = Profile.deviceLanguage, targetLanguage: String = "English",
                dailyMinutes: [Subject: Int] = [.language: 20, .math: 20], restDaysPerWeek: Int = 2,
                writingStyle: WritingStyle = .keepMyOwn, lookAlikes: LookAlikeForms = .plain) {
        self.nativeLanguage = nativeLanguage
        self.targetLanguage = targetLanguage
        self.dailyMinutes = dailyMinutes
        self.restDaysPerWeek = restDaysPerWeek
        self.writingStyle = writingStyle
        self.lookAlikes = lookAlikes
    }

    enum CodingKeys: String, CodingKey { case nativeLanguage, targetLanguage, dailyMinutes, restDaysPerWeek, writingStyle, lookAlikes }

    /// Fields added later fall back to their defaults, so older saved state still loads.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile()
        nativeLanguage = try c.decodeIfPresent(String.self, forKey: .nativeLanguage) ?? d.nativeLanguage
        targetLanguage = try c.decodeIfPresent(String.self, forKey: .targetLanguage) ?? d.targetLanguage
        dailyMinutes = try c.decodeIfPresent([Subject: Int].self, forKey: .dailyMinutes) ?? d.dailyMinutes
        restDaysPerWeek = try c.decodeIfPresent(Int.self, forKey: .restDaysPerWeek) ?? d.restDaysPerWeek
        writingStyle = try c.decodeIfPresent(WritingStyle.self, forKey: .writingStyle) ?? d.writingStyle
        lookAlikes = try c.decodeIfPresent(LookAlikeForms.self, forKey: .lookAlikes) ?? d.lookAlikes
    }

    public static var deviceLanguage: String {
        let code = Locale.current.language.languageCode?.identifier ?? "en"
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
    }
}

public enum MaterialKind: String, Codable, Sendable { case pdf, image, text }

public struct Material: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var subject: Subject
    public var title: String
    public var kind: MaterialKind
    /// File name inside the app's materials folder.
    public var fileName: String
    public var addedAt: Date
    public var skillKeys: [String]

    public init(id: UUID = UUID(), subject: Subject, title: String, kind: MaterialKind,
                fileName: String, addedAt: Date = .now, skillKeys: [String] = []) {
        self.id = id; self.subject = subject; self.title = title; self.kind = kind
        self.fileName = fileName; self.addedAt = addedAt; self.skillKeys = skillKeys
    }
}

/// One teachable unit extracted from material, e.g. "past simple, irregular verbs"
/// or "solve linear equations with fractions".
public struct Skill: Codable, Sendable, Identifiable, Equatable {
    public var key: String
    public var subject: Subject
    public var title: String
    public var summary: String
    public var prerequisites: [String]
    /// Short excerpts from the source, used to keep generated exercises on-material.
    public var examples: [String]
    /// Preloaded skills carry a lesson; skills read from the learner's own material do not yet.
    public var lesson: Lesson?
    public var id: String { key }

    public init(key: String, subject: Subject, title: String, summary: String,
                prerequisites: [String] = [], examples: [String] = [], lesson: Lesson? = nil) {
        self.key = key; self.subject = subject; self.title = title; self.summary = summary
        self.prerequisites = prerequisites; self.examples = examples; self.lesson = lesson
    }
}

public struct Goal: Codable, Sendable, Equatable {
    public var subject: Subject
    public var statement: String
    public var targetDate: Date
    public var startDate: Date
    /// Skills the learner chose to leave out to make the date. Plans skip them.
    public var droppedSkillKeys: [String]

    public init(subject: Subject, statement: String, targetDate: Date, startDate: Date = .now,
                droppedSkillKeys: [String] = []) {
        self.subject = subject; self.statement = statement
        self.targetDate = targetDate; self.startDate = startDate
        self.droppedSkillKeys = droppedSkillKeys
    }

    enum CodingKeys: String, CodingKey { case subject, statement, targetDate, startDate, droppedSkillKeys }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subject = try c.decode(Subject.self, forKey: .subject)
        statement = try c.decode(String.self, forKey: .statement)
        targetDate = try c.decode(Date.self, forKey: .targetDate)
        startDate = try c.decode(Date.self, forKey: .startDate)
        droppedSkillKeys = try c.decodeIfPresent([String].self, forKey: .droppedSkillKeys) ?? []
    }
}

public struct PlanUnit: Codable, Sendable, Equatable, Identifiable {
    public var title: String
    public var skillKeys: [String]
    public var startDate: Date
    public var endDate: Date
    public var focus: String
    /// A short intuition video shown once, before the unit's first lesson.
    public var intuition: VideoClip?
    public var id: String { title + startDate.description }

    public init(title: String, skillKeys: [String], startDate: Date, endDate: Date, focus: String, intuition: VideoClip? = nil) {
        self.title = title; self.skillKeys = skillKeys; self.startDate = startDate; self.endDate = endDate; self.focus = focus
        self.intuition = intuition
    }
}

public struct LearningPlan: Codable, Sendable, Equatable {
    public var subject: Subject
    public var summary: String
    /// Tutor's current strategy; fed into every exercise generation call.
    public var strategy: String
    public var units: [PlanUnit]
    public var createdAt: Date
    public var revision: Int

    public init(subject: Subject, summary: String, strategy: String, units: [PlanUnit], createdAt: Date, revision: Int) {
        self.subject = subject; self.summary = summary; self.strategy = strategy
        self.units = units; self.createdAt = createdAt; self.revision = revision
    }

    public var orderedSkillKeys: [String] {
        var seen = Set<String>()
        return units.flatMap(\.skillKeys).filter { seen.insert($0).inserted }
    }
}

public enum AnswerMode: String, Codable, Sendable { case handwriting, multipleChoice }

public struct Exercise: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var skillKey: String
    public var subject: Subject
    public var difficulty: Int
    public var mode: AnswerMode
    public var prompt: String
    public var choices: [String]
    public var correctChoice: Int?
    public var referenceAnswer: String
    public var solutionSteps: [String]
    public var hint: String
    /// Dictation: the learner hears this clip and writes what they heard (`referenceAnswer`).
    public var audio: AudioClip?
    /// A word to use in the learner's own sentence: any correct sentence that uses it passes.
    public var sentenceWord: String?
    /// Prepared options for answering by picking (no-AI mode). See `choiceVersion`.
    public var choiceOptions: ChoiceOptions?
    /// True on the picking version of a written exercise.
    public var isChoiceVersion: Bool?
    /// True when it comes from a fallback source (OpenStax); the skill's other exercises go first.
    public var isFallback: Bool?
    public var createdAt: Date

    public init(id: UUID = UUID(), skillKey: String, subject: Subject, difficulty: Int, mode: AnswerMode,
                prompt: String, choices: [String] = [], correctChoice: Int? = nil, referenceAnswer: String,
                solutionSteps: [String] = [], hint: String = "", audio: AudioClip? = nil, sentenceWord: String? = nil,
                isFallback: Bool? = nil, createdAt: Date = .now) {
        self.id = id; self.skillKey = skillKey; self.subject = subject; self.difficulty = difficulty
        self.mode = mode; self.prompt = prompt; self.choices = choices; self.correctChoice = correctChoice
        self.referenceAnswer = referenceAnswer; self.solutionSteps = solutionSteps; self.hint = hint
        self.audio = audio; self.sentenceWord = sentenceWord; self.isFallback = isFallback; self.createdAt = createdAt
    }
}

/// A written exercise's multiple-choice form: options with the right one first, and a prompt when
/// the written one cannot be answered by picking ("Write your own sentence..." becomes "Which sentence...").
public struct ChoiceOptions: Codable, Sendable, Equatable {
    public var prompt: String?
    public var options: [String]
    public init(prompt: String? = nil, options: [String]) { self.prompt = prompt; self.options = options }
}

public enum Verdict: String, Codable, Sendable { case correct, partial, incorrect }

public struct StepIssue: Codable, Sendable, Equatable {
    public var location: String
    public var issue: String
    public var fix: String
}

/// One line of handwriting as the grader read it.
public struct LineReading: Codable, Sendable, Equatable {
    /// The grader's best reading.
    public var text: String
    /// Other plausible readings when a character is unclear (e.g. "x = z" for "x = 2"). Empty when sure.
    public var alternatives: [String]
    /// Margin note: points at a slip or says the line follows. Never the fix. Empty if none.
    public var note: String
    /// The first line with a mistake. Gets the orange marker.
    public var slip: Bool

    public init(text: String, alternatives: [String] = [], note: String = "", slip: Bool = false) {
        self.text = text; self.alternatives = alternatives; self.note = note; self.slip = slip
    }

    enum CodingKeys: String, CodingKey { case text, alternatives, note, slip }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        text = try c.decode(String.self, forKey: .text)
        alternatives = try c.decodeIfPresent([String].self, forKey: .alternatives) ?? []
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        slip = try c.decodeIfPresent(Bool.self, forKey: .slip) ?? false
    }

    public var isUnsure: Bool { !alternatives.isEmpty }
}

public struct Grade: Codable, Sendable, Equatable {
    /// 0...1 partial credit.
    public var score: Double
    public var verdict: Verdict
    /// What the grader read, line by line, so the learner can spot misreads before the verdict.
    public var lines: [LineReading]
    public var feedback: String
    public var stepIssues: [StepIssue]
    /// Short reusable labels such as "sign-error" or "article-missing".
    public var errorTags: [String]
    public var misconception: String

    public init(score: Double, verdict: Verdict, lines: [LineReading] = [], feedback: String,
                stepIssues: [StepIssue] = [], errorTags: [String] = [], misconception: String = "") {
        self.score = score; self.verdict = verdict; self.lines = lines
        self.feedback = feedback; self.stepIssues = stepIssues; self.errorTags = errorTags
        self.misconception = misconception
    }

    public var transcription: String { lines.map(\.text).joined(separator: "\n") }

    /// Some reading is unclear. Hide the verdict and ask the learner to confirm first;
    /// a pending grade must not be recorded.
    public var isPending: Bool { lines.contains(where: \.isUnsure) }
}

public struct Attempt: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var exerciseID: UUID
    public var skillKey: String
    public var subject: Subject
    public var difficulty: Int
    public var prompt: String
    public var grade: Grade
    public var usedHint: Bool
    public var seconds: Double
    public var at: Date

    public init(id: UUID = UUID(), exercise: Exercise, grade: Grade, usedHint: Bool, seconds: Double, at: Date = .now) {
        self.id = id; self.exerciseID = exercise.id; self.skillKey = exercise.skillKey
        self.subject = exercise.subject; self.difficulty = exercise.difficulty; self.prompt = exercise.prompt
        self.grade = grade
        self.usedHint = usedHint; self.seconds = seconds; self.at = at
    }
}

/// Everything the app persists. One learner, one file.
public struct TutorState: Codable, Sendable, Equatable {
    public var profile = Profile()
    public var materials: [Material] = []
    public var skills: [String: Skill] = [:]
    public var skillStates: [String: SkillState] = [:]
    public var goals: [Subject: Goal] = [:]
    public var plans: [Subject: LearningPlan] = [:]
    public var queue: [Exercise] = []
    public var attempts: [Attempt] = []
    public var lastReplan: [Subject: Date] = [:]
    /// Handwriting state per character. Fed by drills and misreads, never by subject grades.
    public var glyphs: [String: GlyphState] = [:]
    /// Skills whose lesson the learner has seen.
    public var seenLessons: Set<String> = []
    /// Intuition videos (by video ID) the learner watched or skipped.
    public var watchedIntuition: Set<String> = []
    /// Exercises from imported courses, with official answers. Practice draws from here before generating.
    public var bank: [Exercise] = []
    /// Imported courses: course id to bundle version.
    public var courses: [String: Int] = [:]
    /// Each imported course's modules, sections and sources, by course id.
    public var outlines: [String: CourseOutline] = [:]
    /// The path the learner picked for each subject (a `LearningPath` id).
    public var selectedPaths: [Subject: String] = [:]
    public var examResults: [ExamResult] = []
    /// Skills passed only by picking answers. They ask to be written out once AI grading is on again.
    public var choiceOnlySkills: Set<String> = []
    /// A one-off session on chosen skills ("Learn This Module"): the scheduler offers only these, in this
    /// order, ignoring plan dates and prerequisites. Not saved; the app clears it when the session ends.
    public var focus: [Subject: [String]] = [:]

    public init() {}

    enum CodingKeys: String, CodingKey {
        case profile, materials, skills, skillStates, goals, plans, queue, attempts, lastReplan, glyphs
        case seenLessons, watchedIntuition, bank, courses, outlines, selectedPaths, examResults, choiceOnlySkills
    }

    /// Every field is optional on load, so state saved by an older build still opens.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        profile = try c.decodeIfPresent(Profile.self, forKey: .profile) ?? Profile()
        materials = try c.decodeIfPresent([Material].self, forKey: .materials) ?? []
        skills = try c.decodeIfPresent([String: Skill].self, forKey: .skills) ?? [:]
        skillStates = try c.decodeIfPresent([String: SkillState].self, forKey: .skillStates) ?? [:]
        goals = try c.decodeIfPresent([Subject: Goal].self, forKey: .goals) ?? [:]
        plans = try c.decodeIfPresent([Subject: LearningPlan].self, forKey: .plans) ?? [:]
        queue = try c.decodeIfPresent([Exercise].self, forKey: .queue) ?? []
        attempts = try c.decodeIfPresent([Attempt].self, forKey: .attempts) ?? []
        lastReplan = try c.decodeIfPresent([Subject: Date].self, forKey: .lastReplan) ?? [:]
        glyphs = try c.decodeIfPresent([String: GlyphState].self, forKey: .glyphs) ?? [:]
        seenLessons = try c.decodeIfPresent(Set<String>.self, forKey: .seenLessons) ?? []
        watchedIntuition = try c.decodeIfPresent(Set<String>.self, forKey: .watchedIntuition) ?? []
        bank = try c.decodeIfPresent([Exercise].self, forKey: .bank) ?? []
        courses = try c.decodeIfPresent([String: Int].self, forKey: .courses) ?? [:]
        outlines = try c.decodeIfPresent([String: CourseOutline].self, forKey: .outlines) ?? [:]
        selectedPaths = try c.decodeIfPresent([Subject: String].self, forKey: .selectedPaths) ?? [:]
        examResults = try c.decodeIfPresent([ExamResult].self, forKey: .examResults) ?? []
        choiceOnlySkills = try c.decodeIfPresent(Set<String>.self, forKey: .choiceOnlySkills) ?? []
    }

    public func skills(for subject: Subject) -> [Skill] {
        skills.values.filter { $0.subject == subject }.sorted { $0.title < $1.title }
    }

    public func state(_ key: String) -> SkillState { skillStates[key] ?? SkillState() }

    public mutating func merge(_ new: [Skill]) {
        for s in new {
            if var existing = skills[s.key] {
                existing.examples = Array((existing.examples + s.examples).prefix(8))
                existing.prerequisites = Array(Set(existing.prerequisites + s.prerequisites))
                existing.lesson = existing.lesson ?? s.lesson
                skills[s.key] = existing
            } else {
                skills[s.key] = s
            }
        }
    }
}
