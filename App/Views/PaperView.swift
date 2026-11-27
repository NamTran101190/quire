import PencilKit
import SwiftUI
import TutorCore

/// The paper is a fixed coordinate space so ink and margin notes never collide.
enum Paper {
    static let size = CGSize(width: 820, height: 1100)
    /// The margin rule. Ink to its left is the answer; notes go to its right.
    static let rule: CGFloat = 532
    static let notesX: CGFloat = 546
    static let notesWidth: CGFloat = 256
    static var writingArea: CGRect { CGRect(x: 0, y: 0, width: rule, height: size.height) }
}

/// A reading placed beside its line of ink.
struct MarginNote: Identifiable, Equatable {
    var id: Int
    var y: CGFloat
    var reading: LineReading
}

struct PaperView: View {
    let exercise: Exercise
    @Binding var drawing: PKDrawing
    @Binding var choice: Int?
    var controller: CanvasController
    var allowFinger: Bool
    var locked = false
    var notes: [MarginNote] = []
    var revealed = 0
    var picks: [Int: String] = [:]
    var onPick: (Int, String) -> Void = { _, _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.paper
            PaperLines(grid: exercise.subject == .math)
            Rectangle().fill(Color.noteInk.opacity(0.35)).frame(width: 1, height: Paper.size.height)
                .offset(x: Paper.rule)
            if exercise.audio == nil { prompt }
            if exercise.mode == .handwriting {
                PencilCanvas(drawing: $drawing, allowFinger: allowFinger, controller: controller)
                    .allowsHitTesting(!locked)
            }
            // Above the canvas, so Listen Again and Slower get the taps instead of the ink.
            if exercise.audio != nil { prompt }
            ForEach(notes) { note in
                NoteView(note: note, pick: picks[note.id], onPick: onPick)
                    .frame(width: Paper.notesWidth, alignment: .leading)
                    .offset(x: Paper.notesX + (note.id < revealed || reduceMotion ? 0 : -8), y: note.y)
                    .opacity(note.id < revealed ? 1 : 0)
                    .animation(reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.3),
                               value: revealed)
            }
        }
        .frame(width: Paper.size.width, height: Paper.size.height, alignment: .topLeading)
        .clipShape(.rect(cornerRadius: 6))
        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
    }

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(exercise.prompt).font(.title2.weight(.semibold))
            if let clip = exercise.audio { DictationControls(clip: clip) }
            if exercise.mode == .multipleChoice {
                ForEach(exercise.choices.indices, id: \.self) { i in
                    Button { choice = i } label: {
                        HStack {
                            Text(exercise.choices[i]).foregroundStyle(.primary)
                            Spacer()
                            if choice == i { Image(systemName: "checkmark").foregroundStyle(Color.noteInk) }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        .background(choice == i ? Color.indigo.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(uiColor: .separator)))
                    }
                    .buttonStyle(.plain)
                    .disabled(locked)
                    .accessibilityAddTraits(choice == i ? .isSelected : [])
                }
            }
        }
        .frame(width: Paper.rule - 96, alignment: .leading)
        .padding(.leading, 48)
        .padding(.top, 44)
    }
}

/// Ruled lines every 64 pt for language, a faint grid for math.
struct PaperLines: View {
    var grid: Bool
    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let step: CGFloat = grid ? 32 : 64
            var y: CGFloat = grid ? step : 192
            while y < size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
            if grid {
                var x = step
                while x < Paper.rule { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
            }
            ctx.stroke(path, with: .color(.paperRule), lineWidth: grid ? 0.5 : 1)
        }
        .accessibilityHidden(true)
    }
}

/// One margin note: what was read, a short note, and for an unclear reading the choices.
struct NoteView: View {
    let note: MarginNote
    var pick: String?
    var onPick: (Int, String) -> Void

    var body: some View {
        let r = note.reading
        HStack(alignment: .top, spacing: 8) {
            Capsule().fill(r.slip ? Color.orange : Color.clear).frame(width: 4, height: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if r.isUnsure && pick == nil {
                    let parts = Self.differingParts(r.text, r.alternatives)
                    Text("Read: \(r.text), or is it \(parts.dropFirst().joined(separator: " or "))?")
                    HStack(spacing: 8) {
                        ForEach(Array(zip([r.text] + r.alternatives, parts)), id: \.0) { option, part in
                            Button(part) { onPick(note.id, option) }
                                .buttonStyle(.bordered)
                                .tint(.indigo)
                                .frame(minWidth: 56, minHeight: 44)
                                .accessibilityLabel("Read it as \(option)")
                        }
                    }
                } else {
                    Text("Read: \(pick ?? r.text)")
                }
                if !r.note.isEmpty {
                    Text(r.note).fontWeight(r.slip ? .semibold : .regular)
                }
            }
            .font(.subheadline)
            .foregroundStyle(Color.noteInk)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Line \(note.id + 1). Read \(pick ?? r.text). \(r.note)")
    }

    /// The part of each reading that differs from the others: "x = 2" and "x = z" give "2" and "z".
    static func differingParts(_ text: String, _ alternatives: [String]) -> [String] {
        let all = [text] + alternatives
        let chars = all.map(Array.init)
        let shortest = chars.map(\.count).min() ?? 0
        var prefix = 0
        while prefix < shortest, chars.allSatisfy({ $0[prefix] == chars[0][prefix] }) { prefix += 1 }
        var suffix = 0
        while suffix < shortest - prefix, chars.allSatisfy({ $0[$0.count - 1 - suffix] == chars[0][chars[0].count - 1 - suffix] }) { suffix += 1 }
        let parts = chars.map { String($0[prefix..<($0.count - suffix)]).trimmingCharacters(in: .whitespaces) }
        return parts.contains(where: \.isEmpty) || parts.contains(where: { $0.count > 6 }) ? all : parts
    }
}

/// Scales the paper to the space it has and lets fingers scroll it.
struct PaperScroller<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        GeometryReader { geo in
            let scale = min(1.25, max(0.75, (geo.size.width - 48) / Paper.size.width))
            ScrollView([.vertical, .horizontal]) {
                content
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: Paper.size.width * scale, height: Paper.size.height * scale, alignment: .topLeading)
                    .padding(24)
                    .frame(minWidth: geo.size.width)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color.desk)
    }
}
