import PDFKit
import PhotosUI
import SwiftUI
import TutorCore
import UniformTypeIdentifiers
import VisionKit

/// Where material arrives: files, scans, photos, pasted text. New skills are reviewed before they join the map.
struct LibraryView: View {
    @Environment(AppModel.self) private var model
    /// Set: one subject's library, with its courses' sources first. Nil: every upload.
    var subject: Subject? = nil

    @State private var pending: PendingMaterial?
    @State private var showFiles = false
    @State private var showScanner = false
    @State private var showPaste = false
    @State private var showPhotos = false
    @State private var photo: PhotosPickerItem?

    var body: some View {
        List {
            if let subject { CourseSourceSections(subject: subject) }
            let unplanned = (subject.map { [$0] } ?? Subject.allCases).filter { !model.unplannedSkills($0).isEmpty }
            if !unplanned.isEmpty {
                let count = unplanned.map { model.unplannedSkills($0).count }.reduce(0, +)
                Section {
                    HStack {
                        Text(count == 1 ? "1 new skill isn't in your plans yet." : "\(count) new skills aren't in your plans yet.")
                        Spacer()
                        Button("Update Plans") {
                            Task { for s in unplanned { await model.rebuildPlan(s) } }
                        }
                        .buttonStyle(.bordered)
                        .disabled(!model.busy.isEmpty)
                    }
                }
            }
            let materials = model.state.materials.filter { subject == nil || $0.subject == subject }
            Section {
                if materials.isEmpty {
                    Text("Nothing here yet. Add a PDF, a scan, photos or text with the plus button.")
                }
                ForEach(materials.reversed()) { m in
                    HStack(spacing: 14) {
                        SubjectTile(subject: m.subject, size: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.title)
                            Text("\(m.subject.name(model.state.profile)). \(kindName(m.kind)), \(m.skillKeys.count == 1 ? "1 skill" : "\(m.skillKeys.count) skills")")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions { Button("Remove", role: .destructive) { model.deleteMaterial(m) } }
                }
            } header: {
                Text(subject == nil ? "On This iPad" : "My Uploads")
            } footer: {
                Text("Drag files here from Files, Mail or Safari.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(subject.map { "\($0.name(model.state.profile)) Library" } ?? "Library")
        .busyStatus()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Import Files", systemImage: "doc") { showFiles = true }
                    Button("Scan Documents", systemImage: "doc.viewfinder") { showScanner = true }
                        .disabled(!VNDocumentCameraViewController.isSupported)
                    Button("Choose Photos", systemImage: "photo") { showPhotos = true }
                    Button("Paste Text", systemImage: "doc.on.clipboard") { showPaste = true }
                } label: { Label("Add Material", systemImage: "plus") }
            }
        }
        .dropDestination(for: Data.self) { items, _ in
            guard let data = items.first else { return false }
            if let kind = Self.kind(of: data) {
                pending = PendingMaterial(data: kind == .image ? (ImagePrep.jpeg(data) ?? data) : data, kind: kind,
                                          title: "Dropped \(Date.now.formatted(date: .abbreviated, time: .shortened))")
                return true
            }
            return false
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .image, .plainText, .text]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { return }
            let title = url.deletingPathExtension().lastPathComponent
            let type = UTType(filenameExtension: url.pathExtension)
            if type?.conforms(to: .pdf) == true {
                pending = PendingMaterial(data: data, kind: .pdf, title: title)
            } else if type?.conforms(to: .image) == true, let jpeg = ImagePrep.jpeg(data) {
                pending = PendingMaterial(data: jpeg, kind: .image, title: title)
            } else {
                pending = PendingMaterial(data: data, kind: .text, title: title)
            }
        }
        .photosPicker(isPresented: $showPhotos, selection: $photo, matching: .images)
        .onChange(of: photo) {
            guard let photo else { return }
            Task {
                if let data = try? await photo.loadTransferable(type: Data.self), let jpeg = ImagePrep.jpeg(data) {
                    pending = PendingMaterial(data: jpeg, kind: .image, title: "Photo, \(Date.now.formatted(date: .abbreviated, time: .omitted))")
                }
                self.photo = nil
            }
        }
        .sheet(isPresented: $showScanner) {
            DocumentScanner { pdf in
                showScanner = false
                if let pdf { pending = PendingMaterial(data: pdf, kind: .pdf, title: "Scan, \(Date.now.formatted(date: .abbreviated, time: .omitted))") }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showPaste) {
            PasteSheet { text in
                showPaste = false
                if let text { pending = PendingMaterial(data: Data(text.utf8), kind: .text, title: String(text.prefix(40))) }
            }
        }
        .sheet(item: $pending) { p in
            ImportSheet(material: p, subject: subject ?? .language) { title, subject in
                pending = nil
                Task { await model.readMaterial(data: p.data, kind: p.kind, title: title, subject: subject) }
            }
        }
    }

    private func kindName(_ kind: MaterialKind) -> String {
        switch kind { case .pdf: "PDF"; case .image: "Photo"; case .text: "Text" }
    }

    static func kind(of data: Data) -> MaterialKind? {
        if data.starts(with: Array("%PDF".utf8)) { return .pdf }
        if UIImage(data: data) != nil { return .image }
        if String(data: data, encoding: .utf8) != nil { return .text }
        return nil
    }
}

struct PendingMaterial: Identifiable {
    let id = UUID()
    var data: Data
    var kind: MaterialKind
    var title: String
}

/// Name it and pick a subject before the model reads it.
struct ImportSheet: View {
    let material: PendingMaterial
    @State var subject: Subject
    var onImport: (String, Subject) -> Void
    @State private var title = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                Picker("Subject", selection: $subject) {
                    ForEach(Subject.allCases) { Text($0.name(model.state.profile)).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Quire reads it and lists the skills it finds for you to review. Large PDFs take a minute.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle("Add Material")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Read", systemImage: "checkmark", role: .confirm) { onImport(title, subject) }.disabled(title.isEmpty)
                }
            }
            .onAppear { title = material.title }
        }
        .presentationDetents([.medium])
    }
}

struct PasteSheet: View {
    var onDone: (String?) -> Void
    @State private var text = ""
    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .padding()
                .navigationTitle("Paste Text")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { onDone(nil) } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Next") { onDone(text) }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onAppear { text = UIPasteboard.general.string ?? "" }
        }
    }
}

enum ImagePrep {
    /// Photos may be HEIC and huge; the API wants JPEG/PNG and gains nothing past ~2000 px.
    static func jpeg(_ data: Data, maxSide: CGFloat = 2000) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.85) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

/// Camera page scanner; returns the pages as one PDF.
struct DocumentScanner: UIViewControllerRepresentable {
    var onFinish: (Data?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: (Data?) -> Void
        init(onFinish: @escaping (Data?) -> Void) { self.onFinish = onFinish }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let doc = PDFDocument()
            for i in 0..<scan.pageCount {
                let page = scan.imageOfPage(at: i)
                if let jpeg = page.jpegData(compressionQuality: 0.8).flatMap({ ImagePrep.jpeg($0) }),
                   let img = UIImage(data: jpeg), let pdfPage = PDFPage(image: img) {
                    doc.insert(pdfPage, at: doc.pageCount)
                }
            }
            onFinish(doc.dataRepresentation())
        }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { onFinish(nil) }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { onFinish(nil) }
    }
}
