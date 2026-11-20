import Foundation

/// Handwriting training for legibility, not calligraphy. Rules follow
/// docs/research/handwriting-training.md. Nothing here touches `SkillState`.

public enum WritingStyle: String, Codable, Sendable, CaseIterable {
    case keepMyOwn, print, italic, joined

    public var title: String {
        switch self {
        case .keepMyOwn: "Keep My Own"
        case .print: "Print"
        case .italic: "Italic"
        case .joined: "Joined"
        }
    }
}

/// The learner's forms for characters that are easy to confuse.
public struct LookAlikeForms: Codable, Sendable, Equatable {
    /// 7 with a short crossbar.
    public var crossedSeven: Bool
    /// z and Z with a bar through the middle.
    public var crossedZ: Bool
    /// 1 with a small flag at the top.
    public var flaggedOne: Bool
    /// 4 open at the top.
    public var openFour: Bool
    /// Variable x as two back-to-back arcs, so it differs from the times sign.
    public var curvedX: Bool
    /// 0 with a slash. Off by default: it clashes with the empty-set sign.
    public var slashedZero: Bool

    public init(crossedSeven: Bool, crossedZ: Bool, flaggedOne: Bool, openFour: Bool, curvedX: Bool, slashedZero: Bool) {
        self.crossedSeven = crossedSeven; self.crossedZ = crossedZ; self.flaggedOne = flaggedOne
        self.openFour = openFour; self.curvedX = curvedX; self.slashedZero = slashedZero
    }

    /// The most distinctive form of each pair, suggested at the baseline.
    public static let suggested = LookAlikeForms(crossedSeven: true, crossedZ: true, flaggedOne: true,
                                                 openFour: true, curvedX: true, slashedZero: false)
    /// Nothing special: plain forms throughout. The default until the learner says otherwise,
    /// so the grader is never told about forms the learner does not use.
    public static let plain = LookAlikeForms(crossedSeven: false, crossedZ: false, flaggedOne: false,
                                             openFour: false, curvedX: false, slashedZero: false)
}

/// One character as a recogniser read it.
public struct GlyphReading: Sendable, Equatable {
    public var expected: String
    public var read: String
    /// 0...1. Apple Vision's values are coarse; treat them as such.
    public var confidence: Double
    public var runnerUp: String?
    public var runnerUpConfidence: Double?

    public init(expected: String, read: String, confidence: Double, runnerUp: String? = nil, runnerUpConfidence: Double? = nil) {
        self.expected = expected; self.read = read; self.confidence = confidence
        self.runnerUp = runnerUp; self.runnerUpConfidence = runnerUpConfidence
    }
}

public enum DrillKind: String, Codable, Sendable {
    case trace, copy, memory, dictation, pair, timed, inContext
    /// Drills that test recall, as opposed to writing over or beside a model.
    var isRecall: Bool { self == .memory || self == .dictation || self == .pair }
}

public struct GlyphState: Codable, Sendable, Equatable {
    public enum Stage: String, Codable, Sendable, CaseIterable { case new, practising, steady, fluent }

    public var stage: Stage = .new
    /// Slipped back after misreads. Shown as a badge; the glyph keeps its place in the counts.
    public var needsPractice = false
    /// Correct traces and copies, for New to Practising.
    public var modelledCorrect = 0
    /// Scores of recall drills (memory, dictation, pair), newest last.
    public var recall: [Double] = []
    public var timed: [Double] = []
    /// Scores from real answers. A learner misread flag adds two zeros.
    public var real: [Double] = []
    /// Days on which recall held at L >= 0.9 in a mixed set.
    public var goodDays: [Date] = []
    public var steadySince: Date?
    /// First time the glyph became Steady. Never cleared, so the Steady count only grows.
    public var everSteady: Date?
    public var misreads: [Date] = []
    public var intervalDays: Double = 0
    public var nextReview: Date?
    /// How often the glyph shows up in real answers. Feeds priority.
    public var usage = 0

    public init() {}

    /// Legibility 0...1: the lower of drill and real-answer scores.
    public var legibility: Double {
        let drill = Handwriting.weighted(recall + timed)
        guard !real.isEmpty else { return drill }
        return recall.isEmpty && timed.isEmpty ? Handwriting.weighted(real) : min(drill, Handwriting.weighted(real))
    }
}

