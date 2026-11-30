import SwiftUI
import TutorCore

/// A picture shipped with a course, read from the Courses folder.
struct CourseImage: View {
    @Environment(AppModel.self) private var model
    let path: String

    var body: some View {
        if let image = UIImage(contentsOfFile: model.courseFileURL(path).path) {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Label("Picture missing. Copy the course pictures to the iPad.", systemImage: "photo")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 80)
        }
    }
}

/// The lesson's figures, one under the other; tap one to see it large.
struct LessonPictures: View {
    let images: [String]
    @State private var open: String?

    var body: some View {
        LessonSection(title: images.count == 1 ? "Picture" : "Pictures") {
            ForEach(images, id: \.self) { path in
                Button { open = path } label: {
                    CourseImage(path: path).clipShape(.rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Picture from the textbook. Opens large.")
            }
        }
        .sheet(item: Binding(get: { open.map(Identified.init) }, set: { open = $0?.value })) { item in
            ZoomSheet(paths: [item.value], title: "Picture")
        }
    }
}

/// Opens the textbook pages the lesson comes from.
struct BookPagesButton: View {
    let pages: [String]
    @State private var showing = false

    var body: some View {
        Button("Show Book Pages", systemImage: "book") { showing = true }
            .buttonStyle(.bordered).tint(Color.noteInk)
            .sheet(isPresented: $showing) { ZoomSheet(paths: pages, title: "Book Pages") }
    }
}

/// Full-screen pictures: swipe between them, pinch to zoom.
struct ZoomSheet: View {
    let paths: [String]
    let title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TabView {
                ForEach(paths, id: \.self) { path in
                    ZoomableImage(path: path).padding()
                }
            }
            .tabViewStyle(.page(indexDisplayMode: paths.count > 1 ? .always : .never))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done", systemImage: "checkmark") { dismiss() } }
        }
    }
}

struct ZoomableImage: View {
    let path: String
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        CourseImage(path: path)
            .scaleEffect(scale * pinch)
            .gesture(MagnifyGesture()
                .updating($pinch) { v, s, _ in s = v.magnification }
                .onEnded { v in scale = min(4, max(1, scale * v.magnification)) })
            .onTapGesture(count: 2) { withAnimation { scale = scale > 1 ? 1 : 2 } }
    }
}

private struct Identified: Identifiable {
    let value: String
    var id: String { value }
}
