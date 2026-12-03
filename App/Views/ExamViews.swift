import PencilKit
import SwiftUI
import TutorCore

/// A quiz or exam: every question on its own paper, no hints or marks until hand-in, a time limit
/// that hands the paper in at zero. Then the result.
struct ExamView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("allowFingerDrawing") private var allowFinger = false

    let paper: ExamPaper
    @State private var current = 0
    @State private var drawings: [UUID: PKDrawing] = [:]
    @State private var choices: [UUID: Int] = [:]
    @State private var flagged: Set<UUID> = []
    @State private var started = Date.now
    @State private var marking = false
    @State private var confirmHandIn = false
    @State private var confirmLeave = false
    @State private var failedMarks = 0
    @State private var grades: [UUID: Grade] = [:]
    @State private var result: ExamResult?
    private let controller = CanvasController()

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    ExamResultView(paper: paper, result: result, grades: grades) { dismiss() }
                } else {
                    sittingBody
                }
            }
        }
    }

    private var exercise: Exercise { paper.exercises[current] }

    private func answered(_ e: Exercise) -> Bool {
        e.mode == .multipleChoice ? choices[e.id] != nil : !(drawings[e.id]?.strokes.isEmpty ?? true)
    }

    private var sittingBody: some View {
        VStack(spacing: 0) {
            header
            PaperScroller {
                PaperView(exercise: exercise,
                          drawing: Binding(get: { drawings[exercise.id] ?? PKDrawing() }, set: { drawings[exercise.id] = $0 }),
                          choice: Binding(get: { choices[exercise.id] }, set: { choices[exercise.id] = $0 }),
                          controller: controller, allowFinger: allowFinger, locked: marking)
                    .id(exercise.id)
            }
        }
        .overlay {
            if marking {
                ProgressView("Marking \(paper.exercises.filter(answered).count) answers")
                    .padding(24).background(.regularMaterial, in: .rect(cornerRadius: 22))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert("Hand In?", isPresented: $confirmHandIn) {
            Button("Hand In") { Task { await handIn() } }
            Button("Keep Working", role: .cancel) {}
        } message: {
            let open = paper.exercises.filter { !answered($0) }.count
            Text(open == 0 ? "Marks come next. You can't change answers after this." :
                    "\(open) unanswered \(open == 1 ? "question scores" : "questions score") 0.")
        }
        .alert("Leave the Exam?", isPresented: $confirmLeave) {
            Button("Leave", role: .destructive) { dismiss() }
            Button("Stay", role: .cancel) {}
        } message: { Text("Your answers are not kept and nothing is recorded.") }
        .alert("Some Answers Couldn't Be Marked", isPresented: Binding(get: { failedMarks > 0 }, set: { if !$0 { failedMarks = 0 } })) {
            Button("Try Again") { Task { await handIn() } }
            Button("Hand In Anyway", role: .destructive) { record() }
        } message: {
            Text("\(failedMarks) answers need AI marking and it failed. Try again, or hand in and they score 0.")
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Button("Leave", systemImage: "xmark") { confirmLeave = true }.labelStyle(.iconOnly)
            VStack(alignment: .leading, spacing: 0) {
                Text(paper.title).font(.headline).lineLimit(1)
                Text("Question \(current + 1) of \(paper.exercises.count)").font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(minWidth: 200, alignment: .leading)
            HStack(spacing: 4) {
                ForEach(Array(paper.exercises.enumerated()), id: \.element.id) { i, e in
                    Button { current = i } label: {
                        Capsule().fill(i == current ? Color.accentColor : flagged.contains(e.id) ? .orange
                                       : answered(e) ? Color.accentColor.opacity(0.35) : Color(uiColor: .systemFill))
                            .frame(height: 6).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Question \(i + 1)\(answered(e) ? ", answered" : "")\(flagged.contains(e.id) ? ", flagged" : "")")
                }
            }
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let left = max(0, paper.timeLimit - ctx.date.timeIntervalSince(started))
                Label(clock(Int(left)), systemImage: "timer")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(left <= min(300, paper.timeLimit * 0.2) ? .orange : .primary)
                    .accessibilityLabel("\(Int(left / 60)) minutes left")
                    .onChange(of: left <= 0) { _, over in if over && result == nil && !marking { Task { await handIn() } } }
            }
            Button(flagged.contains(exercise.id) ? "Unflag" : "Flag", systemImage: flagged.contains(exercise.id) ? "flag.fill" : "flag") {
                if flagged.contains(exercise.id) { flagged.remove(exercise.id) } else { flagged.insert(exercise.id) }
            }
            .labelStyle(.iconOnly)
            ControlGroup {
                Button("Previous Question", systemImage: "chevron.left") { current -= 1 }.disabled(current == 0)
                Button("Next Question", systemImage: "chevron.right") { current += 1 }.disabled(current == paper.exercises.count - 1)
            }
            .fixedSize()
            Button("Hand In") { confirmHandIn = true }.buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
        .disabled(marking)
    }

    private func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }

    private func handIn() async {
        marking = true
        defer { marking = false }
        var answers: [UUID: Tutor.Answer] = [:]
        for e in paper.exercises where grades[e.id] == nil {
            if e.mode == .multipleChoice, let c = choices[e.id] { answers[e.id] = .choice(c) }
            else if let d = drawings[e.id], let png = d.pngForGrading(in: Paper.writingArea) { answers[e.id] = .handwriting(png: png) }
        }
        let new = await model.gradeExam(paper, answers: answers)
        grades.merge(new) { a, _ in a }
        let failed = answers.keys.filter { grades[$0] == nil }.count
        if failed > 0 { failedMarks = failed } else { record() }
    }

    private func record() {
        result = model.finishExam(paper, grades: grades, seconds: Date.now.timeIntervalSince(started))
    }
}

/// Marks after hand-in: by section, the questions that lost marks, and what happens next.
struct ExamResultView: View {
    @Environment(AppModel.self) private var model
    let paper: ExamPaper
    let result: ExamResult
    let grades: [UUID: Grade]
    let done: () -> Void
    @State private var revising: SessionRequest?

    var body: some View {
        let needed = Int((paper.passMark * Double(result.total)).rounded(.up))
        TwoColumns(sideWidth: 360) {
            HStack(spacing: 18) {
                Image(systemName: result.passed ? "checkmark.seal.fill" : "arrow.clockwise.circle.fill")
                    .font(.system(size: 60)).foregroundStyle(result.passed ? Color.accentColor : .orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(paper.title).font(.subheadline).foregroundStyle(.secondary)
                    Text(result.gradeText).font(.largeTitle.bold())
                    Text(result.passed ? "The pass mark was \(needed). \(nextLine)" : "The pass mark was \(needed). The retake opens tomorrow with new questions.")
                }
            }
            .padding(.top, 24)
            InsetGroup(title: paper.scope.isModuleExam ? "By Section" : "By Skill") {
                ForEach(Array(breakdown.enumerated()), id: \.offset) { i, row in
                    GroupRow(first: i == 0) {
                        HStack {
                            Text(row.title)
                            Spacer()
                            Text("\(row.right) of \(row.total)").font(.subheadline).foregroundStyle(.secondary)
                            ProgressView(value: Double(row.right), total: Double(max(1, row.total)))
                                .frame(width: 140).tint(row.right == row.total ? Color.accentColor : .orange)
                        }
                    }
                }
            }
        } side: {
            let missed = paper.exercises.filter { (grades[$0.id]?.score ?? 0) < 1 }
            if !missed.isEmpty {
                InsetGroup(title: missed.count == 1 ? "1 to Look At" : "\(missed.count) to Look At") {
                    ForEach(Array(missed.prefix(8).enumerated()), id: \.element.id) { i, e in
                        GroupRow(first: i == 0) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.prompt).lineLimit(2)
                                Text(grades[e.id]?.feedback ?? "Not answered").font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                            }
                        }
                    }
                }
                Text("They are kept in the module's mistake log. These skills also come back in your next practice.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 18)
                Button("Revise These Now") {
                    let subject = model.state.outlines[paper.scope.course]?.subject ?? .math
                    model.state.focus[subject] = result.weakSkills
                    revising = SessionRequest(subjects: [subject])
                }
                .buttonStyle(.bordered).controlSize(.large).frame(maxWidth: .infinity)
            }
            Button("Done", action: done).buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
        }
        .fullScreenCover(item: $revising, onDismiss: { model.state.focus = [:] }) { SessionView(subjects: $0.subjects) }
        .navigationTitle("Result")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var nextLine: String {
        guard paper.scope.isModuleExam else { return "Quiz passed." }
        let modules = model.state.outlines[paper.scope.course]?.modules ?? []
        if let next = modules[safe: paper.scope.module + 1] { return "Today moves on to \(next.title)." }
        return "That completes this milestone."
    }

    private var breakdown: [(title: String, right: Int, total: Int)] {
        let state = model.state
        let module = state.outlines[paper.scope.course]?.modules[safe: paper.scope.module]
        func group(_ e: Exercise) -> String {
            if paper.scope.isModuleExam {
                return module?.sections.first { $0.skillKeys.contains(e.skillKey) }?.title ?? "Earlier modules"
            }
            return state.skills[e.skillKey]?.title ?? e.skillKey
        }
        var order: [String] = []
        var tally: [String: (Int, Int)] = [:]
        for e in paper.exercises {
            let g = group(e)
            if tally[g] == nil { order.append(g) }
            let right = (grades[e.id]?.score ?? 0) >= 0.8 ? 1 : 0
            tally[g] = ((tally[g]?.0 ?? 0) + right, (tally[g]?.1 ?? 0) + 1)
        }
        return order.map { ($0, tally[$0]!.0, tally[$0]!.1) }
    }
}
