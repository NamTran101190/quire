import AVFoundation
import SwiftUI
import TutorCore

/// Plays one stretch of a course audio file, from `clip.start` to `clip.end`.
@MainActor @Observable
final class ClipAudio {
    let clip: AudioClip
    private let url: URL
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private(set) var playing = false
    /// Seconds played since the clip's start.
    private(set) var elapsed: Double = 0
    var slow = false { didSet { player?.rate = slow ? 0.75 : 1 } }
    var missing: Bool { !FileManager.default.fileExists(atPath: url.path) }

    init(clip: AudioClip, url: URL) { self.clip = clip; self.url = url }

    var length: Double? {
        if let end = clip.end { return end - clip.start }
        return player.map { $0.duration - clip.start }
    }

    func toggle() { playing ? pause() : play() }

    /// Play from where it paused, or from the start once the clip has ended.
    func play() {
        if player == nil {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try? AVAudioSession.sharedInstance().setActive(true)
            player = try? AVAudioPlayer(contentsOf: url)
            player?.enableRate = true
            player?.prepareToPlay()
        }
        guard let player else { return }
        player.rate = slow ? 0.75 : 1
        if elapsed <= 0 || (length.map { elapsed >= $0 - 0.05 } ?? false) { player.currentTime = clip.start }
        player.play()
        playing = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func restart() {
        elapsed = 0
        player?.currentTime = clip.start
        play()
    }

    func skip(_ seconds: Double) {
        guard let player else { return }
        player.currentTime = max(clip.start, player.currentTime + seconds)
        tick()
    }

    func pause() {
        player?.pause()
        playing = false
        timer?.invalidate()
    }

    func stop() {
        pause()
        player = nil
        elapsed = 0
    }

    private func tick() {
        guard let player else { return }
        elapsed = player.currentTime - clip.start
        let ended = clip.end.map { player.currentTime >= $0 } ?? !player.isPlaying
        if ended {
            pause()
            elapsed = length ?? elapsed
        }
    }
}

/// Dictation controls over the paper: listen, listen again, slower.
struct DictationControls: View {
    @Environment(AppModel.self) private var model
    let clip: AudioClip
    @State private var audio: ClipAudio?

    var body: some View {
        HStack(spacing: 12) {
            if let audio, audio.missing {
                Label("Audio file missing. Copy the course audio to the iPad.", systemImage: "speaker.slash")
                    .foregroundStyle(.secondary)
            } else if let audio {
                Button {
                    audio.restart()
                } label: {
                    Label(audio.playing ? "Playing" : "Listen Again", systemImage: audio.playing ? "speaker.wave.2.fill" : "play.fill")
                        .frame(minWidth: 150)
                }
                .buttonStyle(.borderedProminent).tint(Color.noteInk)
                .keyboardShortcut("l", modifiers: .command)
                Toggle(isOn: Bindable(audio).slow) { Label("Slower", systemImage: "tortoise") }
                    .toggleStyle(.button).buttonStyle(.bordered).tint(Color.noteInk)
            }
        }
        .controlSize(.large)
        .task(id: clip) {
            audio?.stop()
            let a = ClipAudio(clip: clip, url: model.audioURL(clip))
            audio = a
            if !a.missing {
                try? await Task.sleep(for: .milliseconds(400))
                a.play()
            }
        }
        .onDisappear { audio?.stop() }
    }
}

/// The whole lesson text read aloud: play, pause, back five seconds, slower.
struct LessonAudioPlayer: View {
    @Environment(AppModel.self) private var model
    let clip: AudioClip
    @State private var audio: ClipAudio?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let audio, audio.missing {
                Label("Audio file missing. Copy the course audio to the iPad.", systemImage: "speaker.slash")
                    .foregroundStyle(.secondary)
            } else if let audio {
                HStack(spacing: 12) {
                    Button(audio.playing ? "Pause" : "Play", systemImage: audio.playing ? "pause.fill" : "play.fill") { audio.toggle() }
                        .buttonStyle(.borderedProminent).tint(Color.noteInk)
                    Button("Back 5 Seconds", systemImage: "gobackward.5") { audio.skip(-5) }
                        .labelStyle(.iconOnly).buttonStyle(.bordered)
                    Toggle(isOn: Bindable(audio).slow) { Label("Slower", systemImage: "tortoise") }
                        .toggleStyle(.button).buttonStyle(.bordered).tint(Color.noteInk)
                    Spacer()
                    if let length = audio.length {
                        Text("\(clock(Int(audio.elapsed))) / \(clock(Int(length)))")
                            .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                .controlSize(.large)
                if let length = audio.length, length > 0 {
                    ProgressView(value: min(audio.elapsed, length), total: length).tint(Color.noteInk)
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
        .onAppear { if audio == nil { audio = ClipAudio(clip: clip, url: model.audioURL(clip)) } }
        .onDisappear { audio?.stop() }
    }
}
