import SwiftUI
import TutorCore

struct PlanView: View {
    @Environment(AppModel.self) private var model
    let subject: Subject

    @State private var editingGoal = false
    @State private var selected: CatchUp.Option?
    @State private var bigPicture: VideoClip?

    var body: some View {
        let state = model.state
        Group {
            if state.skills(for: subject).isEmpty {
                ContentUnavailableView("No Material Yet", systemImage: "books.vertical",
                                       description: Text("Add \(subject.name(state.profile)) material in Library first."))
            } else if let goal = state.goals[subject] {
                if let plan = state.plans[subject] {
                    planBody(goal, plan)
                } else {
                    ContentUnavailableView {
                        Label("No Plan Yet", systemImage: "map")
                    } actions: {
                        Button("Build Plan") { Task { await model.rebuildPlan(subject) } }
                            .buttonStyle(.borderedProminent).disabled(!model.busy.isEmpty)
                    }
                }
            } else {
                ContentUnavailableView {
                    Label("No Goal Yet", systemImage: "flag")
                } description: {
                    Text("Say what you want to reach and by when. The plan is built from your skills.")
                } actions: {
                    Button("Set Goal") { editingGoal = true }.buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle(subject.name(state.profile))
        .toolbar {
            if state.goals[subject] != nil {
                ToolbarItem(placement: .primaryAction) { Button("Edit Goal") { editingGoal = true } }
            }
        }
        .busyStatus()
        .sheet(isPresented: $editingGoal) { EditGoalSheet(subject: subject) }
        .sheet(item: $bigPicture) { clip in
            NavigationStack {
                VStack(alignment: .leading, spacing: 14) {
                    ClipPlayer(clip: clip, autoplay: true)
                    Text(clip.channel).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(24)
                .navigationTitle(clip.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done", systemImage: "checkmark") { bigPicture = nil } }
            }
        }
    }

    private func planBody(_ goal: Goal, _ plan: LearningPlan) -> some View {
        let now = Date.now
        let past = plan.units.filter { $0.endDate < now }
        let current = plan.units.filter { $0.startDate <= now && $0.endDate >= now }
        let later = plan.units.filter { $0.startDate > now }
        let minutes = model.state.profile.dailyMinutes[subject] ?? 20
        return TwoColumns(sideWidth: 320) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(goal.statement) by \(Day.long(goal.targetDate)). \(minutes) min a day.")
                if !plan.summary.isEmpty { Text(plan.summary).font(.subheadline).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 6)

            if !past.isEmpty {
                InsetGroup {
                    ForEach(Array(past.enumerated()), id: \.element.id) { i, unit in
                        GroupRow(first: i == 0) { unitRow(unit, dates: "\(Day.short(unit.startDate)) to \(Day.short(unit.endDate))") }
                    }
                }
            }
            ForEach(current) { unit in
                InsetGroup(title: unit.title) {
                    GroupRow(first: true) {
                        HStack {
                            Text("Now, until \(Day.short(unit.endDate))").font(.subheadline).foregroundStyle(.secondary)
                            Spacer()
                            if let clip = unit.intuition {
                                Button("Big Picture", systemImage: "play.rectangle") { bigPicture = clip }
                                    .font(.subheadline).tint(Color.noteInk)
                            }
                        }
                    }
                    ForEach(unit.skillKeys, id: \.self) { key in
                        GroupRow {
                            HStack {
                                Text(model.state.skills[key]?.title ?? key)
                                Spacer()
                                StatusLabel(status: model.state.state(key).status).font(.subheadline)
                            }
                        }
                    }
                }
            }
            if !later.isEmpty {
                InsetGroup(title: "Later") {
                    ForEach(Array(later.enumerated()), id: \.element.id) { i, unit in
                        GroupRow(first: i == 0) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(unit.title)
                                Text("\(unit.skillKeys.count) skills, \(Day.short(unit.startDate)) to \(Day.short(unit.endDate))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        } side: {
            paceGroup(goal)
            catchUpGroup(minutes)
        }
    }

    private func unitRow(_ unit: PlanUnit, dates: String) -> some View {
        let learned = unit.skillKeys.filter { model.state.state($0).learnedAt != nil }.count
        return VStack(alignment: .leading, spacing: 2) {
            Text(unit.title)
            Text(learned == unit.skillKeys.count ? "\(unit.skillKeys.count) skills, all learned. \(dates)"
                                                 : "\(learned) of \(unit.skillKeys.count) skills learned. \(dates)")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func paceGroup(_ goal: Goal) -> some View {
        let r = Pacing.report(subject: subject, state: model.state)
        let (symbol, color) = Pace.symbol(r)
        return InsetGroup(title: "Pace") {
            GroupRow(first: true) {
                Label { Text(Pace.text(r, goal: goal)).fontWeight(.semibold) } icon: { Image(systemName: symbol).foregroundStyle(color) }
            }
            GroupRow { LabeledContent("Skills learned", value: "\(r.mastered) of \(r.total)") }
            GroupRow { LabeledContent("Time used", value: "\(Int(r.timeUsed * 100))%") }
            if r.status == .behind || r.status == .ahead {
                GroupRow {
                    Text("At this pace, about \(Int(r.projected)) of \(r.total) skills by \(Day.short(goal.targetDate)).")
                        .font(.subheadline)
                }
            }
        }
    }

    @ViewBuilder private func catchUpGroup(_ minutes: Int) -> some View {
        let options = CatchUp.options(subject: subject, state: model.state)
        if !options.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                InsetGroup(title: "Catch Up") {
                    ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                        GroupRow(first: i == 0) {
                            Button { selected = option } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(title(option, minutes)).foregroundStyle(.primary)
                                        Text(detail(option, minutes)).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selected == option { Image(systemName: "checkmark").foregroundStyle(.indigo).fontWeight(.semibold) }
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected == option ? .isSelected : [])
                        }
                    }
                }
                Text("Proposed from your pace so far. Nothing changes until you update.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 6)
                Button {
                    if let selected { Task { await model.applyCatchUp(selected, subject: subject); self.selected = nil } }
                } label: {
                    Text("Update Plan").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(selected == nil || !model.busy.isEmpty)
            }
        }
    }

    private func title(_ o: CatchUp.Option, _ minutes: Int) -> String {
        switch o {
        case .moreMinutes(let m): "Add \(m - minutes) minutes a day"
        case .dropSkills(let keys): keys.count == 1 ? "Drop 1 optional skill" : "Drop \(keys.count) optional skills"
        case .moveDate(let d): "Move the date to \(Day.short(d))"
        }
    }

    private func detail(_ o: CatchUp.Option, _ minutes: Int) -> String {
        switch o {
        case .moreMinutes: "Keeps the date and every skill"
        case .dropSkills(let keys):
            "Keeps the date and \(minutes) min a day. " + keys.compactMap { model.state.skills[$0]?.title }.prefix(3).joined(separator: ", ")
                + (keys.count > 3 ? ", and more" : "")
        case .moveDate: "Keeps every skill and \(minutes) min a day"
        }
    }
}

struct EditGoalSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let subject: Subject

    @State private var statement = ""
    @State private var targetDate = Calendar.current.date(byAdding: .month, value: 3, to: .now)!
    @State private var minutes = 20

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("For example: IELTS Writing 6.5", text: $statement, axis: .vertical)
                } header: {
                    Text("Goal")
                }
                Section {
                    DatePicker("By", selection: $targetDate, in: Date.now..., displayedComponents: .date)
                    Stepper("\(minutes) min a day", value: $minutes, in: 5...120, step: 5)
                } footer: {
                    Text(CoursePlan.hasCourses(subject, state: model.state)
                         ? "Saving keeps your courses in path order and re-dates the units not started to your minutes a day."
                         : "Saving rebuilds the plan from your skills and progress.")
                }
            }
            .navigationTitle("Edit Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", role: .confirm) {
                        let (s, d, m) = (statement.trimmingCharacters(in: .whitespacesAndNewlines), targetDate, minutes)
                        dismiss()
                        Task { await model.setGoal(subject: subject, statement: s, targetDate: d, minutes: m) }
                    }
                    .disabled(statement.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let goal = model.state.goals[subject] { statement = goal.statement; targetDate = goal.targetDate }
                minutes = model.state.profile.dailyMinutes[subject] ?? 20
            }
        }
    }
}
