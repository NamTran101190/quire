import Foundation
import Testing
@testable import TutorCore

func read(_ glyph: String, as r: String? = nil, confidence: Double = 1, runnerUp: String? = nil, runnerUpConfidence: Double? = nil) -> GlyphReading {
    GlyphReading(expected: glyph, read: r ?? glyph, confidence: confidence, runnerUp: runnerUp, runnerUpConfidence: runnerUpConfidence)
}

@Suite struct HandwritingScoreTests {
    @Test func scoresClearUnsureAndMisread() {
        #expect(Handwriting.score(read("z")) == 1)
        #expect(Handwriting.score(read("z", confidence: 0.5)) == 0.5)
        #expect(Handwriting.score(read("z", confidence: 0.9, runnerUp: "2", runnerUpConfidence: 0.8)) == 0.5)
        // A close runner-up that is not a look-alike does not count against it.
        #expect(Handwriting.score(read("z", confidence: 0.9, runnerUp: "k", runnerUpConfidence: 0.8)) == 1)
        #expect(Handwriting.score(read("z", as: "2")) == 0)
    }

    @Test func partnersIncludeLookAlikesAndCase() {
        #expect(Handwriting.partners(of: "z") == ["2", "Z"])
        #expect(Handwriting.partners(of: "1").isSuperset(of: ["7", "l", "I"]))
        #expect(Handwriting.partners(of: "c").contains("C"))
        #expect(!Handwriting.partners(of: "z").contains("z"))
    }

    @Test func legibilityTakesTheLowerOfDrillsAndRealAnswers() {
        var g = GlyphState()
        g.recall = Array(repeating: 1, count: 10)
        #expect(g.legibility == 1)
        g.real = [1, 0, 0]
        #expect(g.legibility < 0.5)
    }

    @Test func misreadGlyphsComparesCharacters() {
        let pairs = Handwriting.misreadGlyphs(read: "x = z", intended: "x = 2")
        #expect(pairs.count == 1 && pairs[0].intended == "2" && pairs[0].read == "z")
        #expect(Handwriting.misreadGlyphs(read: "x = 2", intended: "x = 12").isEmpty)
    }
}

@Suite struct GlyphStageTests {
    @Test func threeGoodCopiesMoveNewToPractising() {
        var glyphs: [String: GlyphState] = [:]
        for _ in 0..<2 { Handwriting.record(read("a"), drill: .copy, mixed: false, into: &glyphs, now: t0, calendar: utc) }
        #expect(glyphs["a"]!.stage == .new)
        Handwriting.record(read("a"), drill: .trace, mixed: false, into: &glyphs, now: t0, calendar: utc)
        #expect(glyphs["a"]!.stage == .practising)
    }

    @Test func steadyNeedsMixedRecallOnTwoDays() {
        var glyphs: [String: GlyphState] = [:]
        for _ in 0..<12 { Handwriting.record(read("q"), drill: .memory, mixed: true, into: &glyphs, now: t0, calendar: utc) }
        #expect(glyphs["q"]!.stage == .practising)
        // Unmixed sets on day two do not count.
        for _ in 0..<5 { Handwriting.record(read("q"), drill: .memory, mixed: false, into: &glyphs, now: t0 + day, calendar: utc) }
        #expect(glyphs["q"]!.stage == .practising)
        Handwriting.record(read("q"), drill: .dictation, mixed: true, into: &glyphs, now: t0 + day, calendar: utc)
        #expect(glyphs["q"]!.stage == .steady)
        #expect(glyphs["q"]!.nextReview == t0 + 2 * day)
        #expect(Handwriting.steadyCount(glyphs) == 1)
    }

    @Test func twoMisreadsInAWeekSendItBackButTheCountStays() {
        var glyphs: [String: GlyphState] = [:]
        Handwriting.applyBaseline(Array(repeating: read("2"), count: 5), into: &glyphs, now: t0)
        #expect(glyphs["2"]!.stage == .steady)
        Handwriting.recordMisread(intended: "2", readAs: "z", into: &glyphs, now: t0 + 2 * day)
        #expect(glyphs["2"]!.stage == .steady)
        Handwriting.recordMisread(intended: "2", readAs: "z", into: &glyphs, now: t0 + 5 * day)
        #expect(glyphs["2"]!.stage == .practising)
        #expect(glyphs["2"]!.needsPractice)
        #expect(glyphs["2"]!.nextReview == t0 + 6 * day)
        #expect(Handwriting.steadyCount(glyphs) == 1)
    }

