import Foundation
import Testing
@testable import TutorCore

@Suite struct SchedulerTests {
    @Test func startsWithFirstSkillOnly() {
        let next = Scheduler.next(subject: .math, state: sampleState(), now: t0)
        #expect(next.map(\.key) == ["a"])
    }

    @Test func unlocksDependentSkillOnceReady() {
        var s = sampleState()
        s.skillStates["a"] = mastered()
        let next = Scheduler.next(subject: .math, state: s, now: t0)
        #expect(next.map(\.key) == ["b"])
    }

    @Test func nextUnitOpensEarlyForFastLearner() {
        var s = sampleState()
        s.skillStates["a"] = mastered()
        s.skillStates["b"] = mastered()
        #expect(Scheduler.next(subject: .math, state: s, now: t0).map(\.key) == ["c"])
    }

    @Test func learnerAheadOfThePlanRunsOnToTheNextUnfinishedUnit() {
        // Units dated far ahead: once the next one is mastered too, the one after it opens.
        var s = sampleState()
        s.merge([Skill(key: "d", subject: .math, title: "D", summary: "", prerequisites: ["c"])])
        s.plans[.math]!.units.append(PlanUnit(title: "U3", skillKeys: ["d"], startDate: t0 + 40 * day,
                                              endDate: t0 + 50 * day, focus: ""))
        for k in ["a", "b", "c"] { s.skillStates[k] = mastered() }
        #expect(Scheduler.next(subject: .math, state: s, now: t0).map(\.key) == ["d"])
    }

    @Test func dueReviewIsScheduled() {
        var s = sampleState()
        s.skillStates["a"] = mastered()
        let later = t0 + 5 * day
        let next = Scheduler.next(subject: .math, state: s, now: later)
        #expect(next.contains { $0.key == "a" && $0.reason == .review })
    }

    @Test func strugglingSkillComesFirst() {
        var s = sampleState()
        s.skillStates["a"] = mastered()
        var b = SkillState()
        b.attempts = 4; b.recentScores = [0.2, 0.1]
        s.skillStates["b"] = b
        #expect(Scheduler.next(subject: .math, state: s, now: t0).first == ScheduledSkill(key: "b", reason: .remediate, difficulty: 2))
    }
}

@Suite struct PacingTests {
    @Test func behindWhenTimePassesWithoutMastery() {
        var s = sampleState()
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "p", referenceAnswer: "r")
        s.attempts = (0..<20).map { i in
            Attempt(exercise: ex, grade: Grade(score: 0.3, verdict: .incorrect, feedback: ""), usedHint: false, seconds: 30, at: t0 + Double(i) * 3600)
        }
        let now = t0 + 20 * day
        #expect(Pacing.report(subject: .math, state: s, now: now).status == .behind)
        #expect(Pacing.shouldReplan(subject: .math, state: s, now: now))
    }

    @Test func noReplanWithoutEnoughEvidence() {
        var s = sampleState()
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "p", referenceAnswer: "r")
        s.attempts = [Attempt(exercise: ex, grade: Grade(score: 0, verdict: .incorrect, feedback: ""), usedHint: false, seconds: 30, at: t0)]
        #expect(!Pacing.shouldReplan(subject: .math, state: s, now: t0 + 20 * day))
    }

    @Test func topErrorsCountsTags() {
        var s = sampleState()
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "p", referenceAnswer: "r")
        for tags in [["sign-error"], ["sign-error", "units"], ["units"], ["sign-error"]] {
            s.attempts.append(Attempt(exercise: ex, grade: Grade(score: 0, verdict: .incorrect, feedback: "", errorTags: tags), usedHint: false, seconds: 1, at: t0))
        }
        #expect(Pacing.topErrors(subject: .math, state: s) == ["sign-error", "units"])
    }
}

@Suite struct LearnerTests {
    @Test func recordUpdatesStateAndQueue() throws {
        var s = sampleState()
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "p", referenceAnswer: "r")
        s.queue = [ex]
        try Learner.record(ex, grade: Grade(score: 1, verdict: .correct, feedback: ""), usedHint: false, seconds: 20, into: &s, now: t0)
        #expect(s.queue.isEmpty)
        #expect(s.attempts.count == 1)
        #expect(s.state("a").pKnown > Mastery.params.pInit)
    }

    @Test func picksQueuedExerciseClosestInDifficulty() {
        var s = sampleState()
        let easy = Exercise(skillKey: "a", subject: .math, difficulty: 1, mode: .handwriting, prompt: "e", referenceAnswer: "")
        let fit = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "f", referenceAnswer: "")
        s.queue = [easy, fit]
        #expect(Learner.nextExercise(subject: .math, state: s, now: t0) == fit)
    }

    @Test func asksForExercisesWhenQueueIsThin() {
        let s = sampleState()
        #expect(Learner.needsExercises(subject: .math, state: s, now: t0).map(\.key) == ["a"])
    }
}

