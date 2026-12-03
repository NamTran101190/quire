import Charts
import SwiftUI
import TutorCore

/// Progress only shows counts that grow: skills learned and retained, never an average score.
struct ProgressScreen: View {
    @Environment(AppModel.self) private var model
    @State private var subject: Subject = .language
    @State private var shown: String?
    @State private var revising: SessionRequest?

    var body: some View {
        let skills = model.state.skills(for: subject)
        Group {
            if skills.isEmpty {
                ContentUnavailableView("No Skills Yet", systemImage: "chart.bar.xaxis",
                                       description: Text("Add \(subject.name(model.state.profile)) material in Library to see your skill map."))
            } else {
                TwoColumns(sideWidth: 330) {
                    skillMap
                } side: {
                    chart(skills)
                    lastSession
                    MistakesGroup(subject: subject, skills: nil) { keys in
                        model.state.focus[subject] = keys
                        revising = SessionRequest(subjects: [subject])
                    }
                    mistakes
                }
            }
        }
        .fullScreenCover(item: $revising, onDismiss: { model.state.focus[subject] = nil }) { SessionView(subjects: $0.subjects) }
        .navigationTitle("Progress")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Picker("Subject", selection: $subject) {
                    ForEach(Subject.allCases) { Text($0.name(model.state.profile)).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
            }
        }
    }

    // MARK: Skill map

    private var chapters: [(String, [String])] {
        if let plan = model.state.plans[subject] {
            var seen = Set<String>()
            var out = plan.units.map { u in (u.title, u.skillKeys.filter { seen.insert($0).inserted }) }
            let rest = model.state.skills(for: subject).map(\.key).filter { !seen.contains($0) }
            if !rest.isEmpty { out.append(("Not in the plan", rest)) }
            return out.filter { !$0.1.isEmpty }
        }
        return [("All skills", model.state.skills(for: subject).map(\.key))]
    }

    private var skillMap: some View {
        InsetGroup(title: "Skill Map") {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(chapters, id: \.0) { chapter in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(chapter.0).font(.subheadline.weight(.semibold))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44, maximum: 44), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(chapter.1, id: \.self) { key in tile(key) }
                        }
                    }
                }
                legend
            }
            .padding(18)
        }
    }

    private func tile(_ key: String) -> some View {
        let status = model.state.state(key).status
        let title = model.state.skills[key]?.title ?? key
        return Button { shown = key } label: {
            Image(systemName: status.symbol)
                .font(.title3)
                .foregroundStyle(status.color)
                .frame(width: 44, height: 44)
                .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(status.title)")
        .popover(isPresented: Binding(get: { shown == key }, set: { if !$0 { shown = nil } })) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                StatusLabel(status: status).font(.subheadline)
            }
            .padding()
            .presentationCompactAdaptation(.popover)
        }
    }

    private var legend: some View {
        ViewThatFits {
            HStack(spacing: 14) { legendItems }
            VStack(alignment: .leading, spacing: 6) { legendItems }
        }
        .font(.footnote)
    }

    @ViewBuilder private var legendItems: some View {
        ForEach(SkillState.Status.allCases, id: \.self) { StatusLabel(status: $0) }
    }

    // MARK: Chart

    private struct Point: Identifiable {
        var day: Date
        var series: String
        var count: Int
        var id: String { "\(series)\(day.timeIntervalSince1970)" }
    }

    private func chart(_ skills: [Skill]) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let states = skills.map { model.state.state($0.key) }
        let points = (0...30).reversed().flatMap { back -> [Point] in
            let day = cal.date(byAdding: .day, value: -back, to: today)!
            let end = cal.date(byAdding: .day, value: 1, to: day)!
            return [Point(day: day, series: "Learned", count: states.filter { ($0.learnedAt ?? .distantFuture) < end }.count),
                    Point(day: day, series: "Retained", count: states.filter { ($0.retainedAt ?? .distantFuture) < end }.count)]
        }
        let learned = points.last { $0.series == "Learned" }?.count ?? 0
        let retained = points.last { $0.series == "Retained" }?.count ?? 0
        return InsetGroup(title: "Skills Over 30 Days") {
            VStack(alignment: .leading, spacing: 12) {
                Chart(points) { p in
                    LineMark(x: .value("Day", p.day), y: .value("Skills", p.count))
                        .foregroundStyle(by: .value("Series", p.series))
                        .lineStyle(StrokeStyle(lineWidth: 2.5, dash: p.series == "Retained" ? [5, 4] : []))
                        .interpolationMethod(.stepEnd)
                }
                .chartForegroundStyleScale(["Learned": Color.indigo, "Retained": Color.retained])
                .chartLegend(.hidden)
                .chartXAxis { AxisMarks(values: [today.addingTimeInterval(-30 * 86_400), today]) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
                .frame(height: 150)
                .accessibilityLabel("Skills learned and retained over the last 30 days")
                HStack(spacing: 16) {
                    Label("\(learned) learned", systemImage: "line.diagonal").foregroundStyle(.indigo)
                    Label("\(retained) retained, dashed", systemImage: "line.diagonal").foregroundStyle(Color.retained)
                }
                .font(.footnote)
            }
            .padding(18)
        }
    }

    // MARK: Last session

    @ViewBuilder private var lastSession: some View {
        let cal = Calendar.current
        let attempts = model.state.attempts.filter { $0.subject == subject }
        if let last = attempts.last {
            let day = attempts.filter { cal.isDate($0.at, inSameDayAs: last.at) }
            let keys = day.map(\.skillKey).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            InsetGroup(title: "Last Session") {
                ForEach(Array(keys.enumerated()), id: \.element) { i, key in
                    GroupRow(first: i == 0) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.state.skills[key]?.title ?? key)
                            Text(change(key, answers: day.filter { $0.skillKey == key }.count, on: last.at))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func change(_ key: String, answers: Int, on date: Date) -> String {
        let s = model.state.state(key)
        let cal = Calendar.current
        if let r = s.retainedAt, cal.isDate(r, inSameDayAs: date) { return "Now retained" }
        if let l = s.learnedAt, cal.isDate(l, inSameDayAs: date) { return "Now learned" }
        if s.needsReview { return "Needs review" }
        return "\(answers == 1 ? "1 answer" : "\(answers) answers"), \(s.status.title.lowercased())"
    }

    // MARK: Mistakes

    @ViewBuilder private var mistakes: some View {
        let counts = model.state.attempts.suffix(200).filter { $0.subject == subject }
            .flatMap(\.grade.errorTags)
            .reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(5)
        if !counts.isEmpty {
            InsetGroup(title: "Frequent Error Types") {
                ForEach(Array(counts.enumerated()), id: \.element.key) { i, item in
                    GroupRow(first: i == 0) {
                        LabeledContent(item.key.replacingOccurrences(of: "-", with: " ").capitalizedFirst,
                                       value: item.value == 1 ? "1 time" : "\(item.value) times")
                    }
                }
            }
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
