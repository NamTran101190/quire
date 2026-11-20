import PencilKit
import SwiftUI
import TutorCore

/// About eight questions with no marks. Each answer settles more than one skill.
struct QuickCheckView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("allowFingerDrawing") private var allowFinger = false
    let subject: Subject

    @State private var keys: [String] = []
    @State private var results: [String: Diagnostic.Result] = [:]
    @State private var key: String?
    @State private var exercise: Exercise?
    @State private var drawing = PKDrawing()
    @State private var choice: Int?
    @State private var checking = false
    @State private var finished = false
    private let controller = CanvasController()

    var body: some View {
        NavigationStack {
            Group {
                if finished {
                    let known = keys.filter { model.state.state($0).isReady }.count
                    ContentUnavailableView {
                        Label("Check Done", systemImage: "checkmark.circle")
                    } description: {
                        Text(known == 0 ? "Your plan starts from the first skill." : "\(known == 1 ? "1 skill looks" : "\(known) skills look") known already. Your plan moves past them.")
                    } actions: {
                        Button("Done") { dismiss() }.buttonStyle(.borderedProminent).controlSize(.large)
                    }
                } else if let exercise {
                    PaperScroller {
                        PaperView(exercise: exercise, drawing: $drawing, choice: $choice, controller: controller,
                                  allowFinger: allowFinger, locked: checking)
                    }
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Writing a question.").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.desk)
                }
            }
            .navigationTitle(finished ? "Quick Check" : "Quick Check, \(min(results.count + 1, Diagnostic.length)) of about \(Diagnostic.length)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("End Check", systemImage: "xmark") { finish(); dismiss() }
                }
                if !finished {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("I Don't Know") { record(.dontKnow) }.disabled(exercise == nil || checking)
                    }
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task { await check() }
                        } label: {
                            if checking { ProgressView() } else { Text("Check") }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(exercise == nil || checking || (exercise?.mode == .handwriting ? drawing.strokes.isEmpty : choice == nil))
                    }
                }
            }
        }
        .task {
            keys = model.state.skills(for: subject).map(\.key).filter { model.state.state($0).attempts == 0 }
            await advance()
        }
    }

    private func check() async {
        guard let exercise else { return }
        let answer: Tutor.Answer
        if exercise.mode == .multipleChoice, let choice { answer = .choice(choice) }
        else if let png = drawing.pngForGrading(in: Paper.writingArea) { answer = .handwriting(png: png) }
        else { return }
        checking = true
        let grade = await model.submit(exercise, answer: answer)
        checking = false
        guard let grade else { return }
        record(Diagnostic.Result(score: grade.score))
    }

    private func record(_ result: Diagnostic.Result) {
        guard let key else { return }
        results[key] = result
        Task { await advance() }
    }

    private func advance() async {
        exercise = nil; drawing = PKDrawing(); choice = nil
        key = Diagnostic.next(keys, state: model.state, results: results)
        guard let key else { finish(); finished = true; return }
        exercise = await model.diagnosticExercise(key)
        if exercise == nil { finish(); finished = true }
    }

    private func finish() {
        guard !results.isEmpty else { return }
        model.finishDiagnostic(results)
        if model.state.goals[subject] != nil { Task { await model.rebuildPlan(subject) } }
    }
}
