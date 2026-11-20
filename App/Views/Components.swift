import SwiftUI
import TutorCore

extension Color {
    static let noteInk = Color("NoteInk")
    static let retained = Color("Retained")
    static let paper = Color("Paper")
    static let paperRule = Color("PaperRule")
    static let desk = Color(uiColor: .systemGray5)
}

extension Subject {
    var symbol: String { self == .language ? "book.fill" : "function" }
    var color: Color { self == .language ? .pink : .teal }
    /// The sidebar and headers name the language itself ("English"), not "Language".
    func name(_ profile: Profile) -> String { self == .language ? profile.targetLanguage : "Math" }
}

/// Subject identity: a coloured tile with the subject's symbol, never colour alone.
struct SubjectTile: View {
    let subject: Subject
    var size: CGFloat = 30
    var body: some View {
        Image(systemName: subject.symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(subject.color, in: .rect(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}

extension SkillState.Status {
    var title: String {
        switch self {
        case .notStarted: "Not Started"
        case .learning: "Learning"
        case .learned: "Learned"
        case .retained: "Retained"
        case .needsReview: "Needs Review"
        }
    }
    var symbol: String {
        switch self {
        case .notStarted: "circle"
        case .learning: "circle.lefthalf.filled"
        case .learned: "checkmark.circle.fill"
        case .retained: "checkmark.seal.fill"
        case .needsReview: "arrow.clockwise.circle.fill"
        }
    }
    var color: Color {
        switch self {
        case .notStarted: .secondary
        case .learning, .learned: .indigo
        case .retained: .retained
        case .needsReview: .orange
        }
    }
}

struct StatusLabel: View {
    let status: SkillState.Status
    var body: some View {
        Label {
            Text(status.title)
        } icon: {
            Image(systemName: status.symbol).foregroundStyle(status.color)
        }
    }
}

/// An inset group outside a List: the ground for two-column layouts.
struct InsetGroup<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title).font(.title3.weight(.semibold)).padding(.horizontal, 6)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) { content }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
        }
    }
}

/// One row inside an InsetGroup, with a separator above every row but the first.
struct GroupRow<Content: View>: View {
    var first = false
    var inset: CGFloat = 18
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) {
            if !first { Divider().padding(.leading, inset) }
            content
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
        }
    }
}

/// Main column plus a side column at regular width; one column when space is short.
struct TwoColumns<Main: View, Side: View>: View {
    var sideWidth: CGFloat = 320
    @ViewBuilder var main: Main
    @ViewBuilder var side: Side
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            Group {
                if sizeClass == .regular && !typeSize.isAccessibilitySize {
                    HStack(alignment: .top, spacing: 28) {
                        VStack(alignment: .leading, spacing: 28) { main }.frame(maxWidth: .infinity)
                        VStack(alignment: .leading, spacing: 28) { side }.frame(width: sideWidth)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 28) { main; side }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

enum Pace {
    /// "On track", "About 3 weeks behind", "Ahead" from the pacing report.
    static func text(_ r: PacingReport, goal: Goal?, now: Date = .now) -> String {
        switch r.status {
        case .notStarted: return "Not started"
        case .onTrack: return "On track"
        case .ahead: return "Ahead"
        case .behind:
            guard let goal else { return "Behind" }
            let span = goal.targetDate.timeIntervalSince(goal.startDate) / 86_400
            let days = max(0, (r.timeUsed - r.masteredShare) * span)
            let weeks = Int((days / 7).rounded())
            if weeks <= 1 { return days < 4 ? "A few days behind" : "About a week behind" }
            return "About \(weeks) weeks behind"
        }
    }

    static func symbol(_ r: PacingReport) -> (String, Color) {
        r.status == .behind ? ("clock.fill", .orange) : ("checkmark.circle", .primary)
    }
}

enum Day {
    /// "15 March"
    static func short(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide)) }
    /// "15 March 2027"
    static func long(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide).year()) }
}