    @Test func misreadsNeverTouchSkillState() {
        var s = sampleState()
        let before = s.skillStates
        Handwriting.recordMisread(intended: "2", readAs: "z", into: &s.glyphs, now: t0)
        #expect(s.skillStates == before)
        #expect(s.glyphs["2"]!.misreads.count == 1)
    }

    @Test func fluentAfterTimedAndRealHoldForTwoWeeks() {
        var glyphs: [String: GlyphState] = [:]
        Handwriting.applyBaseline(Array(repeating: read("e"), count: 5), into: &glyphs, now: t0)
        for i in 0..<5 {
            Handwriting.record(read("e"), drill: .timed, mixed: true, into: &glyphs, now: t0 + Double(i) * day, calendar: utc)
            Handwriting.recordReal(read("e"), into: &glyphs, now: t0 + Double(i) * day)
        }
        #expect(glyphs["e"]!.stage == .steady)
        Handwriting.recordReal(read("e"), into: &glyphs, now: t0 + 15 * day)
        #expect(glyphs["e"]!.stage == .fluent)
    }

    @Test func reviewsExpandOnSuccessAndResetOnMisread() {
        var glyphs: [String: GlyphState] = [:]
        Handwriting.applyBaseline(Array(repeating: read("7"), count: 5), into: &glyphs, now: t0)
        Handwriting.record(read("7"), drill: .dictation, mixed: true, into: &glyphs, now: t0 + day, calendar: utc)
        #expect(glyphs["7"]!.intervalDays == 2)
        Handwriting.record(read("7", as: "1"), drill: .dictation, mixed: true, into: &glyphs, now: t0 + 3 * day, calendar: utc)
        #expect(glyphs["7"]!.intervalDays == 1)
    }
}

@Suite struct HandwritingPlanTests {
    @Test func targetsPickTroubleAPairAndDueReviews() {
        var glyphs: [String: GlyphState] = [:]
        Handwriting.recordMisread(intended: "2", readAs: "z", into: &glyphs, now: t0 - day)
        Handwriting.recordMisread(intended: "2", readAs: "z", into: &glyphs, now: t0 - day)
        for g in ["a", "e", "q"] { Handwriting.record(read(g), drill: .memory, mixed: true, into: &glyphs, now: t0 - day, calendar: utc) }
        Handwriting.applyBaseline(Array(repeating: read("s"), count: 5), into: &glyphs, now: t0 - 2 * day)
        let t = Handwriting.targets(glyphs, now: t0)
        #expect(t.glyphs.first == "2")
        #expect(t.pair?.first == "2")
        #expect(t.pair.map { Handwriting.partners(of: "2").contains($0[1]) } == true)
        #expect(t.review == ["s"])
        #expect(!t.glyphs.contains("s"))
    }

    @Test func warmUpLeadsIntoTodaysLetters() {
        let rows = Handwriting.warmUp(for: ["z", "a"])
        #expect(rows.count == 3)
        #expect(rows.contains { $0.stroke == .diagonal && $0.letters.first == "z" })
        #expect(rows.contains { $0.stroke == .cCurve && $0.letters.first == "a" })
        #expect(rows.allSatisfy { !$0.letters.isEmpty })
    }

    @Test func graderHearsStyleAndForms() async throws {
        var profile = Profile()
        #expect(!Handwriting.graderNote(profile).contains("Their forms"))
        profile.lookAlikes = .suggested
        profile.writingStyle = .italic
        #expect(Handwriting.graderNote(profile).contains("crossbar"))
        #expect(Handwriting.graderNote(profile).contains("italic"))
        profile.lookAlikes = .plain
        #expect(!Handwriting.graderNote(profile).contains("Their forms"))

        let llm = FakeLLM([#"{"score":1,"verdict":"correct","lines":[],"feedback":"","stepIssues":[],"errorTags":[],"misconception":""}"#])
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "p", referenceAnswer: "r")
        _ = try await Tutor(llm: llm).grade(ex, answer: .handwriting(png: Data()), profile: Profile(lookAlikes: .suggested))
        #expect(llm.prompts[0].contains("7 has a short crossbar"))
    }

    @Test func olderSavedStateStillLoads() throws {
        let json = #"{"profile":{"nativeLanguage":"Vietnamese","targetLanguage":"English","dailyMinutes":{"math":15}},"skills":{}}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let s = try decoder.decode(TutorState.self, from: Data(json.utf8))
        #expect(s.profile.nativeLanguage == "Vietnamese")
        #expect(s.profile.restDaysPerWeek == 2)
        #expect(s.profile.lookAlikes == .plain)
        #expect(s.glyphs.isEmpty)
    }
}
