import Foundation
import Testing
@testable import TutorCore

@Suite struct VideoClipTests {
    @Test func parsesTimes() {
        #expect(VideoClip.seconds("0:01:10") == 70)
        #expect(VideoClip.seconds("1:10") == 70)
        #expect(VideoClip.seconds("70") == 70)
        #expect(VideoClip.seconds("1:x") == nil)
        #expect(VideoClip.seconds("") == nil)
        #expect(VideoClip.seconds("1:2:3:4") == nil)
    }

    @Test func splitEndsAtNextLaterStartEvenOutOfOrder() {
        // Leonard Calculus 1 lecture 0.2 lists 1:18:00 before 0:45:28.
        let clips = VideoClip.split(videoID: "v", starts: [0, 4680, 2728, 5442], duration: 5826)
        #expect(clips.map(\.end) == [2728, 5442, 4680, 5826])
        #expect(clips[0].seconds == 2728)
    }

    @Test func clipWithoutEndHasNoLength() {
        #expect(VideoClip(videoID: "v", start: 70).seconds == nil)
    }
}

@Suite struct LessonFlowTests {
    let clip = VideoClip(videoID: "intro", title: "The essence of calculus", channel: "3Blue1Brown")

    func state() -> TutorState {
        var s = sampleState()
        s.skills["a"]?.lesson = Lesson(rule: "m = (y2 - y1) / (x2 - x1)")
        s.plans[.math]?.units[0].intuition = clip
        return s
    }

    @Test func lessonShowsOnceThenNotAgain() {
        var s = state()
        #expect(s.needsLesson("a"))
        #expect(!s.needsLesson("b"), "b has no lesson")
        s.markLessonSeen("a")
        #expect(!s.needsLesson("a"))
    }

    @Test func noLessonUnaskedForASkillAlreadyPractised() {
        var s = state()
        s.skillStates["a"] = mastered()
        #expect(!s.needsLesson("a"))
    }

    @Test func bigPictureOnlyBeforeUnitsFirstSkillAndOnce() {
        var s = state()
        #expect(s.bigPicture(before: "a", subject: .math) == clip)
        #expect(s.bigPicture(before: "b", subject: .math) == nil, "not mid-unit")
        #expect(s.bigPicture(before: "c", subject: .math) == nil, "U2 has no intuition video")
        s.markBigPictureDone(clip)
        #expect(s.bigPicture(before: "a", subject: .math) == nil)
    }

    @Test func mergeKeepsAnExistingLesson() {
        var s = state()
        s.merge([Skill(key: "a", subject: .math, title: "A", summary: "", lesson: Lesson(rule: "other"))])
        #expect(s.skills["a"]?.lesson?.rule == "m = (y2 - y1) / (x2 - x1)")
        s.merge([Skill(key: "b", subject: .math, title: "B", summary: "", lesson: Lesson(rule: "new"))])
        #expect(s.skills["b"]?.lesson?.rule == "new")
    }

    @Test func roundTripsAndOldStateLoads() throws {
        var s = state()
        s.markLessonSeen("a"); s.markBigPictureDone(clip)
        let back = try JSONDecoder().decode(TutorState.self, from: JSONEncoder().encode(s))
        #expect(back == s)
        let old = try JSONDecoder().decode(TutorState.self, from: Data(#"{"skills":{"a":{"key":"a","subject":"math","title":"A","summary":"","prerequisites":[],"examples":[]}}}"#.utf8))
        #expect(old.skills["a"]?.lesson == nil)
        #expect(old.seenLessons.isEmpty && old.watchedIntuition.isEmpty)
    }
}
