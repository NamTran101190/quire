import Foundation

/// A prebuilt course (`<id>.quire.json`, made by `scripts/curriculum/build.py`): skills in teaching
/// order with lessons, units, and exercises with official answers.
public struct CourseBundle: Codable, Sendable, Equatable {
    public struct Unit: Codable, Sendable, Equatable {
        public var title: String
        public var focus: String
        public var skills: [String]
        public var intuition: VideoClip?
        /// The book's sections. Missing (Dutch lessons): each skill is its own section.
        public var sections: [UnitSection]?
    }

    public struct UnitSection: Codable, Sendable, Equatable {
        public var title: String
        public var skills: [String]
    }

    public struct BundleSkill: Codable, Sendable, Equatable {
        public var key: String
        public var title: String
        public var summary: String
        public var prerequisites: [String]
        public var examples: [String]
        public var lesson: Lesson?
    }

    public struct BundleExercise: Codable, Sendable, Equatable {
        public var id: UUID
        public var skill: String
        public var difficulty: Int
        public var prompt: String
        public var answer: String
        public var hint: String?
        public var audio: AudioClip?
        /// Multiple choice: the options and the index of the right one. Graded on the device.
        public var choices: [String]?
        public var correct: Int?
        /// Vocabulary: the learner writes their own sentence with this word.
        public var sentence: String?
        /// Options for answering by picking, the right one first.
        public var mc: ChoiceOptions?
        /// From a fallback source (OpenStax): served only after the skill's other exercises.
        public var fallback: Bool?
    }

    public var format: String
    public var version: Int
    public var id: String
    public var title: String
    public var subject: Subject
    public var credit: String
    /// For a language course: the language taught, e.g. "Dutch". Becomes the learner's target language.
    public var language: String?
    public var units: [Unit]
    public var skills: [BundleSkill]
    public var exercises: [BundleExercise]
    /// The books, videos and audio the course was built from, for the Library.
    public var sources: [LibrarySource]?

    public static let formatName = "quire-curriculum"

    public static func decode(_ data: Data) throws -> CourseBundle {
        let b = try JSONDecoder().decode(CourseBundle.self, from: data)
        guard b.format == formatName else { throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "not a Quire course")) }
        return b
    }

    /// Minutes of practice a skill takes on average, used to date the units.
    static let minutesPerSkill = 15

    /// Add the course to the learner's state. Re-importing a newer version updates skills, lessons and
    /// exercises and keeps progress and unit dates. Returns false when this version is already in.
    @discardableResult
    public func apply(to state: inout TutorState, now: Date = .now) -> Bool {
        if let have = state.courses[id], have >= version { return false }
        let skillKeys = Set(skills.map(\.key))
        // Skills a newer version dropped (a part removed from every lesson) leave with their exercises.
        // Attempts stay, as history.
        let gone = Set(state.skills.keys.filter { $0.hasPrefix(id + ".") && !skillKeys.contains($0) })
        for k in gone { state.skills[k] = nil; state.skillStates[k] = nil }
        state.bank.removeAll { gone.contains($0.skillKey) }
        state.queue.removeAll { gone.contains($0.skillKey) }
        let mcByID = Dictionary(exercises.compactMap { e in e.mc.map { (e.id, $0) } }, uniquingKeysWith: { a, _ in a })

        for s in skills {
            var skill = state.skills[s.key] ?? Skill(key: s.key, subject: subject, title: s.title, summary: s.summary)
            skill.title = s.title; skill.summary = s.summary; skill.prerequisites = s.prerequisites
            skill.examples = s.examples; skill.lesson = s.lesson
            state.skills[s.key] = skill
        }

        state.bank.removeAll { skillKeys.contains($0.skillKey) }
        state.bank += exercises.map {
            Exercise(id: $0.id, skillKey: $0.skill, subject: subject, difficulty: $0.difficulty,
                     mode: $0.choices == nil ? .handwriting : .multipleChoice, prompt: $0.prompt,
                     choices: $0.choices ?? [], correctChoice: $0.correct, referenceAnswer: $0.answer,
                     hint: $0.hint ?? "", audio: $0.audio, sentenceWord: $0.sentence,
                     isFallback: $0.fallback == true ? true : nil, createdAt: now)
        }
        for i in state.bank.indices where state.bank[i].choiceOptions == nil {
            if let mc = mcByID[state.bank[i].id] { state.bank[i].choiceOptions = mc }
        }
        state.outlines[id] = outline
        if subject == .language, let language { state.profile.targetLanguage = language }

        // Courses come first, in import order; units from the learner's own material follow them.
        var plan = state.plans[subject] ?? LearningPlan(subject: subject, summary: title, strategy: "", units: [], createdAt: now, revision: 0)
        let mine = plan.units.filter { !Set($0.skillKeys).isDisjoint(with: skillKeys) }
        let oldDates = Dictionary(mine.map { ($0.title, ($0.startDate, $0.endDate)) }, uniquingKeysWith: { a, _ in a })
        let rest = plan.units.filter { Set($0.skillKeys).isDisjoint(with: skillKeys) }
        let otherCourses = Set(state.courses.keys).subtracting([id])
        func fromCourse(_ u: PlanUnit) -> Bool {
            !u.skillKeys.isEmpty && u.skillKeys.allSatisfy { k in otherCourses.contains { k.hasPrefix($0 + ".") } }
        }
        let earlierCourses = rest.filter(fromCourse), material = rest.filter { !fromCourse($0) }
        let minutes = max(5, state.profile.dailyMinutes[subject] ?? 20)
        let day = { (d: Date, n: Int) in Calendar.current.date(byAdding: .day, value: n, to: d) ?? d }
        var start = max(now, earlierCourses.map(\.endDate).max() ?? now)
        var added: [PlanUnit] = []
        for u in units {
            let days = max(2, Int((Double(u.skills.count * Self.minutesPerSkill) / Double(minutes)).rounded(.up)))
            let (s, e) = oldDates[u.title] ?? (start, day(start, days))
            added.append(PlanUnit(title: u.title, skillKeys: u.skills, startDate: s, endDate: e, focus: u.focus, intuition: u.intuition))
            start = e
        }
        // Material units keep their length and move to after the courses.
        let moved = material.map { u in
            defer { start = day(start, max(1, Calendar.current.dateComponents([.day], from: u.startDate, to: u.endDate).day ?? 1)) }
            var u = u
            let len = max(1, Calendar.current.dateComponents([.day], from: u.startDate, to: u.endDate).day ?? 1)
            u.startDate = start; u.endDate = day(start, len)
            return u
        }
        plan.units = earlierCourses + added + moved
        plan.revision += 1
        state.plans[subject] = plan
        if let end = plan.units.last?.endDate {
            if state.goals[subject] == nil {
                state.goals[subject] = Goal(subject: subject, statement: "Finish \(title)", targetDate: end, startDate: now)
            } else if let goal = state.goals[subject], goal.targetDate < now {
                state.goals[subject]?.targetDate = end  // an expired date would show the learner as behind from day one
            }
        }
        state.courses[id] = version
        return true
    }
}

