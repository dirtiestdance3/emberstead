import SwiftUI
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Holds what's on: your homestead, or a practice run beside it, plus the opening and music.
@MainActor @Observable
final class Stage {
    let home = Game()
    private(set) var practice: Game?
    let music = Music()
    /// The descent from the clouds. Long the first time, shorter when you've just been away.
    enum Opening { case none, full, short }
    var opening: Opening
    @ObservationIgnored private var leftAt: Date?

    var game: Game { practice ?? home }

    init() {
        Sounds.shared.warm()
        opening = home.isDemo && Demo.argument("-intro") == nil ? .none : .full
        if Demo.argument("-practice") != nil { startPractice() }
    }
    func left() { if leftAt == nil { leftAt = Date() }; music.pause(true) }
    func returned() {
        music.pause(false)
        if let t = leftAt, Date().timeIntervalSince(t) > 30 * 60, opening == .none, practice == nil, home.profile.onboarded { opening = .short }
        leftAt = nil
    }
    /// A copy of everything, where days can be played forward. Your real homestead isn't touched.
    func startPractice() { practice = Game(practicing: home.journal, at: home.now) }
    func endPractice() { practice = nil }

    /// The coach's walk round the app, while it's on.
    var walk: Walk?
    func showAround(_ game: Game, goal: GoalState?) {
        let g = goal ?? game.state.story.first
        walk = Walk(stops: Tour.stops(player: game.profile.playerName, goal: g?.trail.title ?? "Your homestead"), goal: g?.id)
    }
}

/// Plays one theme at a time and drifts between them. The calm one is for the opening,
/// setting up and dreaming up goals; the bright one is for everything else.
@MainActor @Observable
final class Music {
    private(set) var on = UserDefaults.standard.object(forKey: "music") as? Bool ?? true
    /// How many screens that ask for the calm theme are open.
    private(set) var dreams = 0
    /// The track you can hear right now.
    private(set) var playing: Chiptune.Track?
    @ObservationIgnored private var paused = false
    @ObservationIgnored private var hushed = false
    @ObservationIgnored private var wanted: Chiptune.Track?

    func toggle() { on.toggle(); UserDefaults.standard.set(on, forKey: "music"); apply() }
    func pause(_ p: Bool) { paused = p; apply() }
    /// Steps back so something else can be heard.
    func quiet(_ q: Bool) { hushed = q; apply() }
    func dream(_ begins: Bool) { dreams = max(0, dreams + (begins ? 1 : -1)) }
    func play(_ track: Chiptune.Track) { wanted = track; apply() }

    #if canImport(AVFoundation)
    @ObservationIgnored private var players: [Chiptune.Track: AVAudioPlayer] = [:]
    @ObservationIgnored private var loading = Set<Chiptune.Track>()
    private static let volume: Float = 0.5

    private func apply() {
        let now = on && !paused ? wanted : nil
        for (t, p) in players where t != now && p.isPlaying {
            p.setVolume(0, fadeDuration: paused ? 0.2 : 1.8)
            Task { try? await Task.sleep(for: .seconds(paused ? 0.25 : 1.9)); if (on && !self.paused ? wanted : nil) != t { p.pause() } }
        }
        guard let now else { playing = nil; return }
        guard let p = players[now] else { load(now); return }
        #if os(iOS)
        // Mixes politely: the silent switch mutes it, and it stays quiet while you play something else.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient)
        if session.secondaryAudioShouldBeSilencedHint { return }
        try? session.setActive(true)
        #endif
        if !p.isPlaying { p.volume = 0; p.play() }
        playing = p.isPlaying ? now : nil
        p.setVolume(Music.volume * (hushed ? 0.12 : 1), fadeDuration: hushed ? 0.5 : 1.8)
    }
    /// The synthesizer writes each track once and keeps it as a sound file.
    private func load(_ track: Chiptune.Track) {
        guard loading.insert(track).inserted else { return }
        Task {
            let data = await Task.detached(priority: .userInitiated) { () -> Data in
                let file = URL.cachesDirectory.appending(path: "\(track.rawValue)-\(Chiptune.edition).wav")
                if let d = try? Data(contentsOf: file) { return d }
                let d = Chiptune.wav(track)
                try? d.write(to: file, options: .atomic)
                return d
            }.value
            loading.remove(track)
            guard let p = try? AVAudioPlayer(data: data) else { return }
            p.numberOfLoops = -1; p.prepareToPlay(); players[track] = p
            apply()
        }
    }
    #else
    private func apply() {}
    #endif
}

/// Marks a screen as a place for the calm theme.
struct Dreamy: ViewModifier {
    @Environment(Stage.self) private var stage
    func body(content: Content) -> some View {
        content.onAppear { stage.music.dream(true) }.onDisappear { stage.music.dream(false) }
    }
}
extension View { func dreamy() -> some View { modifier(Dreamy()) } }

struct MusicButton: View {
    @Environment(Stage.self) private var stage
    var body: some View {
        let on = stage.music.on
        Button { stage.music.toggle() } label: {
            IconView(.music, size: 24).opacity(on ? 1 : 0.35)
                .overlay { if !on { Rectangle().fill(Theme.accent).frame(width: 26, height: 3).rotationEffect(.degrees(-45)) } }
                .frame(width: 36, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("Music").accessibilityValue(on ? stage.music.playing.map { "Playing \($0.title)" } ?? "On" : "Off")
    }
}

/// Along the top during a practice run: play days forward and watch goals come home.
struct PracticeBar: View {
    @Environment(Stage.self) private var stage
    @Environment(Game.self) private var game
    @State private var running = false
    var body: some View {
        let open = game.state.story.filter { $0.horizon != .finished }.count, all = game.state.story.count
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                IconView(.map, size: 22)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Practice run: \(game.today.short), \(String(game.today.year))").pixel(16, bold: true, Theme.cream)
                    Text(all == 0 ? "Add a goal to see it play out" : "\(all - open) of \(all) goals reached").pixel(14, Theme.cream)
                }
                Spacer(minLength: 0)
                Button("Leave") { stage.endPractice() }.buttonStyle(.pixelQuiet)
            }
            HStack(spacing: 6) {
                Button("Next day") { game.playForward(1) }.buttonStyle(PixelButton(full: true))
                Button("Next week") { game.playForward(7) }.buttonStyle(PixelButton(full: true))
                Button(running ? "Pause" : "Play on") { running.toggle() }.buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C), full: true)).disabled(open == 0)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background { Theme.night.ignoresSafeArea(edges: .top) }
        .task(id: running) {
            // A day every moment until every goal is reached.
            while running, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.45))
                if Task.isCancelled { return }
                // Each celebration gets its moment, then the days roll on.
                if game.celebrations.isEmpty { game.playForward(1) }
                else { try? await Task.sleep(for: .seconds(1.6)); if running, !game.celebrations.isEmpty { game.celebrations.removeFirst() } }
                if !game.state.story.contains(where: { $0.horizon != .finished }) { running = false }
            }
        }
    }
}
