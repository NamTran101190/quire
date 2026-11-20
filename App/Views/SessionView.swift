import PencilKit
import SwiftUI
import TutorCore

/// One practice session over one or more subjects. Owns the flow of a single exercise:
/// write, check, read the margin notes, confirm unclear readings, then the verdict.
@MainActor @Observable
final class SessionFlow {
    let subjects: [Subject]
    var subjectIndex = 0
    var done = 0
    var total = 0
    var answered = 0
    var finished = false

    var exercise: Exercise?
    var drawing = PKDrawing()
    var choice: Int?
    /// The grade on screen.
    var grade: Grade?
    /// The first confirmed reading of the first try: the only grade that counts.
    var firstGrade: Grade?
    var picks: [Int: String] = [:]
    var notes: [MarginNote] = []
    /// Readings that could not be placed beside their line; shown as a list in the inspector.
    var listedReadings: [LineReading] = []
    var revealed = 0
    var helpUsed = false
    var showStep = false
    var showSolution = false
    var checking = false
    var started = Date.now

    init(subjects: [Subject]) { self.subjects = subjects }

    var subject: Subject { subjects[min(subjectIndex, subjects.count - 1)] }
    var isPending: Bool { grade?.isPending ?? false }
    var hasVerdict: Bool { grade != nil && !isPending }
    var canCheck: Bool {
        guard let exercise, grade == nil, !checking else { return false }
        return exercise.mode == .handwriting ? !drawing.strokes.isEmpty : choice != nil
    }

    func start(_ model: AppModel) {
        total = model.session(subject)?.count ?? 5
        load(model)
    }

    func load(_ model: AppModel) {
        model.refill(subject)
        exercise = model.nextExercise(subject)
        drawing = (exercise == nil ? nil : Launch.demoDrawing()) ?? PKDrawing(); choice = nil
        grade = nil; firstGrade = nil; picks = [:]; notes = []; listedReadings = []; revealed = 0
        helpUsed = false; showStep = false; showSolution = false
        started = .now
    }

    func check(_ model: AppModel, placeNotes: Bool) async {
        guard let exercise else { return }
        let answer: Tutor.Answer
        if exercise.mode == .multipleChoice, let choice { answer = .choice(choice) }
        else if let png = drawing.pngForGrading(in: Paper.writingArea) { answer = .handwriting(png: png) }
        else { return }
        checking = true
        defer { checking = false }
        guard let g = await model.submit(exercise, answer: answer) else { return }
        show(g, placeNotes: placeNotes)
        if firstGrade == nil { firstGrade = g }
        await reveal()
    }

    private func show(_ g: Grade, placeNotes: Bool) {
        grade = g
        picks = [:]
        let bands = drawing.lineBands(in: Paper.writingArea)
        if placeNotes, !g.lines.isEmpty, bands.count == g.lines.count {
            notes = zip(bands, g.lines).enumerated().map { MarginNote(id: $0.offset, y: CGFloat($0.element.0.lowerBound), reading: $0.element.1) }
            listedReadings = []
        } else {
            notes = []
            listedReadings = g.lines
        }
    }

    private func reveal() async {
        revealed = 0
        for i in notes.indices {
            try? await Task.sleep(for: .milliseconds(150))
            revealed = i + 1
        }
    }

    func pick(_ line: Int, _ text: String, model: AppModel) async {
        picks[line] = text
        guard let grade, let exercise else { return }
        if grade.lines.indices.contains(line), text != grade.lines[line].text {
            model.noteMisread(read: grade.lines[line].text, intended: text)
        }
        let unsure = grade.lines.indices.filter { grade.lines[$0].isUnsure }
        guard unsure.allSatisfy({ picks[$0] != nil }) else { return }
        guard let confirmed = await model.confirm(grade, picks: picks, exercise: exercise) else { return }
        let wasFirst = firstGrade == grade
        self.grade = confirmed
        if wasFirst { firstGrade = confirmed }
        for i in notes.indices where i < confirmed.lines.count { notes[i].reading = confirmed.lines[i] }
        if !listedReadings.isEmpty { listedReadings = confirmed.lines }
    }

    /// Keep the writing so the learner can fix it on the page. The first try still counts, not this one.
    func fixOnPage() {
        grade = nil; notes = []; listedReadings = []; picks = [:]; revealed = 0
    }

    /// The grader read the handwriting wrong: drop this grade so it never counts.
    func misread() {
        if firstGrade == grade { firstGrade = nil }
        fixOnPage()
    }

