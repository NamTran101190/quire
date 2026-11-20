import SwiftUI
import TutorCore

/// The skills found in new material, for the learner to rename, merge or remove before they join the map.
struct ReviewSkillsSheet: View {
    @Environment(AppModel.self) private var model
    @State private var pending: PendingImport
    @State private var renaming: Skill?
    @State private var newTitle = ""

    init(pending: PendingImport) { _pending = State(initialValue: pending) }

    var body: some View {
        let review = pending.review
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pending.material.title).font(.headline)
                        Text("\(pending.material.subject.name(model.state.profile)). Found \(review.skills.count == 1 ? "1 skill" : "\(review.skills.count) skills").")
                            .font(.subheadline)
                    }
                }
                Section {
                    ForEach(review.skills) { skill in
                        row(skill)
                            .swipeActions(edge: .trailing) {
                                Button("Remove", systemImage: "trash", role: .destructive) { pending.review.remove(skill.key) }
                                Button("Rename", systemImage: "pencil") { renaming = skill; newTitle = skill.title }
                            }
                            .contextMenu {
                                Button("Rename", systemImage: "pencil") { renaming = skill; newTitle = skill.title }
                                Menu("Merge Into", systemImage: "arrow.triangle.merge") {
                                    ForEach(mergeTargets(for: skill), id: \.key) { target in
                                        Button(target.title) { pending.review.merge(skill.key, into: target.key) }
                                    }
                                }
                                Button("Remove", systemImage: "trash", role: .destructive) { pending.review.remove(skill.key) }
                            }
                    }
                } footer: {
                    Text("Swipe a skill to rename or remove it. Touch and hold to merge it with another. After you add them, Quire offers a quick check of what you already know (about 8 questions, no marks).")
                }
            }
            .navigationTitle("Review Skills")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) { model.cancelImport() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add Skills", systemImage: "checkmark", role: .confirm) { model.finishImport(pending) }
                        .disabled(review.skills.isEmpty)
                }
            }
            .alert("Rename Skill", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Title", text: $newTitle)
                Button("Rename") { if let r = renaming { pending.review.rename(r.key, to: newTitle) }; renaming = nil }
                Button("Cancel", role: .cancel) { renaming = nil }
            }
        }
        .interactiveDismissDisabled()
    }

    private func row(_ skill: Skill) -> some View {
        let needs = skill.prerequisites.compactMap { key in
            pending.review.skills.first { $0.key == key }?.title ?? model.state.skills[key]?.title
        }
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(skill.title)
                Spacer()
                if pending.review.isInMap(skill.key) {
                    Text("In your map").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if !needs.isEmpty {
                Text("Needs \(needs.map(\.lowercasedFirst).formatted(.list(type: .and))).")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    /// Other found skills, then skills already in the map for this subject.
    private func mergeTargets(for skill: Skill) -> [Skill] {
        let found = pending.review.skills.filter { $0.key != skill.key }
        let keys = Set(found.map(\.key))
        let map = model.state.skills(for: pending.material.subject).filter { $0.key != skill.key && !keys.contains($0.key) }
        return found + map
    }
}
