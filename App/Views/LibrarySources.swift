import PDFKit
import SwiftUI
import TutorCore

/// The books, video courses and audio a subject's courses were built from, by milestone.
struct CourseSourceSections: View {
    @Environment(AppModel.self) private var model
    let subject: Subject

    var body: some View {
        let state = model.state
        let outlines = LearningPath.current(subject, state: state)?.milestones(state)
            ?? state.outlines.values.filter { $0.subject == subject }.sorted { $0.id < $1.id }
        ForEach(Array(outlines.enumerated()), id: \.element.id) { i, outline in
            if !outline.sources.isEmpty {
                Section("Milestone \(i + 1), \(outline.title)") {
                    ForEach(outline.sources) { source in
                        NavigationLink { SourceView(course: outline, source: source) } label: { SourceRow(source: source) }
                    }
                }
            }
        }
    }
}

struct SourceRow: View {
    let source: LibrarySource
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: source.kind.symbol)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(source.kind.color, in: .rect(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(source.title)
                Text(source.detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

extension LibrarySource.Kind {
    var symbol: String {
        switch self { case .book: "book.closed.fill"; case .videos: "play.fill"; case .audio: "waveform" }
    }
    var color: Color {
        switch self { case .book: .teal; case .videos: .red; case .audio: .indigo }
    }
}

/// One source: a book opens in the reader, a video course lists its videos, audio lists its lessons.
struct SourceView: View {
    @Environment(AppModel.self) private var model
    let course: CourseOutline
    let source: LibrarySource
    @State private var playing: VideoClip?

    var body: some View {
        Group {
            switch source.kind {
            case .book:
                if let file = source.file, case let url = model.courseFileURL("\(course.id)/\(file)"),
                   FileManager.default.fileExists(atPath: url.path) {
                    PDFReader(url: url).ignoresSafeArea(edges: .bottom)
                } else {
                    ContentUnavailableView("Book Not on This iPad", systemImage: "book.closed",
                                           description: Text("Copy the course's book PDF to the iPad to read it here."))
                }
            case .videos:
                List {
                    Section {
                        ForEach(Array(source.videos.enumerated()), id: \.element.id) { i, v in
                            Button {
                                playing = VideoClip(videoID: v.id, title: v.title, channel: source.title)
                            } label: {
                                HStack {
                                    Text("\(i + 1).").monospacedDigit().foregroundStyle(.secondary)
                                    Text(v.title).foregroundStyle(.primary)
                                    Spacer()
                                    if v.seconds > 0 { Text("\(max(1, v.seconds / 60)) min").font(.subheadline).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    } footer: { Text("Videos stream from YouTube.") }
                }
            case .audio:
                List {
                    ForEach(1...max(1, course.modules.count), id: \.self) { n in
                        DisclosureGroup("Les \(n)") {
                            LessonAudioPlayer(clip: AudioClip(file: "\(course.id)/les\(String(format: "%02d", n)).m4a", start: 0))
                        }
                    }
                }
            }
        }
        .navigationTitle(source.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $playing) { clip in
            NavigationStack {
                VStack(alignment: .leading, spacing: 14) {
                    ClipPlayer(clip: clip, autoplay: true)
                    Text(clip.channel).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(24)
                .navigationTitle(clip.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done", systemImage: "checkmark") { playing = nil } }
            }
        }
    }
}

/// A PDF with thumbnails and search from the system viewer.
struct PDFReader: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}
