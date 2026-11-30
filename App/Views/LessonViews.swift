import SwiftUI
import TutorCore

/// "1:10" or "1:02:05".
func clock(_ seconds: Int) -> String {
    let h = seconds / 3600, m = seconds / 60 % 60, s = seconds % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

/// A clip in a rounded 16:9 frame. The player shows its own title and channel.
struct ClipPlayer: View {
    let clip: VideoClip
    var autoplay = false
    var body: some View {
        VideoClipView(clip: clip, autoplay: autoplay)
            .aspectRatio(16 / 9, contentMode: .fit)
            .background(.black)
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityLabel("\(clip.title), \(clip.channel)")
    }
}

/// Where the clip sits in the whole video: a bar with the clip's span marked, and its times.
struct ClipRange: View {
    let clip: VideoClip
    /// Length of the whole video, when known.
    var videoSeconds: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let total = videoSeconds, total > 0, let end = clip.end {
                GeometryReader { g in
                    Capsule().fill(Color(uiColor: .systemFill))
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.indigo)
                                .frame(width: max(6, g.size.width * CGFloat(end - clip.start) / CGFloat(total)))
                                .offset(x: g.size.width * CGFloat(clip.start) / CGFloat(total))
                        }
                }
                .frame(height: 6)
                .accessibilityHidden(true)
            }
            HStack {
                Text(span)
                Spacer()
                if let total = videoSeconds { Text("of a \(clock(total)) lecture").foregroundStyle(.secondary) }
            }
            .font(.subheadline)
        }
    }

    private var span: String {
        guard let end = clip.end else { return "From \(clock(clip.start))" }
        let minutes = max(1, Int((Double(end - clip.start) / 60).rounded()))
        return "Clip \(clock(clip.start)) to \(clock(end)), about \(minutes) minute\(minutes == 1 ? "" : "s")"
    }
}

/// A titled inset group, as in the lesson mockup.
struct LessonSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                .padding(.leading, 16)
            VStack(alignment: .leading, spacing: 8) { content }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
        }
    }
}

/// The lesson a skill opens with: its lecture clip, then the rule, a worked example and the common mistake.
struct LessonView: View {
    let skill: Skill
    let lesson: Lesson
    var videoSeconds: Int?
    var startTitle = "Start Practice"
    var onStart: () -> Void
    /// Keep the clip playing in a small window over the paper.
    var onFloat: ((VideoClip) -> Void)?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 28) {
                clipColumn.frame(width: 600)
                ScrollView { textColumn }.frame(minWidth: 320)
            }
            .padding(.horizontal, 40)
            ScrollView { VStack(alignment: .leading, spacing: 22) { clipColumn; textColumn } }
                .padding(.horizontal, 20)
        }
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var clipColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(skill.title).font(.largeTitle.bold())
            if let audio = lesson.audio {
                LessonAudioPlayer(clip: audio)
                Text("Listen while you read, then listen again without the text, repeating each sentence aloud.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let pages = lesson.pages, !pages.isEmpty { BookPagesButton(pages: pages) }
            if let clip = lesson.clip {
                ClipPlayer(clip: clip)
                ClipRange(clip: clip, videoSeconds: videoSeconds)
                if let onFloat {
                    Button("Keep Playing While I Practise", systemImage: "pip.enter") { onFloat(clip) }
                        .buttonStyle(.bordered).tint(Color.noteInk)
                }
                Text("Plays from YouTube. Without a connection the lesson shows without the clip.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 22) {
            LessonSection(title: lesson.heading ?? "The Rule") {
                Paragraphs(text: lesson.rule).font(.title3)
                if !lesson.why.isEmpty { Paragraphs(text: lesson.why) }
            }
            if let images = lesson.images, !images.isEmpty { LessonPictures(images: images) }
            if let ex = lesson.example {
                LessonSection(title: "Worked Example") {
                    Text(ex.problem)
                    ForEach(Array(ex.steps.enumerated()), id: \.offset) { Text($0.element).font(.title3) }
                    Text(ex.answer).font(.title3.weight(.semibold))
                    if lesson.clip != nil { Text("From the lecture").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            if !lesson.mistake.isEmpty {
                LessonSection(title: "Common Mistake") {
                    Label {
                        Text(lesson.mistake)
                    } icon: {
                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                    }
                }
            }
            if !lesson.sourceRef.isEmpty {
                Text(lesson.sourceRef).font(.footnote).foregroundStyle(.secondary).padding(.leading, 16)
            }
            Button(startTitle, action: onStart)
                .buttonStyle(.borderedProminent).controlSize(.large)
                .frame(maxWidth: .infinity)
        }
        .padding(.bottom, 24)
    }
}

/// Once, before a unit's first lesson: one short intuition video. No questions after it.
struct BigPictureView: View {
    let unit: PlanUnit
    let clip: VideoClip
    let skills: [Skill]
    var onStart: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 28) {
                videoColumn.frame(width: 640)
                ScrollView { unitColumn }.frame(minWidth: 320)
            }
            .padding(.horizontal, 40)
            ScrollView { VStack(alignment: .leading, spacing: 22) { videoColumn; unitColumn } }
                .padding(.horizontal, 20)
        }
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var videoColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Big Picture").font(.subheadline.weight(.semibold)).foregroundStyle(Color.noteInk)
                Text(unit.title).font(.largeTitle.bold())
            }
            ClipPlayer(clip: clip)
            HStack {
                if let s = clip.seconds { Text("\(max(1, s / 60)) minutes. No questions after it.") }
                Spacer()
                Text(clip.channel).foregroundStyle(.secondary)
            }
            .font(.subheadline)
        }
    }

    private var unitColumn: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Watch for the idea, not the details. The lessons that follow teach each step and give you practice.")
            LessonSection(title: "In This Unit") {
                ForEach(skills.prefix(5)) { skill in
                    Label(skill.title, systemImage: "circle").foregroundStyle(.primary)
                }
                if skills.count > 5 {
                    Text("and \(skills.count - 5) more").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            VStack(spacing: 8) {
                Button("Start First Lesson", action: onStart)
                    .buttonStyle(.borderedProminent).controlSize(.large)
                Text("You can watch it again from the plan.").font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.bottom, 24)
    }
}

/// The lesson clip in a small window over the paper while the learner practises.
struct FloatingClip: View {
    let clip: VideoClip
    var onClose: () -> Void
    var onLesson: () -> Void

    var body: some View {
        VideoClipView(clip: clip, autoplay: true)
            .frame(width: 320, height: 180)
            .background(.black)
            .clipShape(.rect(cornerRadius: 12))
            .overlay(alignment: .top) {
                HStack {
                    Button("Close Clip", systemImage: "xmark", action: onClose)
                    Spacer()
                    Button("Show Lesson", systemImage: "book.pages", action: onLesson)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .padding(6)
            }
            .shadow(color: .black.opacity(0.28), radius: 17, y: 12)
    }
}

extension VideoClip: @retroactive Identifiable {
    public var id: String { "\(videoID)@\(start)" }
}

/// Text with a gap between its lines, so dialogue turns and paragraphs read as separate blocks.
/// A short line ending in a colon ("Vragen:") is a subheading; a blank line leaves a wider gap.
struct Paragraphs: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(Array(text.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, block in
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(block.split(separator: "\n").enumerated()), id: \.offset) { _, line in
                        let heading = line.count < 40 && line.hasSuffix(":")
                        Text(String(line))
                            .fontWeight(heading ? .semibold : nil)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: 680, alignment: .leading)
    }
}
