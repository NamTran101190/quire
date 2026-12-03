import SwiftUI
import TutorCore

/// A paper the learner is about to sit, for presenting the exam screen.
struct ExamSitting: Identifiable {
    let id = UUID()
    let paper: ExamPaper
}

struct ModuleRoute: Hashable {
    let course: String
    let module: Int
}

/// A subject's path: milestones (courses), then the chosen milestone's modules.
struct PathView: View {
    @Environment(AppModel.self) private var model
    let subject: Subject
    @State private var milestone: String?
    @State private var debugModule: ModuleRoute?
    @State private var sitting: ExamSitting?
    @State private var noPaper = false

    var body: some View {
        let state = model.state
        Group {
            if let path = LearningPath.current(subject, state: state) {
                pathBody(path, state)
            } else {
                ContentUnavailableView {
                    Label("No Course Yet", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                } description: {
                    Text("Copy a \(subject.name(state.profile)) course to the iPad, or plan from your own material.")
                } actions: {
                    NavigationLink("Open Schedule") { PlanView(subject: subject) }.buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle(subject.name(state.profile))
        .toolbar {
            let paths = LearningPath.available(subject, state: state)
            if paths.count > 1, let current = LearningPath.current(subject, state: state) {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ForEach(paths) { p in
                            Button { model.selectPath(p) } label: {
                                if p.id == current.id { Label(p.title, systemImage: "checkmark") } else { Text(p.title) }
                            }
                        }
                    } label: { Label("Path: \(current.title)", systemImage: "chevron.down") }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                NavigationLink { PlanView(subject: subject) } label: { Label("Schedule", systemImage: "calendar") }
            }
        }
        .navigationDestination(for: ModuleRoute.self) { ModuleView(route: $0) }
        .navigationDestination(item: $debugModule) { ModuleView(route: $0) }
        .fullScreenCover(item: $sitting) { ExamView(paper: $0.paper) }
        .alert("No Questions for This Yet", isPresented: $noPaper) { Button("OK") {} } message: {
            Text(model.usesChoice ? "Multiple-choice options for this part are not ready yet." : "This part has no exercises yet.")
        }
        .busyStatus()
        #if DEBUG
        .task(id: model.state.outlines.count) {  // `-exam quiz|module`: open the Up Next quiz, or the recommended module's exam
            guard sitting == nil, let kind = Launch.value("-exam"), ["quiz", "module"].contains(kind), let path = LearningPath.current(subject, state: model.state),
                  let next = Exams.recommended(path, state: model.state) else { return }
            sit(kind == "module" ? next : nextQuiz(next, model.state) ?? next)
        }
        .task(id: model.state.outlines.count) {  // `-module N [-course id]`: open module N (1-based)
            guard let n = Launch.value("-module").flatMap(Int.init), let course = Launch.value("-course")
                    ?? LearningPath.current(subject, state: model.state).flatMap({ Exams.recommended($0, state: model.state)?.course }),
                  model.state.outlines[course]?.modules.indices.contains(n - 1) == true else { return }
            debugModule = ModuleRoute(course: course, module: n - 1)
        }
        #endif
    }

    private func pathBody(_ path: LearningPath, _ state: TutorState) -> some View {
        let milestones = path.milestones(state)
        let next = Exams.recommended(path, state: state)
        let selected = milestones.first { $0.id == (milestone ?? next?.course) } ?? milestones[0]
        return TwoColumns(sideWidth: 300) {
            Text("\(milestones.count == 1 ? "1 milestone" : "\(milestones.count) milestones"). Pass a module's exam to mark it done. Any module can be started.")
                .padding(.horizontal, 6)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(Array(milestones.enumerated()), id: \.element.id) { i, m in
                        milestoneCard(i, m, milestones, selected: m.id == selected.id, state: state)
                    }
                }
            }
            let done = selected.modules.indices.filter { Exams.passed(ExamScope(course: selected.id, module: $0), state: state) }.count
            InsetGroup(title: "\(selected.title) Modules") {
                ForEach(Array(selected.modules.enumerated()), id: \.offset) { i, module in
                    GroupRow(first: i == 0, inset: 58) {
                        NavigationLink(value: ModuleRoute(course: selected.id, module: i)) {
                            moduleRow(i, module, selected, next: next, state: state)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Text("\(done) of \(selected.modules.count) passed").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 6)
        } side: {
            if let next, let quiz = nextQuiz(next, state) {
                InsetGroup(title: "Up Next") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Module \(next.module + 1), \(state.outlines[next.course]?.modules[next.module].title ?? "")")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(Exams.title(quiz, state: state)).font(.headline)
                        Button(quiz.isModuleExam ? "Take Exam" : "Take Quiz") { sit(quiz) }
                            .buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                    }
                    .padding(18)
                }
            }
            InsetGroup(title: "Know It Already?") {
                Text("Open any module and take its exam. Pass it and the module counts as done; its skills move to review.")
                    .font(.subheadline).padding(18)
            }
        }
    }

    private func milestoneCard(_ i: Int, _ m: CourseOutline, _ all: [CourseOutline], selected: Bool, state: TutorState) -> some View {
        let passed = m.modules.indices.filter { Exams.passed(ExamScope(course: m.id, module: $0), state: state) }.count
        let started = passed > 0 || m.modules.flatMap(\.skillKeys).contains { state.state($0).attempts > 0 }
        return Button { milestone = m.id } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text("MILESTONE \(i + 1)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                Text(m.title).font(.headline).multilineTextAlignment(.leading)
                Text(started || i == 0 ? "\(m.modules.count) modules. \(passed) passed" : "Recommended after \(all[i - 1].title)")
                    .font(.subheadline).foregroundStyle(.secondary)
                ProgressView(value: Double(passed), total: Double(max(1, m.modules.count))).tint(subject.color)
            }
            .frame(width: 250, alignment: .leading)
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func moduleRow(_ i: Int, _ module: CourseOutline.Module, _ course: CourseOutline, next: ExamScope?, state: TutorState) -> some View {
        let scope = ExamScope(course: course.id, module: i)
        let passed = Exams.passed(scope, state: state)
        let quizzes = module.sections.indices.filter { Exams.passed(ExamScope(course: course.id, module: i, section: $0), state: state) }.count
        let isNext = next == scope
        let best = Exams.best(scope, state: state)
        let detail: String = if let r = best {
            "\(module.sections.count) parts. Exam \(r.gradeText.lowercased())"
        } else if quizzes > 0 || isNext {
            "\(quizzes) of \(module.sections.count) quizzes passed"
        } else if i > 0 {
            "Recommended after \(course.modules[i - 1].title)"
        } else {
            "\(module.sections.count) parts"
        }
        return HStack(spacing: 12) {
            Text("\(i + 1)").font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(width: 30, height: 30)
                .background(passed ? Color.accentColor : isNext ? subject.color : Color(uiColor: .systemFill), in: .circle)
                .foregroundStyle(passed || isNext ? .white : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(module.title)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if let best { ResultBadge(result: best, short: true) } else if isNext { Text("Up Next").font(.subheadline) }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(.rect)
    }

    /// The first quiz not passed in a module, else its exam.
    private func nextQuiz(_ module: ExamScope, _ state: TutorState) -> ExamScope? {
        guard let m = state.outlines[module.course]?.modules[safe: module.module] else { return nil }
        for s in m.sections.indices {
            let q = ExamScope(course: module.course, module: module.module, section: s)
            if !Exams.passed(q, state: state) { return q }
        }
        return module
    }

    private func sit(_ scope: ExamScope) {
        if let paper = model.examPaper(scope) { sitting = ExamSitting(paper: paper) } else { noPaper = true }
    }
}

/// One module: its sections with their quizzes, and the module exam.
struct ModuleView: View {
    @Environment(AppModel.self) private var model
    let route: ModuleRoute
    @State private var sitting: ExamSitting?
    @State private var noPaper = false
    /// A focused session on this module's or one section's skills, apart from the plan.
    @State private var learning: SessionRequest?

    var body: some View {
        let state = model.state
        if let course = state.outlines[route.course], let module = course.modules[safe: route.module] {
            let exam = ExamScope(course: route.course, module: route.module)
            let quizzes = module.sections.indices.filter { Exams.passed(ExamScope(course: route.course, module: route.module, section: $0), state: state) }.count
            let size = examSize(course.subject)
            TwoColumns(sideWidth: 310) {
                Text("Module \(route.module + 1) of \(course.modules.count)").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 6)
                InsetGroup(title: course.subject == .language ? "Parts" : "Sections") {
                    ForEach(Array(module.sections.enumerated()), id: \.offset) { i, section in
                        GroupRow(first: i == 0) { sectionRow(i, section, state) }
                    }
                }
            } side: {
                InsetGroup(title: "Learn Now") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Lessons and practice on this module's \(module.skillKeys.count) skills, whatever the plan says. Your plan stays as it is.")
                            .font(.subheadline)
                        let missing = Scheduler.missingPrerequisites(of: module.skillKeys, state: state)
                        if !missing.isEmpty {
                            Label("Builds on \(missing.count) skill\(missing.count == 1 ? "" : "s") not learned yet: "
                                  + missing.prefix(3).compactMap { state.skills[$0]?.title }.joined(separator: "; ")
                                  + (missing.count > 3 ? "…" : ""), systemImage: "exclamationmark.triangle")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Button("Learn This Module") { learn(module.skillKeys, course.subject) }
                            .buttonStyle(.bordered).controlSize(.large).frame(maxWidth: .infinity)
                    }
                    .padding(18)
                }
                InsetGroup(title: course.subject == .language ? "Lesson Exam" : "Module Exam") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(size).font(.subheadline)
                        Label("\(quizzes) of \(module.sections.count) quizzes passed",
                              systemImage: quizzes == module.sections.count ? "checkmark.circle.fill" : "circle.dashed")
                            .font(.subheadline)
                        if let r = Exams.best(exam, state: state) { ResultBadge(result: r) }
                        if let last = Exams.last(exam, state: state), last.id != Exams.best(exam, state: state)?.id {
                            Text("Last try: \(last.gradeText)").font(.footnote).foregroundStyle(.secondary)
                        }
                        if let open = Exams.retakeDate(exam, state: state) {
                            Text("Retake opens \(open.formatted(.relative(presentation: .named))) with new questions.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Button(Exams.passed(exam, state: state) ? "Take Again" : "Take Exam Now") { sit(exam) }
                                .buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                            if quizzes < module.sections.count {
                                Text("Best after the quizzes; nothing stops you sooner.").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(18)
                }
                MistakesGroup(subject: course.subject, skills: module.skillKeys) { learn($0, course.subject) }
                InsetGroup(title: "When You Pass") {
                    Text("The module is marked done and Today moves on. Its skills keep coming back in daily review so they stick.")
                        .font(.subheadline).padding(18)
                }
            }
            .navigationTitle(module.title)
            .fullScreenCover(item: $sitting) { ExamView(paper: $0.paper) }
            .fullScreenCover(item: $learning, onDismiss: { model.state.focus[course.subject] = nil }) {
                SessionView(subjects: $0.subjects)
            }
            .alert("No Questions for This Yet", isPresented: $noPaper) { Button("OK") {} } message: {
                Text(model.usesChoice ? "Multiple-choice options for this part are not ready yet." : "This part has no exercises yet.")
            }
        } else {
            ContentUnavailableView("Module Not Found", systemImage: "questionmark.folder")
        }
    }

    private func examSize(_ subject: Subject) -> String {
        subject == .language
            ? "15 questions from all four parts and 2 from earlier lessons. Time limit 20 minutes. No hints, marks at the end. Pass with 80%."
            : "20 questions from every section and 4 from earlier modules. Time limit 40 minutes. No hints, marks at the end. Pass with 80%."
    }

    private func sectionRow(_ i: Int, _ section: CourseOutline.Section, _ state: TutorState) -> some View {
        let scope = ExamScope(course: route.course, module: route.module, section: i)
        let statuses = section.skillKeys.map { state.state($0).status }
        let learned = statuses.filter { $0 == .learned || $0 == .retained }.count
        let best = Exams.best(scope, state: state)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(section.title)
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        ForEach(Array(statuses.enumerated()), id: \.offset) { _, s in
                            Circle().fill(s.color.opacity(s == .notStarted ? 0.3 : 1)).frame(width: 8, height: 8)
                        }
                    }
                    .accessibilityHidden(true)
                    Text(learned == 0 && statuses.allSatisfy { $0 == .notStarted } ? "Not started" : "\(learned) of \(statuses.count) learned")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button("Learn") { learn(section.skillKeys, state.outlines[route.course]?.subject ?? .math) }.buttonStyle(.bordered)
            if let best { ResultBadge(result: best) }
            if best?.passed != true {
                if Exams.retakeDate(scope, state: state) != nil {
                    Text("Retake tomorrow").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Button(best == nil ? "Take Quiz" : "Retake Quiz") { sit(scope) }.buttonStyle(.bordered)
                }
            }
        }
    }

    private func learn(_ keys: [String], _ subject: Subject) {
        model.state.focus[subject] = keys
        learning = SessionRequest(subjects: [subject])
    }

    private func sit(_ scope: ExamScope) {
        if let paper = model.examPaper(scope) { sitting = ExamSitting(paper: paper) } else { noPaper = true }
    }
}
