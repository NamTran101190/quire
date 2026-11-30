import SwiftUI
import TutorCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("allowFingerDrawing") private var allowFinger = false
    @State private var key = ""

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                SecureField("sk-ant-...", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save Key") { model.setAPIKey(key) }.disabled(key == model.apiKey)
            } header: {
                Text("Anthropic API Key")
            } footer: {
                Text("Stored in this iPad's keychain. Calls go straight from the iPad to the Claude API.")
            }

            Section {
                Picker("Answering", selection: $model.answerMode) {
                    VStack(alignment: .leading) {
                        Text("Write It, AI Checks")
                        Text("Handwriting with Apple Pencil, graded by Claude. Uses API credit.")
                    }.tag(AnswerSetting.ai)
                    VStack(alignment: .leading) {
                        Text("Multiple Choice, No AI")
                        Text("Pick from options, checked on the iPad. Works offline and costs nothing.")
                    }.tag(AnswerSetting.choice)
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Answering")
            } footer: {
                Text("Applies to practice, quizzes and exams. A skill passed only by multiple choice is marked, and asks to be written out once you switch back.")
            }

            if model.answerMode == .ai {
                Section {
                    Picker("Grader", selection: $model.graderModel) {
                        ForEach(GraderModel.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Toggle(isOn: $model.fallbackToChoice) {
                        VStack(alignment: .leading) {
                            Text("Switch to Multiple Choice When AI Fails")
                            Text("Out of credit, no connection, or the API is down").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    if model.aiUnavailable {
                        Button("AI Grading Failed: Try It Again") { model.retryAI() }
                    }
                } header: {
                    Text("AI Grading")
                } footer: {
                    Text(model.graderModel.note)
                }
            }

            Section("Languages") {
                LabeledContent("Feedback In") {
                    TextField("Your language", text: $model.state.profile.nativeLanguage).multilineTextAlignment(.trailing)
                }
                LabeledContent("Learning") {
                    TextField("Language you're learning", text: $model.state.profile.targetLanguage).multilineTextAlignment(.trailing)
                }
            }

            Section {
                ForEach(Subject.allCases) { s in
                    Stepper("\(s.name(model.state.profile)): \(model.state.profile.dailyMinutes[s] ?? 20) min a day",
                            value: Binding(get: { model.state.profile.dailyMinutes[s] ?? 20 },
                                           set: { model.state.profile.dailyMinutes[s] = $0 }),
                            in: 5...120, step: 5)
                }
                Stepper(model.state.profile.restDaysPerWeek == 1 ? "1 rest day a week" : "\(model.state.profile.restDaysPerWeek) rest days a week",
                        value: $model.state.profile.restDaysPerWeek, in: 0...3)
            } header: {
                Text("Daily Time")
            } footer: {
                Text("Rest days keep your run of practice days going. Nothing limits extra practice.")
            }

            Section {
                Picker("Writing Style", selection: $model.state.profile.writingStyle) {
                    ForEach(WritingStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Toggle("7 with a crossbar", isOn: $model.state.profile.lookAlikes.crossedSeven)
                Toggle("z with a bar through it", isOn: $model.state.profile.lookAlikes.crossedZ)
                Toggle("1 with a flag", isOn: $model.state.profile.lookAlikes.flaggedOne)
                Toggle("4 open at the top", isOn: $model.state.profile.lookAlikes.openFour)
                Toggle("x as two arcs, )(", isOn: $model.state.profile.lookAlikes.curvedX)
                Toggle("0 with a slash", isOn: $model.state.profile.lookAlikes.slashedZero)
            } header: {
                Text("Handwriting")
            } footer: {
                Text("The grader is told how you write these, so it reads them right. Turn on only the forms you actually use. The crossed 7 and z, the flagged 1, the open 4 and the curved x are the easiest to tell apart.")
            }

            Section {
                Toggle("Draw with Finger", isOn: $allowFinger)
            } footer: {
                Text("Off: only Apple Pencil writes, so your palm can rest on the screen.")
            }
        }
        .navigationTitle("Settings")
        .busyStatus()
        .onAppear { key = model.apiKey }
        .onChange(of: model.state.profile) { model.save() }
    }
}