@Suite struct TutorTests {
    @Test func planDropsUnknownSkillKeys() async throws {
        let s = sampleState()
        let llm = FakeLLM([#"""
        {"summary":"s","strategy":"st","units":[
          {"title":"U","skillKeys":["a","ghost"],"startDate":"2027-01-15","endDate":"2027-01-20","focus":"f"},
          {"title":"Empty","skillKeys":["ghost"],"startDate":"2027-01-21","endDate":"2027-01-22","focus":"f"}]}
        """#])
        let plan = try await Tutor(llm: llm).makePlan(goal: s.goals[.math]!, state: s, now: t0)
        #expect(plan.units.count == 1)
        #expect(plan.units[0].skillKeys == ["a"])
        #expect(plan.revision == 2)
        #expect(DayFormat.string(plan.units[0].startDate) == "2027-01-15")
    }

    @Test func exercisesCarryRecurringErrorsIntoPrompt() async throws {
        var s = sampleState()
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .handwriting, prompt: "old one", referenceAnswer: "")
        s.attempts = [Attempt(exercise: ex, grade: Grade(score: 0, verdict: .incorrect, feedback: "", errorTags: ["sign-error"]), usedHint: false, seconds: 1, at: t0)]
        let llm = FakeLLM([#"""
        {"exercises":[
          {"mode":"handwriting","prompt":"Solve 2x-3=5","choices":[],"correctChoice":-1,"referenceAnswer":"x=4","solutionSteps":["2x=8","x=4"],"hint":"add 3"},
          {"mode":"multipleChoice","prompt":"Pick","choices":["1","2"],"correctChoice":1,"referenceAnswer":"2","solutionSteps":[],"hint":""}]}
        """#])
        let out = try await Tutor(llm: llm).generateExercises(for: ScheduledSkill(key: "a", reason: .learn, difficulty: 2), state: s)
        #expect(out.count == 2)
        #expect(out[0].correctChoice == nil)
        #expect(out[1].correctChoice == 1)
        #expect(llm.prompts[0].contains("sign-error"))
        #expect(llm.prompts[0].contains("old one"))
    }

    @Test func multipleChoiceGradesLocally() async throws {
        let llm = FakeLLM([])
        let ex = Exercise(skillKey: "a", subject: .math, difficulty: 2, mode: .multipleChoice, prompt: "", choices: ["x", "y"], correctChoice: 1, referenceAnswer: "y")
        let g = try await Tutor(llm: llm).grade(ex, answer: .choice(1), profile: Profile())
        #expect(g.verdict == .correct)
        #expect(llm.prompts.isEmpty)
    }
}

@Suite struct ClientTests {
    @Test func requestBodyHasModelSchemaAndFallback() throws {
        let req = try ClaudeClient(apiKey: "k").request(system: "sys", input: [.text("hi"), .image(Data([1]), mediaType: "image/png")],
                                                       schema: Schema.object(["x": Schema.string()]), effort: .low)
        let body = try JSONDecoder().decode(JSONValue.self, from: req.httpBody!)
        #expect(body["model"] == "claude-opus-5-5")
        #expect(body["output_config"]?["effort"] == "low")
        #expect(body["output_config"]?["format"]?["schema"]?["additionalProperties"] == false)
        #expect(body["fallbacks"] == "default")
        #expect(req.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        #expect(req.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
        #expect(body["thinking"] == nil)
    }

    @Test func haikuRequestLeavesOutFallback() throws {
        let req = try ClaudeClient(apiKey: "k", model: "claude-haiku-5-5").request(system: "s", input: [.text("hi")],
                                                                                  schema: [:], effort: .low)
        let body = try JSONDecoder().decode(JSONValue.self, from: req.httpBody!)
        #expect(body["model"] == "claude-haiku-5-5")
        #expect(body["fallbacks"] == nil)
        #expect(req.value(forHTTPHeaderField: "anthropic-beta") == nil)
    }

    @Test func missingKeyThrows() {
        #expect(throws: LLMError.missingAPIKey) {
            try ClaudeClient(apiKey: "").request(system: "", input: [], schema: [:], effort: .low)
        }
    }

    @Test func streamAccumulatesTextAndIgnoresThinking() throws {
        var acc = StreamAccumulator()
        for line in [
            #"data: {"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":""}}"#,
            #"data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"hmm"}}"#,
            #"data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"{\"a\":"}}"#,
            "event: content_block_delta",
            #"data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"1}"}}"#,
            #"data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}"#,
        ] { try acc.consume(line) }
        #expect(String(decoding: try acc.finish(), as: UTF8.self) == #"{"a":1}"#)
    }

    @Test func fallbackBlockResetsText() throws {
        var acc = StreamAccumulator()
        try acc.consume(#"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"{\"partial"}}"#)
        try acc.consume(#"data: {"type":"content_block_start","index":1,"content_block":{"type":"fallback"}}"#)
        try acc.consume(#"data: {"type":"content_block_delta","index":2,"delta":{"type":"text_delta","text":"{}"}}"#)
        try acc.consume(#"data: {"type":"message_delta","delta":{"stop_reason":"end_turn"}}"#)
        #expect(String(decoding: try acc.finish(), as: UTF8.self) == "{}")
    }

    @Test func refusalAndTruncationThrow() throws {
        var acc = StreamAccumulator()
        try acc.consume(#"data: {"type":"message_delta","delta":{"stop_reason":"refusal","stop_details":{"category":"cyber"}}}"#)
        #expect(throws: LLMError.refused("cyber")) { try acc.finish() }
        var acc2 = StreamAccumulator()
        try acc2.consume(#"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"{"}}"#)
        try acc2.consume(#"data: {"type":"message_delta","delta":{"stop_reason":"max_tokens"}}"#)
        #expect(throws: LLMError.truncated) { try acc2.finish() }
    }
}

@Suite struct StoreTests {
    @Test func roundTrips() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = Store(root: dir)
        var s = sampleState()
        s.skillStates["a"] = mastered()
        try await store.save(s)
        let loaded = try await store.load()
        #expect(loaded == s)
        try? FileManager.default.removeItem(at: dir)
    }
}
