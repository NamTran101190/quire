import SwiftUI
import TutorCore

enum AppTab: Hashable {
    case today, path, library, progress, settings
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = Launch.tab ?? .today
    @State private var checkSubject: Subject?

    var body: some View {
        @Bindable var model = model
        TabView(selection: $tab) {
            Tab("Today", systemImage: "sun.max", value: AppTab.today) {
                NavigationStack { TodayView() }
            }
            Tab("Path", systemImage: "point.topleft.down.to.point.bottomright.curvepath", value: AppTab.path) {
                NavigationStack { PathView(subject: model.subject).subjectSwitcher() }
            }
            Tab("Library", systemImage: "books.vertical", value: AppTab.library) {
                NavigationStack { LibraryView(subject: model.subject).subjectSwitcher() }
            }
            Tab("Progress", systemImage: "chart.bar.xaxis", value: AppTab.progress) {
                NavigationStack { ProgressScreen() }
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                NavigationStack { SettingsView() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .sheet(item: $model.pendingImport) { pending in
            ReviewSkillsSheet(pending: pending)
        }
        .alert("Check What You Know?", isPresented: Binding(get: { model.offerCheck != nil && model.pendingImport == nil },
                                                           set: { if !$0 { model.offerCheck = nil } })) {
            Button("Start Check") { checkSubject = model.offerCheck; model.offerCheck = nil }
            Button("Not Now", role: .cancel) { model.offerCheck = nil }
        } message: {
            Text("About 8 questions, no marks. Skills you already know move ahead in your plan.")
        }
        .fullScreenCover(item: $checkSubject) { subject in
            QuickCheckView(subject: subject)
        }
        .alert("Something Went Wrong", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: {
            Text(model.error ?? "")
        }
    }
}

/// The Dutch | Math switcher in the top-left corner. It picks which subject Path and Library show,
/// kept apart from the tabs, which move between screens.
struct SubjectSwitcher: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        @Bindable var model = model
        content.toolbar {
            ToolbarItem(placement: .topBarLeading) {
                // Styled like the tab bar beside it: plain labels, the chosen one tinted on a soft pill.
                HStack(spacing: 2) {
                    ForEach(Subject.allCases) { s in
                        let on = model.subject == s
                        Button { model.subject = s } label: {
                            Text(s.name(model.state.profile))
                                .foregroundStyle(on ? Color.accentColor : .primary)
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 14).frame(height: 36)
                                .background(on ? Color(uiColor: .tertiarySystemFill) : .clear, in: .capsule)
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 4)
                .fixedSize()
            }
        }
    }
}

extension View {
    func subjectSwitcher() -> some View { modifier(SubjectSwitcher()) }
}

/// Shows work in progress in the toolbar, such as "Reading Algebra 1".
struct BusyStatus: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        content.toolbar {
            if let label = model.busy.last {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(label).font(.footnote)
                    }
                }
            }
        }
    }
}

extension View {
    func busyStatus() -> some View { modifier(BusyStatus()) }
}
