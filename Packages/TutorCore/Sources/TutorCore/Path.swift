import Foundation

/// A course's shape as the path shows it: modules (a book chapter, or one Dutch lesson) made of
/// sections (a book section, or one part of a lesson), plus the sources the course was built from.
public struct CourseOutline: Codable, Sendable, Equatable {
    public struct Section: Codable, Sendable, Equatable {
        public var title: String
        public var skillKeys: [String]
        public init(title: String, skillKeys: [String]) { self.title = title; self.skillKeys = skillKeys }
    }

    public struct Module: Codable, Sendable, Equatable {
        public var title: String
        public var sections: [Section]
        public var skillKeys: [String] { sections.flatMap(\.skillKeys) }
        public init(title: String, sections: [Section]) { self.title = title; self.sections = sections }
    }

    public var id: String
    public var title: String
    public var subject: Subject
    public var modules: [Module]
    public var sources: [LibrarySource]

    public init(id: String, title: String, subject: Subject, modules: [Module], sources: [LibrarySource] = []) {
        self.id = id; self.title = title; self.subject = subject; self.modules = modules; self.sources = sources
    }
}

/// A book, video course or audio set a course was built from, shown in the Library.
public struct LibrarySource: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable { case book, videos, audio }
    public struct Video: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var seconds: Int
    }

    public var id: String
    public var kind: Kind
    public var title: String
    public var detail: String
    /// Path inside the course's folder (`Courses/<course id>/`), for a book or audio file.
    public var file: String?
    public var videos: [Video]

    enum CodingKeys: String, CodingKey { case id, kind, title, detail, file, videos }

    public init(id: String, kind: Kind, title: String, detail: String, file: String? = nil, videos: [Video] = []) {
        self.id = id; self.kind = kind; self.title = title; self.detail = detail; self.file = file; self.videos = videos
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(Kind.self, forKey: .kind)
        title = try c.decode(String.self, forKey: .title)
        detail = try c.decodeIfPresent(String.self, forKey: .detail) ?? ""
        file = try c.decodeIfPresent(String.self, forKey: .file)
        videos = try c.decodeIfPresent([Video].self, forKey: .videos) ?? []
    }
}

/// An ordered run of courses for one subject. Each course is a milestone.
public struct LearningPath: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var subject: Subject
    public var courseIDs: [String]

    public static let all: [LearningPath] = [
        LearningPath(id: "math-foundations", title: "Pre-algebra to Differential Equations", subject: .math,
                     courseIDs: ["prealgebra", "algebra", "precalculus", "calculus", "statistics",
                                 "linear-algebra", "ode", "discrete-math"]),
        LearningPath(id: "dutch-delft", title: "Delftse methode, 0 to B1", subject: .language, courseIDs: ["nva", "twr"]),
    ]

    /// Paths for a subject that have at least one imported course.
    public static func available(_ subject: Subject, state: TutorState) -> [LearningPath] {
        all.filter { $0.subject == subject && $0.courseIDs.contains { state.outlines[$0] != nil } }
    }

    /// The learner's chosen path for a subject, else the first available one.
    public static func current(_ subject: Subject, state: TutorState) -> LearningPath? {
        let paths = available(subject, state: state)
        return paths.first { $0.id == state.selectedPaths[subject] } ?? paths.first
    }

    /// The milestones that are imported, in path order.
    public func milestones(_ state: TutorState) -> [CourseOutline] { courseIDs.compactMap { state.outlines[$0] } }
}

// MARK: Exams

/// What a quiz or exam covers: one section (a quiz) or one module (an exam).
public struct ExamScope: Codable, Sendable, Hashable {
    public var course: String
    public var module: Int
    /// Nil for a module exam.
    public var section: Int?

    public init(course: String, module: Int, section: Int? = nil) {
        self.course = course; self.module = module; self.section = section
    }

    public var isModuleExam: Bool { section == nil }
}

/// A quiz or exam ready to sit.
public struct ExamPaper: Sendable, Equatable {
    public var scope: ExamScope
    public var title: String
    public var exercises: [Exercise]
    public var timeLimit: TimeInterval
    /// The share of marks needed to pass.
    public var passMark: Double
}