extension CourseBundle {
    /// Modules and sections for the path view. A unit without sections gets one section per skill,
    /// titled with the skill's name (a Dutch lesson's Words, Text, Grammar... parts).
    public var outline: CourseOutline {
        let titles = Dictionary(skills.map { ($0.key, $0.title) }, uniquingKeysWith: { a, _ in a })
        let modules = units.map { u in
            CourseOutline.Module(title: u.title, sections: u.sections.map { $0.map { CourseOutline.Section(title: $0.title, skillKeys: $0.skills) } }
                ?? u.skills.map { CourseOutline.Section(title: titles[$0] ?? $0, skillKeys: [$0]) })
        }
        return CourseOutline(id: id, title: title, subject: subject, modules: modules, sources: sources ?? [])
    }
}

extension Learner {
    /// Move unused bank exercises into the queue for scheduled skills that are short of exercises.
    /// Returns the skills still short, which need generated exercises.
    @discardableResult
    public static func stockFromBank(subject: Subject, state: inout TutorState, now: Date = .now,
                                     minQueued: Int = 2) -> [ScheduledSkill] {
        // Exercises held back for quizzes and exams never go to practice.
        let used = Set(state.attempts.map(\.exerciseID)).union(state.queue.map(\.id)).union(Exams.reserved(state.bank))
        var short: [ScheduledSkill] = []
        for item in needsExercises(subject: subject, state: state, now: now, minQueued: minQueued) {
            let have = state.queue.filter { $0.skillKey == item.key && abs($0.difficulty - item.difficulty) <= 1 }.count
            let picks = state.bank
                .filter { $0.skillKey == item.key && !used.contains($0.id) && abs($0.difficulty - item.difficulty) <= 1 }
                .sorted { a, b in  // primary sources first, then nearest difficulty
                    (a.isFallback == true) != (b.isFallback == true) ? b.isFallback == true
                        : abs(a.difficulty - item.difficulty) < abs(b.difficulty - item.difficulty)
                }
                .prefix(minQueued + 1 - have)
            state.queue += picks
            if have + picks.count < minQueued { short.append(item) }
        }
        return short
    }

}
