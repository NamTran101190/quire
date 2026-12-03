import SwiftUI
import TutorCore

/// "Passed, 7 of 8 (88%)" with a check, or "Failed, ..." with a cross.
struct ResultBadge: View {
    let result: ExamResult
    /// Only the verdict and percentage, for tight rows.
    var short = false

    var body: some View {
        let percent = Int((result.fraction * 100).rounded())
        Label(short ? "\(result.passed ? "Passed" : "Failed") \(percent)%" : result.gradeText,
              systemImage: result.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.subheadline)
            .foregroundStyle(result.passed ? Color.accentColor : .orange)
    }
}

/// Open mistakes on some skills, what to revise, and a way in to the full log.
struct MistakesGroup: View {
    @Environment(AppModel.self) private var model
    let subject: Subject
    /// Nil for every skill of the subject.
    let skills: [String]?
    let revise: ([String]) -> Void
    @State private var showingLog = false

    var body: some View {
        let log = Mistakes.log(subject, skills: skills, state: model.state)
        let open = log.filter { !$0.fixed }
        let toRevise = Mistakes.toRevise(subject, skills: skills, state: model.state)
        if !log.isEmpty {
            InsetGroup(title: "Mistakes") {
                VStack(alignment: .leading, spacing: 12) {
                    if open.isEmpty {
                        Label("All \(log.count) fixed: each skill was right twice in a row since.", systemImage: "checkmark.circle")
                            .font(.subheadline)
                    } else {
                        Text("\(open.count) open in \(toRevise.count) skill\(toRevise.count == 1 ? "" : "s"), \(log.count - open.count) fixed. Revise first:")
                            .font(.subheadline)
                        ForEach(toRevise.prefix(3), id: \.self) { key in
                            Label(model.state.skills[key]?.title ?? key, systemImage: "arrow.uturn.backward.circle")
                                .font(.subheadline)
                        }
                        Button("Revise These Skills") { revise(toRevise) }
                            .buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                    }
                    Button("See All Mistakes") { showingLog = true }.frame(maxWidth: .infinity)
                }
                .padding(18)
            }
            .sheet(isPresented: $showingLog) { MistakesSheet(log: log) }
        }
    }
}

/// Every mistake in a scope: the question, what the marker said, and whether it has been fixed.
struct MistakesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let log: [Mistake]

    var body: some View {
        NavigationStack {
            List {
                section("Open", log.filter { !$0.fixed })
                section("Fixed", log.filter(\.fixed))
            }
            .navigationTitle("Mistakes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    @ViewBuilder private func section(_ title: String, _ items: [Mistake]) -> some View {
        if !items.isEmpty {
            Section(title) {
                ForEach(items) { m in
                    let a = m.attempt
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.state.skills[a.skillKey]?.title ?? a.skillKey).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        Text(a.prompt).lineLimit(4)
                        if !a.grade.feedback.isEmpty { Text(a.grade.feedback).font(.subheadline).foregroundStyle(.secondary) }
                        if !a.grade.misconception.isEmpty {
                            Label(a.grade.misconception, systemImage: "lightbulb").font(.subheadline).foregroundStyle(.orange)
                        }
                        Text("\(Int((a.grade.score * 100).rounded()))% on \(a.at.formatted(date: .abbreviated, time: .omitted))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}