    func next(_ model: AppModel) {
        if let exercise {
            let counted = firstGrade.flatMap { $0.isPending ? nil : $0 }
            model.commit(exercise, grade: counted, usedHint: helpUsed, seconds: Date.now.timeIntervalSince(started))
            if counted != nil { answered += 1 }
        }
        done += 1
        if done >= total {
            subjectIndex += 1
            guard subjectIndex < subjects.count else { finished = true; return }
            done = 0
            total = model.session(subject)?.count ?? 5
        }
        load(model)
    }
}

struct SessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("allowFingerDrawing") private var allowFinger = false

    @State private var flow: SessionFlow
    @State private var showInspector = false
    @State private var showNudge = false
    /// Wide enough for the paper and the inspector side by side; otherwise feedback docks under the paper.
    @State private var wide = true
    private let controller = CanvasController()

    init(subjects: [Subject]) { _flow = State(initialValue: SessionFlow(subjects: subjects)) }

    /// Notes sit beside the ink only with room for them and text that fits.
    private var notesInMargin: Bool { sizeClass == .regular && !typeSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("\(flow.subject.name(model.state.profile)), \(min(flow.done + 1, flow.total)) of \(flow.total)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
                .onGeometryChange(for: Bool.self) { $0.size.width >= Paper.size.width * 0.75 + 48 + 330 } action: { wide = $0 }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if showInspector && !wide {
                        FeedbackInspector(flow: flow, onNext: next)
                            .frame(maxWidth: .infinity)
                            .containerRelativeFrame(.vertical) { h, _ in h * 0.42 }
                            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22))
                            .shadow(color: .black.opacity(0.12), radius: 12, y: -2)
                            .transition(.move(edge: .bottom))
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: showInspector)
        }
        .task {
            flow.start(model)
            if Launch.autoCheck, flow.canCheck {
                await flow.check(model, placeNotes: notesInMargin)
                showInspector = flow.grade != nil
                if Launch.autoPick, let g = flow.grade, let i = g.lines.firstIndex(where: \.isUnsure) {
                    try? await Task.sleep(for: .seconds(1))
                    await flow.pick(i, g.lines[i].alternatives[0], model: model)
                }
            }
        }
        .onChange(of: model.state.queue.count) { if flow.exercise == nil && !flow.finished { flow.load(model) } }
        .onKeyPress(.escape) { dismiss(); return .handled }
    }

    @ViewBuilder private var content: some View {
        if flow.finished {
            ContentUnavailableView {
                Label("Session Done", systemImage: "checkmark.circle")
            } description: {
                Text(flow.answered == 1 ? "1 answer counted toward your skills." : "\(flow.answered) answers counted toward your skills.")
            } actions: {
                Button("Done") { dismiss() }.buttonStyle(.borderedProminent).controlSize(.large)
            }
        } else if let exercise = flow.exercise {
            @Bindable var flow = flow
            HStack(spacing: 0) {
                PaperScroller {
                    PaperView(exercise: exercise, drawing: $flow.drawing, choice: $flow.choice, controller: controller,
                              allowFinger: allowFinger, locked: flow.grade != nil, notes: flow.notes, revealed: flow.revealed,
                              picks: flow.picks) { line, text in
                        Task { await flow.pick(line, text, model: model) }
                    }
                }
                if showInspector && wide {
                    Divider()
                    FeedbackInspector(flow: flow, onNext: next)
                        .frame(width: 330)
                        .transition(.move(edge: .trailing))
                }
            }
            .animation(.easeInOut(duration: 0.3), value: showInspector)
        } else {
            VStack(spacing: 12) {
                ProgressView()
                Text(model.isRefilling ? "Writing exercises for you." : "Nothing is scheduled right now.")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.desk)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("End Session", systemImage: "xmark") { dismiss() }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Nudge", systemImage: "lightbulb") { showNudge = true; flow.helpUsed = true }
                .disabled(flow.exercise?.hint.isEmpty ?? true)
                .keyboardShortcut("h", modifiers: .command)
                .popover(isPresented: $showNudge) {
                    Text(flow.exercise?.hint ?? "").padding().frame(maxWidth: 320).presentationCompactAdaptation(.popover)
                }
            Button("Undo", systemImage: "arrow.uturn.backward") { controller.undo() }
                .disabled(flow.grade != nil || flow.drawing.strokes.isEmpty)
            Button("Clear", systemImage: "trash") { flow.drawing = PKDrawing() }
                .disabled(flow.grade != nil || flow.drawing.strokes.isEmpty)
                .keyboardShortcut(.delete, modifiers: .command)
            Button("Feedback", systemImage: "sidebar.trailing") { showInspector.toggle() }
                .disabled(flow.grade == nil)
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                Task {
                    await flow.check(model, placeNotes: notesInMargin)
                    if flow.grade != nil { showInspector = true }
                }
            } label: {
                if flow.checking { ProgressView() } else { Text("Check") }
            }
            .buttonStyle(.glassProminent)
            .disabled(!flow.canCheck)
            .keyboardShortcut(.return, modifiers: .command)
        }
    }

    private func next() {
        showInspector = false
        flow.next(model)
    }
}