public enum Handwriting {
    public static let steadyAt = 0.9
    public static let reviewSteps: [Double] = [1, 2, 4, 7, 14, 30]

    // MARK: Look-alikes

    /// Groups the recogniser confuses (research, Level 6).
    static let confusable: [[String]] = [
        ["2", "z", "Z"], ["1", "7"], ["1", "l", "I", "|"], ["4", "9", "y"], ["5", "s", "S"], ["0", "o", "O"],
        ["6", "b"], ["9", "g", "q"], ["u", "v"], ["a", "d", "u", "o"], ["n", "h", "r"], ["c", "e"],
        ["x", "×"], ["t", "+"], ["−", "-"],
    ]
    /// Letters that look the same in both cases apart from size.
    static let caseLookAlikes = Set("cijklmopsuvwxyz".map(String.init))

    public static func partners(of glyph: String) -> Set<String> {
        var out = Set(confusable.filter { $0.contains(glyph) }.flatMap { $0 })
        let lower = glyph.lowercased()
        if caseLookAlikes.contains(lower) { out.formUnion([lower, lower.uppercased()]) }
        out.remove(glyph)
        return out
    }

    /// The pair to drill together: the partner with the most trouble.
    public static func worstPartner(of glyph: String, in glyphs: [String: GlyphState], now: Date = .now) -> String? {
        partners(of: glyph).max { priority($0, glyphs[$0] ?? GlyphState(), now: now) < priority($1, glyphs[$1] ?? GlyphState(), now: now) }
    }

    // MARK: Scoring

    /// 1 read right and clearly; 0.5 read right but unsure, or close to a look-alike; 0 misread.
    public static func score(_ r: GlyphReading) -> Double {
        guard r.read == r.expected else { return 0 }
        if r.confidence < 0.75 { return 0.5 }
        if let runner = r.runnerUp, partners(of: r.expected).contains(runner),
           r.confidence - (r.runnerUpConfidence ?? 0) < 0.2 { return 0.5 }
        return 1
    }

    /// Weighted average of the last 20 scores, newer ones counting more.
    static func weighted(_ scores: [Double]) -> Double {
        let recent = scores.suffix(20)
        guard !recent.isEmpty else { return 0 }
        var total = 0.0, weights = 0.0
        for (i, s) in recent.enumerated() {
            let w = pow(0.9, Double(recent.count - 1 - i))
            total += w * s; weights += w
        }
        return total / weights
    }

    // MARK: Recording

    /// One drill attempt. `mixed` means the set interleaved several glyphs.
    public static func record(_ reading: GlyphReading, drill: DrillKind, mixed: Bool,
                              into glyphs: inout [String: GlyphState], now: Date = .now, calendar: Calendar = .current) {
        var g = glyphs[reading.expected] ?? GlyphState()
        let s = score(reading)
        switch drill {
        case .trace, .copy:
            if s == 1 { g.modelledCorrect += 1 }
            if g.stage == .new && g.modelledCorrect >= 3 { g.stage = .practising }
        case .timed:
            g.timed = Array((g.timed + [s]).suffix(20))
        case .inContext:
            g.real = Array((g.real + [s]).suffix(20))
        case .memory, .dictation, .pair:
            g.recall = Array((g.recall + [s]).suffix(20))
            if g.stage == .new { g.stage = .practising }
            if g.stage == .practising, mixed, g.recall.count >= 10, weighted(Array(g.recall.suffix(10))) >= steadyAt {
                let day = calendar.startOfDay(for: now)
                if !g.goodDays.contains(day) { g.goodDays.append(day) }
                if g.goodDays.count >= 2 { becomeSteady(&g, now: now) }
            }
        }
        reviewed(&g, score: s, now: now)
        promoteToFluent(&g, now: now)
        glyphs[reading.expected] = g
    }

    /// A glyph read from a real answer, with the recogniser's view of it.
    public static func recordReal(_ reading: GlyphReading, into glyphs: inout [String: GlyphState], now: Date = .now) {
        var g = glyphs[reading.expected] ?? GlyphState()
        g.real = Array((g.real + [score(reading)]).suffix(20))
        g.usage += 1
        promoteToFluent(&g, now: now)
        glyphs[reading.expected] = g
    }

