import SwiftUI
import TutorCore

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var session: SessionRequest? = Launch.session

    var body: some View {
        let sessions = Subject.allCases.compactMap { model.session($0) }
        Group {
            if sessions.isEmpty {
                ContentUnavailableView("Nothing to Practise Yet", systemImage: "books.vertical",
                                       description: Text("Add material in Library, then set a goal in Plans."))
            } else {
                TwoColumns(sideWidth: 300) {
                    sessionGroup(sessions)
                    goalsGroup
                } side: {
                    WeekGroup(rhythm: Rhythm.report(state: model.state))
                    upNextGroup
                }
            }
        }
        .navigationTitle("Today")
        .navigationSubtitle(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .busyStatus()
        .fullScreenCover(item: $session) { request in
            SessionView(subjects: request.subjects)
        }
    }

    private func sessionGroup(_ sessions: [AppModel.SubjectSession]) -> some View {
        InsetGroup(title: "Session, about \(sessions.map(\.minutes).reduce(0, +)) min") {
            ForEach(Array(sessions.enumerated()), id: \.element.subject) { i, s in
                GroupRow(first: i == 0, inset: 62) {
                    HStack(spacing: 14) {
                        SubjectTile(subject: s.subject)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.subject.name(model.state.profile))
                            Text(detail(s)).font(.subheadline).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Text("\(s.minutes) min").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            GroupRow(inset: 18) {
                HStack(spacing: 12) {
                    Button("Start Session") { session = SessionRequest(subjects: sessions.map(\.subject)) }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    Menu("One Subject") {
                        ForEach(sessions, id: \.subject) { s in
                            Button(s.subject.name(model.state.profile), systemImage: s.subject.symbol) {
                                session = SessionRequest(subjects: [s.subject])
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
            }
        }
    }

    private func detail(_ s: AppModel.SubjectSession) -> String {
        let reviews = s.reviews == 0 ? nil : s.reviews == 1 ? "1 review" : "\(s.reviews) reviews"
        switch (reviews, s.nextSkill) {
        case let (r?, n?): return "\(r), then \(n.lowercasedFirst)"
        case let (r?, nil): return r
        case let (nil, n?): return n
        default: return "Mixed practice"
        }
    }

    private var goalsGroup: some View {
        InsetGroup(title: "Goals") {
            let goals = Subject.allCases.compactMap { s in model.state.goals[s].map { (s, $0) } }
            if goals.isEmpty {
                GroupRow(first: true) { Text("Set a goal in Plans to see your pace here.") }
            }
            ForEach(Array(goals.enumerated()), id: \.element.0) { i, pair in
                let (subject, goal) = pair
                let r = Pacing.report(subject: subject, state: model.state)
                let (symbol, color) = Pace.symbol(r)
                GroupRow(first: i == 0, inset: 62) {
                    HStack(alignment: .top, spacing: 14) {
                        SubjectTile(subject: subject)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(goal.statement) by \(Day.short(goal.targetDate))").font(.body.weight(.semibold))
                            Label {
                                Text(Pace.text(r, goal: goal))
                            } icon: {
                                Image(systemName: symbol).foregroundStyle(color)
                            }
                            Text("\(r.mastered) of \(r.total) skills learned, \(Int(r.timeUsed * 100))% of the time used")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var upNextGroup: some View {
        let items: [(Subject, Skill)] = Subject.allCases.flatMap { subject in
            Scheduler.next(subject: subject, state: model.state, limit: 6)
                .filter { $0.reason == .learn }
                .dropFirst()
                .prefix(2)
                .compactMap { item in model.state.skills[item.key].map { (subject, $0) } }
        }
        return InsetGroup(title: "Up Next") {
            if items.isEmpty {
                GroupRow(first: true) { Text("Nothing new is lined up.").foregroundStyle(.secondary) }
            }
            ForEach(Array(items.enumerated()), id: \.element.1.key) { i, pair in
                GroupRow(first: i == 0, inset: 58) {
                    HStack(spacing: 14) {
                        SubjectTile(subject: pair.0, size: 26)
                        Text(pair.1.title)
                    }
                }
            }
        }
    }
}

struct SessionRequest: Identifiable {
    let id = UUID()
    var subjects: [Subject]
}

/// The week strip: practice days, rest days and the run so far.
struct WeekGroup: View {
    let rhythm: Rhythm

    var body: some View {
        InsetGroup(title: "This Week") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 0) {
                    ForEach(rhythm.week, id: \.date) { day in
                        VStack(spacing: 6) {
                            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                .font(.footnote).foregroundStyle(.secondary)
                            mark(day.mark)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(day.date.formatted(.dateTime.weekday(.wide))), \(label(day.mark))")
                    }
                }
                Text(summary).font(.subheadline)
            }
            .padding(18)
        }
    }

    @ViewBuilder private func mark(_ m: Rhythm.Mark) -> some View {
        let size: CGFloat = 30
        switch m {
        case .practised:
            Image(systemName: "checkmark.circle.fill").font(.system(size: size - 2)).foregroundStyle(.indigo)
                .frame(width: size, height: size)
        case .rest:
            Circle().strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [3, 3])).foregroundStyle(.secondary)
                .frame(width: size, height: size)
        case .today:
            Circle().strokeBorder(.indigo, lineWidth: 2).frame(width: size, height: size)
        case .missed, .upcoming, .none:
            Circle().fill(Color(uiColor: .tertiarySystemFill)).frame(width: size, height: size)
        }
    }

    private func label(_ m: Rhythm.Mark) -> String {
        switch m {
        case .practised: "practised"
        case .rest: "rest day"
        case .today: "today"
        case .missed: "no practice"
        case .upcoming, .none: ""
        }
    }

    private var summary: String {
        let run = rhythm.streak == 0 ? "No practice yet this run." : rhythm.streak == 1 ? "1 day so far." : "\(rhythm.streak) days in a row."
        let rest = switch rhythm.restDaysLeft {
        case 0: "No rest days left this week."
        case 1: "One rest day left this week."
        default: "\(rhythm.restDaysLeft) rest days left this week."
        }
        return "\(run) \(rest)"
    }
}

extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