/// Feedback on the trailing edge: reading, then any reading to confirm, then the verdict.
struct FeedbackInspector: View {
    @Environment(AppModel.self) private var model
    let flow: SessionFlow
    var onNext: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let grade = flow.grade, let exercise = flow.exercise {
                    reading(grade)
                    if grade.isPending {
                        confirmCard(grade)
                    } else {
                        verdict(grade, exercise)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let grade = flow.grade, !grade.isPending {
                actions(grade)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .background(.bar)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    @ViewBuilder private func reading(_ grade: Grade) -> some View {
        if !grade.lines.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Reading Your Work").font(.title3.weight(.semibold))
                if flow.listedReadings.isEmpty {
                    Text("Notes appear in the margin line by line.").font(.subheadline)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(flow.listedReadings.enumerated()), id: \.offset) { i, r in
                            NoteView(note: MarginNote(id: i, y: 0, reading: r), pick: flow.picks[i]) { line, text in
                                Task { await flow.pick(line, text, model: model) }
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
                }
            }
        }
    }

    private func confirmCard(_ grade: Grade) -> some View {
        let unsure = grade.lines.filter(\.isUnsure)
        let first = unsure.first
        return VStack(alignment: .leading, spacing: 8) {
            Text(unsure.count == 1 ? "One Reading to Confirm" : "\(unsure.count) Readings to Confirm")
                .font(.title3.weight(.semibold))
            Group {
                if let first, unsure.count == 1 {
                    Text("Is this line \(first.text) or \(first.alternatives.joined(separator: " or "))? Pick on the paper. Nothing is graded until you confirm.")
                } else {
                    Text("Pick the right reading for each marked line. Nothing is graded until you confirm.")
                }
            }
            .font(.subheadline)
        }
    }

    @ViewBuilder private func verdict(_ grade: Grade, _ exercise: Exercise) -> some View {
        let (title, subtitle) = Self.headline(grade)
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: grade.verdict == .correct ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(grade.verdict == .correct ? Color.green : Color.orange)
            }
            .font(.title.weight(.semibold))
            Text(subtitle).font(.subheadline)
            Text(grade.feedback)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
        }

        if grade.verdict != .correct {
            help(grade, exercise)
        }

        if let tag = grade.errorTags.first, grade.verdict != .correct {
            let n = model.recentCount(of: tag, subject: exercise.subject) + 1
            if n >= 3 {
                Text("Seen \(n) times this month. The next exercises practise it.").font(.subheadline)
            }
        }

    }

    private func actions(_ grade: Grade) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if grade.verdict != .correct {
                    Button("Fix on Page") { flow.fixOnPage() }.buttonStyle(.bordered)
                }
                Button("Next", action: onNext)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.rightArrow, modifiers: .command)
            }
            .controlSize(.large)
            if !grade.lines.isEmpty {
                Button("That's Not What I Wrote") { flow.misread() }
                    .font(.subheadline)
                    .tint(Color.noteInk)
            }
        }
    }

    @ViewBuilder private func help(_ grade: Grade, _ exercise: Exercise) -> some View {
        let math = exercise.subject == .math
        let fix = grade.stepIssues.first?.fix ?? exercise.solutionSteps.first ?? ""
        VStack(alignment: .leading, spacing: 10) {
            if !fix.isEmpty {
                if flow.showStep {
                    reveal(math ? "Next Step" : "The Fix", fix)
                } else {
                    Button(math ? "Show Next Step" : "Show the Fix") { flow.showStep = true; flow.helpUsed = true }
                        .buttonStyle(.bordered)
                }
            }
            if flow.showSolution {
                reveal(math ? "Worked Solution" : "A Natural Version",
                       math ? (exercise.solutionSteps + [exercise.referenceAnswer]).joined(separator: "\n") : exercise.referenceAnswer)
            } else {
                Button(math ? "Show Worked Solution" : "Show a Natural Version") { flow.showSolution = true; flow.helpUsed = true }
                    .buttonStyle(.bordered)
            }
            Text("Help counts a little less toward learned.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func reveal(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(text)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
    }

    /// The verdict in two or three words, then one line on what it means.
    static func headline(_ g: Grade) -> (String, String) {
        switch g.verdict {
        case .correct: ("Correct", "Every line checks out.")
        case .partial: g.stepIssues.count <= 1 ? ("One Slip", "Right method, partial credit.") : ("Almost", "Some lines need another look.")
        case .incorrect: ("Not Yet", "Have another look at the first marked line.")
        }
    }
}