    /// The learner said a real answer was misread: they wrote `intended`, the grader read `readAs`.
    /// Two misreads within 7 days send a Steady or Fluent glyph back to Practising, marked "needs practice".
    public static func recordMisread(intended: String, readAs: String, into glyphs: inout [String: GlyphState], now: Date = .now) {
        var g = glyphs[intended] ?? GlyphState()
        g.real = Array((g.real + [0, 0]).suffix(20))
        g.misreads.append(now)
        g.usage += 1
        let recent = g.misreads.filter { now.timeIntervalSince($0) <= 7 * 86_400 }.count
        if recent >= 2, g.stage == .steady || g.stage == .fluent {
            g.stage = .practising
            g.needsPractice = true
            g.goodDays = []
            g.steadySince = nil
        }
        if g.everSteady != nil {
            g.intervalDays = 1
            g.nextReview = now.addingTimeInterval(86_400)
        }
        glyphs[intended] = g
    }

    /// Character pairs that differ between what the grader read and what the learner says they wrote.
    /// "x = 2" against "x = z" gives [("2", "z")]. Empty when the lengths differ in the middle.
    public static func misreadGlyphs(read: String, intended: String) -> [(intended: String, read: String)] {
        let a = Array(read), b = Array(intended)
        guard a.count == b.count else { return [] }
        return zip(b, a).filter { $0 != $1 && !$0.isWhitespace && !$1.isWhitespace }.map { (String($0), String($1)) }
    }

    private static func becomeSteady(_ g: inout GlyphState, now: Date) {
        g.stage = .steady
        g.needsPractice = false
        g.steadySince = now
        if g.everSteady == nil { g.everSteady = now }
        g.intervalDays = reviewSteps[0]
        g.nextReview = now.addingTimeInterval(g.intervalDays * 86_400)
    }

    /// Steady and Fluent glyphs come back on an expanding schedule.
    private static func reviewed(_ g: inout GlyphState, score: Double, now: Date) {
        guard g.stage == .steady || g.stage == .fluent, let due = g.nextReview, due <= now else { return }
        if score >= 1 {
            let next = reviewSteps.first { $0 > g.intervalDays } ?? reviewSteps.last!
            g.intervalDays = next
        } else if score == 0 {
            g.intervalDays = reviewSteps[0]
        }
        g.nextReview = now.addingTimeInterval(g.intervalDays * 86_400)
    }

    /// Steady to Fluent: legible in timed writing and in real answers, with no misread for 14 days.
    private static func promoteToFluent(_ g: inout GlyphState, now: Date) {
        guard g.stage == .steady, let since = g.steadySince,
              g.timed.count >= 5, weighted(g.timed) >= steadyAt,
              g.real.count >= 5, weighted(g.real) >= steadyAt else { return }
        let quietSince = max(since, g.misreads.last ?? since)
        if now.timeIntervalSince(quietSince) >= 14 * 86_400 { g.stage = .fluent }
    }

    /// The baseline check: glyphs already legible start as Steady and only get review.
    public static func applyBaseline(_ readings: [GlyphReading], into glyphs: inout [String: GlyphState], now: Date = .now) {
        let byGlyph = Dictionary(grouping: readings, by: \.expected)
        for (glyph, rs) in byGlyph {
            var g = glyphs[glyph] ?? GlyphState()
            g.recall = Array((g.recall + rs.map(score)).suffix(20))
            if weighted(g.recall) >= steadyAt { becomeSteady(&g, now: now) } else { g.stage = .practising }
            glyphs[glyph] = g
        }
    }

    // MARK: Picking today's targets

    /// Recent misreads (fading over about 14 days), plus low legibility, plus how often the glyph
    /// is used, plus review due.
    public static func priority(_ glyph: String, _ g: GlyphState, now: Date = .now) -> Double {
        let misreads = g.misreads.map { exp(-now.timeIntervalSince($0) / (14 * 86_400)) }.reduce(0, +)
        let illegible = g.recall.isEmpty && g.real.isEmpty && g.timed.isEmpty ? 0.5 : 1 - g.legibility
        let usage = min(1, Double(g.usage) / 20)
        let due = (g.nextReview.map { $0 <= now } ?? false) ? 1.0 : 0
        return misreads + illegible + usage + due
    }

    public struct Targets: Sendable, Equatable {
        public var glyphs: [String]
        /// One look-alike pair, drilled together.
        public var pair: [String]?
        /// Steady glyphs due for review, mixed in so practice stays interleaved.
        public var review: [String]
    }

