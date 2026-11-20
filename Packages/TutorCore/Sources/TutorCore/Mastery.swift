import Foundation

/// Per-skill learner model: Bayesian Knowledge Tracing for "do they know it",
/// a review interval for "when to check again", and a target difficulty.
public struct SkillState: Codable, Sendable, Equatable {
    /// Probability the skill is known (BKT).
    public var pKnown: Double = Mastery.params.pInit
    public var attempts: Int = 0
    /// Last few scores, newest last. Drives difficulty.
    public var recentScores: [Double] = []
    public var difficulty: Int = 2
    public var intervalDays: Double = 0
    public var lastPracticed: Date?
    public var nextReview: Date?
    /// First time the skill reached mastery. Never cleared, so the learned count only grows.
    public var learnedAt: Date?
    /// First passed check at least `Mastery.retainAfterDays` after `learnedAt`. Never cleared.
    public var retainedAt: Date?
    /// Set when a learned skill fails a check; cleared once it is mastered again.
    public var needsReview = false

    public init() {}

    enum CodingKeys: String, CodingKey {
        case pKnown, attempts, recentScores, difficulty, intervalDays, lastPracticed, nextReview, learnedAt, retainedAt, needsReview
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pKnown = try c.decodeIfPresent(Double.self, forKey: .pKnown) ?? Mastery.params.pInit
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        recentScores = try c.decodeIfPresent([Double].self, forKey: .recentScores) ?? []
        difficulty = try c.decodeIfPresent(Int.self, forKey: .difficulty) ?? 2
        intervalDays = try c.decodeIfPresent(Double.self, forKey: .intervalDays) ?? 0
        lastPracticed = try c.decodeIfPresent(Date.self, forKey: .lastPracticed)
        nextReview = try c.decodeIfPresent(Date.self, forKey: .nextReview)
        learnedAt = try c.decodeIfPresent(Date.self, forKey: .learnedAt)
        retainedAt = try c.decodeIfPresent(Date.self, forKey: .retainedAt)
        needsReview = try c.decodeIfPresent(Bool.self, forKey: .needsReview) ?? false
    }

    public var isMastered: Bool { pKnown >= Mastery.masteredAt }
    public var isReady: Bool { pKnown >= Mastery.readyAt }

    public enum Status: String, Sendable, CaseIterable { case notStarted, learning, learned, retained, needsReview }

    /// What the learner sees. Never a falling score: a failed check shows as Needs Review.
    public var status: Status {
        if needsReview { return .needsReview }
        if retainedAt != nil { return .retained }
        if learnedAt != nil { return .learned }
        return attempts == 0 ? .notStarted : .learning
    }
}

public enum Mastery {
    public struct Params: Sendable {
        public var pInit = 0.15
        public var pTransit = 0.12
        public var pSlip = 0.10
        /// Low: free-response handwriting is hard to guess.
        public var pGuessHandwriting = 0.05
        public var pGuessChoice = 0.25
    }
    public static let params = Params()
    public static let masteredAt = 0.95
    /// A skill this sure counts as a met prerequisite.
    public static let readyAt = 0.80
    public static let difficultyRange = 1...5
    /// A pass this long after learning shows the skill was kept, not just crammed.
    public static let retainAfterDays = 7.0

    /// Fold one graded attempt into the skill state.
    public static func update(_ s: SkillState, score rawScore: Double, mode: AnswerMode,
                              difficulty: Int, usedHint: Bool, at now: Date) -> SkillState {
        var s = s
        let p = params
        // A hint means the learner had help: count the attempt as weaker evidence.
        let score = min(1, max(0, rawScore)) * (usedHint ? 0.6 : 1)
        let guess = mode == .multipleChoice ? p.pGuessChoice : p.pGuessHandwriting
        // Harder items are better evidence of knowing; easy ones of not knowing.
        let slip = p.pSlip * (difficulty >= 4 ? 1.3 : 1)

        let k = s.pKnown
        let postCorrect = k * (1 - slip) / (k * (1 - slip) + (1 - k) * guess)
        let postWrong = k * slip / (k * slip + (1 - k) * (1 - guess))
        // Partial credit: blend the two posteriors.
        let posterior = score * postCorrect + (1 - score) * postWrong
        s.pKnown = posterior + (1 - posterior) * p.pTransit

        s.attempts += 1
        s.recentScores = Array((s.recentScores + [score]).suffix(5))
        let newDifficulty = nextDifficulty(current: s.difficulty, recent: s.recentScores)
        if newDifficulty != s.difficulty {
            // Judge the new level on fresh answers only.
            s.difficulty = newDifficulty
            s.recentScores = []
        }
        s.lastPracticed = now

        if let learned = s.learnedAt {
            if score < 0.5 {
                s.needsReview = true
            } else if score >= 0.8 {
                if s.isMastered { s.needsReview = false }
                if s.retainedAt == nil, !s.needsReview, now.timeIntervalSince(learned) >= retainAfterDays * 86_400 {
                    s.retainedAt = now
                }
            }
        } else if s.isMastered {
            s.learnedAt = now
        }

        // Spacing: grow the interval on success, reset on failure.
        if score >= 0.8 {
            s.intervalDays = s.intervalDays == 0 ? 1 : min(60, s.intervalDays * (s.isMastered ? 2.5 : 1.6))
        } else if score < 0.5 {
            s.intervalDays = 0
        }
        s.nextReview = s.intervalDays == 0 ? now : now.addingTimeInterval(s.intervalDays * 86_400)
        return s
    }

    /// Aim for roughly 70 to 85% success: hard enough to learn, easy enough to keep going.
    static func nextDifficulty(current: Int, recent: [Double]) -> Int {
        guard recent.count >= 3 else { return current }
        let window = recent.suffix(3)
        let avg = window.reduce(0, +) / Double(window.count)
        var d = current
        if avg >= 0.85 { d += 1 } else if avg < 0.5 { d -= 1 }
        return min(difficultyRange.upperBound, max(difficultyRange.lowerBound, d))
    }
}