public struct ExamResult: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var scope: ExamScope
    public var title: String
    /// Marks earned: the sum of each answer's score (partial credit counts).
    public var score: Double
    public var total: Int
    public var passed: Bool
    public var at: Date
    /// Skills whose answers lost marks, most missed first.
    public var weakSkills: [String]

    public var marks: Int { Int(score.rounded(.down)) }
}

public enum Exams {
    public static let passMark = 0.8

    /// Questions, earlier-module questions and time limit for each kind of paper.
    static func size(_ scope: ExamScope, subject: Subject) -> (count: Int, earlier: Int, minutes: Double) {
        switch (subject, scope.isModuleExam) {
        case (.math, false): (8, 0, 16)
        case (.math, true): (20, 4, 40)
        case (.language, false): (5, 0, 5)
        case (.language, true): (15, 2, 20)
        }
    }

    /// The skills a scope covers.
    public static func skills(_ scope: ExamScope, state: TutorState) -> [String] {
        guard let outline = state.outlines[scope.course], outline.modules.indices.contains(scope.module) else { return [] }
        let module = outline.modules[scope.module]
        if let s = scope.section { return module.sections.indices.contains(s) ? module.sections[s].skillKeys : [] }
        return module.skillKeys
    }

    public static func title(_ scope: ExamScope, state: TutorState) -> String {
        guard let module = state.outlines[scope.course]?.modules[safe: scope.module] else { return "Exam" }
        if let s = scope.section, let section = module.sections[safe: s] { return "Quiz: \(section.title)" }
        return "Exam: \(module.title)"
    }

    /// Build a paper from the course's own exercises, spread across the scope's skills. Questions met
    /// in practice are never used. Held-back (reserved) questions come first, then ones never seen,
    /// then ones from earlier papers. With `choiceOnly`, only exercises that can be answered by picking
    /// are used. Returns nil when the scope has no usable exercises.
    public static func make(_ scope: ExamScope, state: TutorState, choiceOnly: Bool = false) -> ExamPaper? {
        guard let outline = state.outlines[scope.course] else { return nil }
        let size = size(scope, subject: outline.subject)
        let practised = practised(state)
        let sat = Set(state.attempts.map(\.exerciseID)).subtracting(practised)
        let reserve = reserved(state.bank)
        func pool(_ keys: [String]) -> [String: [Exercise]] {
            let wanted = Set(keys)
            var byKey: [String: [Exercise]] = [:]
            for e in state.bank where wanted.contains(e.skillKey) && !practised.contains(e.id) {
                if choiceOnly, e.choiceVersion == nil { continue }
                byKey[e.skillKey, default: []].append(e)
            }
            // Held back first, then unseen, then sat before; primary sources before fallback ones; middle difficulty first.
            func rank(_ e: Exercise) -> Int { sat.contains(e.id) ? 2 : reserve.contains(e.id) ? 0 : 1 }
            for k in byKey.keys {
                byKey[k]?.sort { a, b in
                    let ra = rank(a), rb = rank(b)
                    let fa = a.isFallback == true, fb = b.isFallback == true
                    return ra != rb ? ra < rb : fa != fb ? fb : abs(a.difficulty - 3) < abs(b.difficulty - 3)
                }
            }
            return byKey
        }
        func spread(_ keys: [String], _ n: Int) -> [Exercise] {
            var byKey = pool(keys)
            let order = keys.filter { byKey[$0] != nil }
            var out: [Exercise] = []
            while out.count < n, !order.isEmpty {
                var took = false
                for k in order where out.count < n {
                    if let e = byKey[k]?.first { out.append(e); byKey[k]?.removeFirst(); took = true }
                }
                if !took { break }
            }
            return out
        }
        var exercises = spread(skills(scope, state: state), size.count)
        if size.earlier > 0, scope.module > 0 {
            let earlier = outline.modules[..<scope.module].flatMap(\.skillKeys)
            exercises += spread(Array(earlier.shuffled().prefix(size.earlier * 3)), size.earlier)
        }
        // A few course exercises share an id; a paper is keyed by id, so keep the first of each.
        var seen = Set<UUID>()
        exercises = exercises.filter { seen.insert($0.id).inserted }
        guard !exercises.isEmpty else { return nil }
        if choiceOnly { exercises = exercises.compactMap(\.choiceVersion) }
        return ExamPaper(scope: scope, title: title(scope, state: state), exercises: exercises,
                         timeLimit: size.minutes * 60, passMark: passMark)
    }