    /// 2 to 4 targets that are not yet Steady, the most urgent look-alike pair, and 2 or 3 due reviews.
    public static func targets(_ glyphs: [String: GlyphState], now: Date = .now, count: Int = 3) -> Targets {
        var ranked: [(glyph: String, priority: Double)] = []
        for (glyph, g) in glyphs where g.stage == .new || g.stage == .practising {
            ranked.append((glyph, priority(glyph, g, now: now)))
        }
        ranked.sort { a, b in a.priority == b.priority ? a.glyph < b.glyph : a.priority > b.priority }
        let picked = ranked.prefix(max(2, min(4, count))).map { $0.glyph }

        var pair: [String]?
        for g in picked {
            if let partner = worstPartner(of: g, in: glyphs, now: now) { pair = [g, partner]; break }
        }

        var due: [(glyph: String, at: Date)] = []
        for (glyph, g) in glyphs where g.stage == .steady || g.stage == .fluent {
            if let at = g.nextReview, at <= now { due.append((glyph, at)) }
        }
        due.sort { $0.at < $1.at }
        return Targets(glyphs: picked, pair: pair, review: due.prefix(3).map { $0.glyph })
    }

    /// Glyphs that ever reached Steady. A slipping glyph keeps its place here.
    public static func steadyCount(_ glyphs: [String: GlyphState]) -> Int {
        glyphs.values.filter { $0.everSteady != nil }.count
    }

    // MARK: Strokes

    /// Warm-up strokes. Each leads straight into its letters; strokes never count toward letter progress.
    public enum Stroke: String, CaseIterable, Sendable {
        case downstroke, cCurve, arch, underCurve, diagonal, oval

        public var title: String {
            switch self {
            case .downstroke: "Downstrokes"
            case .cCurve: "C-curves"
            case .arch: "Arches"
            case .underCurve: "Under-curves"
            case .diagonal: "Diagonals"
            case .oval: "Ovals"
            }
        }

        /// Letters that start with this stroke (research, Level 2 families).
        public var letters: [String] {
            switch self {
            case .downstroke: ["l", "i", "t", "f", "j", "1"]
            case .cCurve: ["c", "o", "a", "e", "s"]
            case .arch: ["n", "m", "h", "r"]
            case .underCurve: ["u", "y"]
            case .diagonal: ["v", "w", "x", "z"]
            case .oval: ["o", "a", "d", "g", "q", "0", "6", "9"]
            }
        }
    }

    public struct WarmUpRow: Sendable, Equatable {
        public var stroke: Stroke
        /// Today's targets first, then other letters from the same family.
        public var letters: [String]
    }

    /// About 30 seconds: at most three stroke rows, chosen to lead into today's targets.
    public static func warmUp(for targets: [String], rows: Int = 3) -> [WarmUpRow] {
        let matching = Stroke.allCases.filter { s in targets.contains { s.letters.contains($0.lowercased()) } }
        let strokes = (matching + Stroke.allCases.filter { !matching.contains($0) }).prefix(rows)
        return strokes.map { s in
            let first = targets.filter { s.letters.contains($0.lowercased()) }
            return WarmUpRow(stroke: s, letters: Array((first + s.letters.filter { !first.contains($0) }).prefix(4)))
        }
    }

    // MARK: Telling the grader

    /// The learner's style and look-alike forms, for the grading prompt.
    public static func graderNote(_ profile: Profile) -> String {
        let f = profile.lookAlikes
        var forms: [String] = []
        if f.crossedSeven { forms.append("7 has a short crossbar") }
        if f.crossedZ { forms.append("z and Z have a bar through the middle, unlike 2") }
        if f.flaggedOne { forms.append("1 has a small flag at the top") }
        if f.openFour { forms.append("4 is open at the top") }
        if f.curvedX { forms.append("the variable x is two back-to-back arcs, unlike the times sign") }
        if f.slashedZero { forms.append("0 has a slash") }
        let style = switch profile.writingStyle {
        case .keepMyOwn: "in their own everyday hand"
        case .print: "in separate print letters"
        case .italic: "in an italic hand, slanted slightly to the right"
        case .joined: "in joined (cursive) writing"
        }
        return forms.isEmpty ? "The learner writes \(style)." : "The learner writes \(style). Their forms: \(forms.joined(separator: "; "))."
    }
}
