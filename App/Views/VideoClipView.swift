import SwiftUI
import WebKit

/// A stretch of a YouTube video, such as the part of a lecture that teaches one skill.
struct VideoClip: Equatable {
    var videoID: String
    var start: Int
    var end: Int?
    var autoplay = false
}

/// Plays a clip in YouTube's embedded player. Streams cannot be played or saved directly
/// (YouTube's terms), so this needs a network connection. YouTube's own `end` is ignored once
/// the viewer seeks, so the page also pauses at the end every half second.
struct VideoClipView: UIViewRepresentable {
    enum State: String { case loading, ready, playing, paused, ended, failed }

    var clip: VideoClip
    var onState: (State, String?) -> Void = { _, _ in }

    func makeCoordinator() -> Coordinator { Coordinator(onState: onState) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "player")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        load(web)
        context.coordinator.loaded = clip
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.onState = onState
        guard context.coordinator.loaded != clip else { return }
        context.coordinator.loaded = clip
        load(web)
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "player")
    }

    /// YouTube refuses to play (error 153) unless the page has an https origin, so the page
    /// is loaded with one.
    private func load(_ web: WKWebView) {
        web.loadHTMLString(Self.page(clip), baseURL: Self.origin)
    }

    static let origin = URL(string: "https://quire.local")!

    static func page(_ clip: VideoClip) -> String {
        let end = clip.end.map { ", end: \($0)" } ?? ""
        return """
        <!doctype html><html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>html,body{margin:0;height:100%;background:#000}#p{position:absolute;inset:0;width:100%;height:100%}</style>
        </head><body><div id="p"></div>
        <script src="https://www.youtube.com/iframe_api"></script>
        <script>
        const post = (state, detail) => window.webkit.messageHandlers.player.postMessage({state, detail: detail ?? null});
        let player;
        function onYouTubeIframeAPIReady() {
          player = new YT.Player('p', {
            host: 'https://www.youtube-nocookie.com',
            videoId: '\(clip.videoID)',
            playerVars: { start: \(clip.start)\(end), autoplay: \(clip.autoplay ? 1 : 0), playsinline: 1, rel: 0, modestbranding: 1, origin: '\(origin.absoluteString)' },
            events: {
              onReady: () => { post('ready'); \(clip.end.map { "setInterval(() => { if (player.getPlayerState() === 1 && player.getCurrentTime() >= \($0)) { player.pauseVideo(); player.seekTo(\($0), true); post('ended', 't=\($0)'); } }, 500);" } ?? "") },
              onStateChange: e => post({0: 'ended', 1: 'playing', 2: 'paused'}[e.data] ?? 'loading', 't=' + Math.round(player.getCurrentTime())),
              onError: e => post('failed', 'YouTube error ' + e.data)
            }
          });
        }
        </script></body></html>
        """
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        var onState: (State, String?) -> Void
        var loaded: VideoClip?
        init(onState: @escaping (State, String?) -> Void) { self.onState = onState }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let state = (body["state"] as? String).flatMap(State.init(rawValue:)) else { return }
            onState(state, body["detail"] as? String)
        }
    }
}

#if DEBUG
/// Debug-only preview for `-clip`: a real lecture clip above a stand-in for the lesson text.
struct VideoClipPreview: View {
    let clip: VideoClip
    @State private var state = VideoClipView.State.loading
    @State private var detail: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VideoClipView(clip: clip) { s, d in
                        state = s; detail = d
                        print("clip state: \(s.rawValue) \(d ?? "")")
                    }
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text("Player: \(state.rawValue)\(detail.map { ", \($0)" } ?? "")")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Slope from two points").font(.title2.bold())
                    Text("Slope is the rise over the run between two points.")
                    Text("m = (y₂ − y₁) / (x₂ − x₁)").font(.body.monospaced())
                }
                .padding(24)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Lesson")
        }
    }
}
#endif