    /// Record a handed-in paper. Each graded answer is a first try and counts toward mastery;
    /// unanswered questions score 0. Passing marks every skill in scope ready, as a quick check would.
    @discardableResult
    public static func finish(_ paper: ExamPaper, grades: [UUID: Grade], seconds: Double,
                              into state: inout TutorState, now: Date = .now) -> ExamResult {
        var lost: [String: Double] = [:]
        var score = 0.0
        let each = seconds / Double(max(1, paper.exercises.count))
        for e in paper.exercises {
            guard let g = grades[e.id], !g.isPending else { lost[e.skillKey, default: 0] += 1; continue }
            score += g.score
            if g.score < 1 { lost[e.skillKey, default: 0] += 1 - g.score }
            try? Learner.record(e, grade: g, usedHint: false, seconds: each, into: &state, now: now)
        }
        let passed = score >= paper.passMark * Double(paper.exercises.count) - 1e-9
        if passed {
            for k in skills(paper.scope, state: state) {
                var s = state.state(k)
                s.pKnown = max(s.pKnown, Mastery.readyAt)
                state.skillStates[k] = s
            }
        }
        let result = ExamResult(id: UUID(), scope: paper.scope, title: paper.title, score: score,
                                total: paper.exercises.count, passed: passed, at: now,
                                weakSkills: lost.sorted { $0.value > $1.value }.map(\.key))
        state.examResults.append(result)
        return result
    }

    /// The best result for a scope, passed or not.
    public static func best(_ scope: ExamScope, state: TutorState) -> ExamResult? {
        state.examResults.filter { $0.scope == scope }.max { a, b in
            a.passed != b.passed ? !a.passed : a.score / Double(max(1, a.total)) < b.score / Double(max(1, b.total))
        }
    }

    public static func passed(_ scope: ExamScope, state: TutorState) -> Bool {
        state.examResults.contains { $0.scope == scope && $0.passed }
    }

    /// A failed exam reopens the next calendar day.
    public static func retakeDate(_ scope: ExamScope, state: TutorState) -> Date? {
        guard !passed(scope, state: state),
              let last = state.examResults.filter({ $0.scope == scope }).map(\.at).max() else { return nil }
        let next = Calendar.current.startOfDay(for: last).addingTimeInterval(86_400)
        return next > .now ? next : nil
    }

    /// The first module in path order whose exam is not passed: where Today's practice points.
    public static func recommended(_ path: LearningPath, state: TutorState) -> ExamScope? {
        for outline in path.milestones(state) {
            for m in outline.modules.indices where !passed(ExamScope(course: outline.id, module: m), state: state) {
                return ExamScope(course: outline.id, module: m)
            }
        }
        return nil
    }
}

extension Exercise {
    /// The exercise as a multiple-choice question, for the no-AI mode: itself when it already is one,
    /// else built from the course's prepared options. Nil when it has none.
    public var choiceVersion: Exercise? {
        if mode == .multipleChoice { return self }
        guard let mc = choiceOptions, mc.options.count >= 2 else { return nil }
        // A stable shuffle, so the same exercise always shows its options in the same order.
        var seed = id.uuid.0 ^ id.uuid.5 ^ id.uuid.10 ^ id.uuid.15
        var order = Array(mc.options.indices)
        for i in stride(from: order.count - 1, to: 0, by: -1) {
            seed = seed &* 37 &+ 11
            order.swapAt(i, Int(seed) % (i + 1))
        }
        var e = self
        e.mode = .multipleChoice
        e.prompt = mc.prompt ?? prompt
        e.choices = order.map { mc.options[$0] }
        e.correctChoice = order.firstIndex(of: 0)
        e.sentenceWord = nil
        e.isChoiceVersion = true
        return e
    }
}

extension Array {
    public subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
