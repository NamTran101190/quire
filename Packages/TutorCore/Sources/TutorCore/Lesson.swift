import Foundation

/// A stretch of a YouTube video: the part of a lecture that teaches one skill, or a whole
/// intuition video.
public struct VideoClip: Codable, Sendable, Equatable, Hashable {
    public var videoID: String
    /// Seconds into the video.
    public var start: Int
    /// Seconds into the video; nil plays to the end.
    public var end: Int?
    /// The video's own title, e.g. "Calculus 1 Lecture 0.1: Lines, Angle of Inclination, and the Distance Formula".
    public var title: String
    public var channel: String

    public init(videoID: String, start: Int = 0, end: Int? = nil, title: String = "", channel: String = "") {
        self.videoID = videoID; self.start = start; self.end = end; self.title = title; self.channel = channel
    }

    /// Clip length in seconds, when it has an end.
    public var seconds: Int? { end.map { max(0, $0 - start) } }

    /// Clips for consecutive topics of one video. Each runs from its start to the next later
    /// start, because digests do not always list topics in time order; the last runs to `duration`.
    public static func split(videoID: String, starts: [Int], duration: Int?, title: String = "", channel: String = "") -> [VideoClip] {
        starts.map { s in
            let next = starts.filter { $0 > s }.min() ?? duration
            return VideoClip(videoID: videoID, start: s, end: next, title: title, channel: channel)
        }
    }

    /// "1:10", "0:01:10" or "70" in seconds; nil if it is not a time.
    public static func seconds(_ text: String) -> Int? {
        let parts = text.split(separator: ":").map { Int($0) }
        guard !parts.isEmpty, parts.count <= 3, parts.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
        return parts.reduce(0) { $0 * 60 + $1! }
    }
}

/// What the learner sees before the first exercise of a skill, and on demand.
/// A stretch of a course's audio file (a lesson text read aloud), for listening and dictation.
public struct AudioClip: Codable, Sendable, Equatable, Hashable {
    /// Path inside the Courses folder, e.g. "nva/les22.m4a".
    public var file: String
    /// Seconds into the file.
    public var start: Double
    /// Seconds into the file; nil plays to the end.
    public var end: Double?

    public init(file: String, start: Double = 0, end: Double? = nil) {
        self.file = file; self.start = start; self.end = end
    }
}

public struct Lesson: Codable, Sendable, Equatable {
    public var clip: VideoClip?
    /// Heading over `rule` when it is not a rule, e.g. "Text" for a language lesson's reading text.
    public var heading: String?
    /// The lesson text read aloud: the learner listens before practice.
    public var audio: AudioClip?
    /// Pictures that go with the lesson (paths inside the Courses folder), e.g. the textbook's figures.
    public var images: [String]?
    /// The textbook pages the lesson comes from, as images (paths inside the Courses folder).
    public var pages: [String]?
    public var rule: String
    public var why: String
    public var example: WorkedExample?
    public var mistake: String
    /// Where the lesson comes from, e.g. "Spivak, Calculus, p. 12". Empty if only from video.
    public var sourceRef: String

    public init(clip: VideoClip? = nil, audio: AudioClip? = nil, rule: String, why: String = "", example: WorkedExample? = nil,
                mistake: String = "", sourceRef: String = "") {
        self.clip = clip; self.audio = audio; self.rule = rule; self.why = why; self.example = example
        self.mistake = mistake; self.sourceRef = sourceRef
    }
}

public struct WorkedExample: Codable, Sendable, Equatable {
    public var problem: String
    public var steps: [String]
    public var answer: String

    public init(problem: String, steps: [String] = [], answer: String) {
        self.problem = problem; self.steps = steps; self.answer = answer
    }
}

extension TutorState {
    /// Show the lesson before this exercise: the skill has one, the learner has not seen it, and
    /// has not practised the skill yet (skills practised before lessons existed don't get one unasked).
    public func needsLesson(_ skillKey: String) -> Bool {
        skills[skillKey]?.lesson != nil && !seenLessons.contains(skillKey) && state(skillKey).attempts == 0
    }

    public mutating func markLessonSeen(_ skillKey: String) { seenLessons.insert(skillKey) }

    /// The intuition video to show before `skillKey`, if its unit has one the learner has not watched.
    /// Only before the unit's first skill, so a learner who skipped it is not asked again mid-unit.
    public func bigPicture(before skillKey: String, subject: Subject) -> VideoClip? {
        guard let unit = plans[subject]?.units.first(where: { $0.skillKeys.contains(skillKey) }),
              unit.skillKeys.first == skillKey,
              let clip = unit.intuition, !watchedIntuition.contains(clip.videoID) else { return nil }
        return clip
    }

    /// Watched or skipped: either way it is not offered again unasked.
    public mutating func markBigPictureDone(_ clip: VideoClip) { watchedIntuition.insert(clip.videoID) }
}
