import SwiftUI
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Something that was just done: what it earned, which goals it moved and how to take it back.
struct Moment: Identifiable {
    let id = UUID()
    var title: String
    var icon: Icon
    var xp = 0
    var coins = 0
    var gains: [Gain] = []
    /// Where on screen it happened, so the coins have somewhere to fly from.
    var from: CGPoint?
    /// The goal step it logged, if that's what it was.
    var step: String?
    var undo: [Entry.Kind] = []
}
/// Drives the taps you feel. The count makes two of the same kind in a row both register.
struct Pulse: Equatable { enum Kind { case tick, big, undo, light }; var n = 0, kind = Kind.tick }

/// Plays the short sounds. They're made once, when the app opens, and kept in memory.
@MainActor final class Sounds {
    static let shared = Sounds()
    static var on: Bool { UserDefaults.standard.object(forKey: "sounds") as? Bool ?? true }
    /// The last few played, for checking.
    private(set) var played: [Chiptune.Sound] = []
    #if canImport(AVFoundation)
    private var players: [Chiptune.Sound: AVAudioPlayer] = [:]
    private var warming = false
    func warm() {
        guard !warming else { return }; warming = true
        Task {
            let made = await Task.detached(priority: .utility) { Chiptune.Sound.all.map { ($0, Chiptune.wav($0)) } }.value
            for (s, d) in made where players[s] == nil { keep(s, d) }
        }
    }
    @discardableResult private func keep(_ s: Chiptune.Sound, _ d: Data) -> AVAudioPlayer? {
        guard let p = try? AVAudioPlayer(data: d) else { return nil }
        p.volume = 0.6; p.prepareToPlay(); players[s] = p; return p
    }
    func play(_ s: Chiptune.Sound) {
        guard Sounds.on, let p = players[s] ?? keep(s, Chiptune.wav(s)) else { return }
        #if os(iOS)
        // Follows the silent switch and never interrupts what you're listening to.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        p.currentTime = 0
        if p.play() { played.append(s); if played.count > 12 { played.removeFirst() } }
    }
    #else
    func warm() {}
    func play(_ s: Chiptune.Sound) {}
    #endif
}

/// The box you tick. The check comes down like a stamp and throws off a few sparks.
struct Stamp: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var done: Bool
    var partly = false
    var locked = false
    @State private var burst = 0
    var body: some View {
        ZStack {
            PixelRect().fill(Theme.frame)
            PixelRect(inset: 3).fill(done ? Color(hex: 0xDCEBB8) : Theme.paper)
            if done { IconView(.check, size: 28).transition(still ? .opacity : .asymmetric(insertion: .scale(scale: 2.8).combined(with: .opacity), removal: .opacity)) }
            else if partly { Rectangle().fill(Theme.leaf).frame(width: 16, height: 6) }
            else if locked { IconView(.lock, size: 20).opacity(0.6) }
        }
        .frame(width: 44, height: 44)
        .animation(still ? nil : .spring(duration: 0.34, bounce: 0.5), value: done)
        .overlay { if burst > 0, !still { Burst().id(burst).allowsHitTesting(false) } }
        .contentShape(Rectangle())
        .onChange(of: done) { _, now in if now { burst += 1 } }
    }
}
struct Burst: View {
    @State private var out = false
    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let a = Double(i) / 10 * 2 * .pi, d: CGFloat = out ? (i % 2 == 0 ? 40 : 30) : 10
                Rectangle().fill([Theme.gold, Theme.leaf, Theme.button][i % 3]).frame(width: 6, height: 6).offset(x: cos(a) * d, y: sin(a) * d)
            }
        }
        .opacity(out ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 0.5)) { out = true } }
        .accessibilityHidden(true)
    }
}

/// Stars and coins on their way from where you tapped to your numbers.
struct FlightView: View {
    var from: CGPoint
    var to: CGPoint
    var stars: Int
    var coins: Int
    @State private var began = Date()
    static let time = 0.75
    var body: some View {
        let icons = Array(repeating: Icon.star, count: stars) + Array(repeating: Icon.coin, count: coins)
        TimelineView(.animation) { now in
            let t = now.date.timeIntervalSince(began)
            ZStack {
                ForEach(icons.indices, id: \.self) { i in
                    let f = min(1, max(0, (t - Double(i) * 0.05) / FlightView.time)), e = f * f * (3 - 2 * f)
                    // Up and out first, then over to the numbers.
                    let side = CGFloat(i % 2 == 0 ? 1 : -1) * CGFloat(18 + i * 9), lift = CGFloat(sin(.pi * e))
                    IconView(icons[i], size: 24).position(x: from.x + (to.x - from.x) * e + side * lift, y: from.y + (to.y - from.y) * e - 36 * lift).opacity(f <= 0 || f >= 1 ? 0 : 1)
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Slides up after you do something: what it earned, how your goals moved, and Undo.
struct MomentView: View {
    @Environment(Game.self) private var game
    var moment: Moment
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                IconView(moment.icon, size: 24)
                VStack(alignment: .leading, spacing: 0) {
                    Text(moment.title).pixel(17, bold: true).lineLimit(1)
                    if moment.xp > 0 { Text("+\(moment.xp) XP, +\(moment.coins) coins").pixel(14, Theme.soft) }
                }
                Spacer(minLength: 6)
                if !moment.undo.isEmpty { Button("Undo") { game.undo() }.buttonStyle(.pixelQuiet) }
            }
            ForEach(moment.gains.prefix(2)) { g in
                Button { game.clear(moment.id); game.goalToShow = g.id } label: { GainRow(gain: g).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityHint("Opens this goal")
            }
        }
        .framed(padding: 10).frame(maxWidth: 440)
        .contentShape(Rectangle()).onTapGesture { game.clear(moment.id) }
        .gesture(DragGesture(minimumDistance: 12).onEnded { if $0.translation.height > 10 { game.clear(moment.id) } })
        .accessibilityElement(children: .contain)
    }
}
/// One goal's bar, filling from where it was to where it is.
struct GainRow: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var gain: Gain
    @State private var shown: Double?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                IconView(gain.icon, size: 18)
                Text(gain.title).pixel(15).lineLimit(1)
                Spacer(minLength: 4)
                Text(gain.amount).pixel(17, bold: true, Theme.good).fixedSize()
            }
            PixelBar(value: shown ?? gain.before, fill: Theme.color(gain.area), height: 13)
            if !gain.detail.isEmpty { Text(gain.detail).pixel(13, Theme.soft) }
        }
        .onAppear { if still { shown = gain.after } else { withAnimation(.easeOut(duration: 0.8).delay(0.35)) { shown = gain.after } } }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(gain.title): \(gain.amount). \(gain.detail)")
    }
}

/// Paper falling behind the bigger moments.
struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var began = Date()
    var body: some View {
        if !still {
            TimelineView(.animation) { now in
                Canvas { c, size in
                    let t = now.date.timeIntervalSince(began), colors = [0xFFD75E, 0xE2523A, 0x7FD1C2, 0xF6B8C8, 0x5B9C48, 0x5698CC] as [UInt32]
                    for i in 0..<70 {
                        let a = Double((i * 73) % 100) / 100, b = Double((i * 41) % 100) / 100, y = (t - b * 1.4) * (150 + 170 * a)
                        guard y > 0, y < size.height else { continue }
                        let x = size.width * a + 14 * sin(t * 3 + Double(i)), w = 4 + 5 * abs(sin(t * 5 + Double(i)))
                        c.fill(Path(CGRect(x: x, y: y, width: w, height: 7)), with: .color(Color(hex: colors[i % colors.count])))
                    }
                }
            }
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

// MARK: - Swiping a quest

struct SwipeAction: Identifiable { var id: String { title }; var title: String, icon: Icon, color: Color; var act: () -> Void }

/// When a row last slid, so letting go of a swipe isn't also taken for a tap.
final class Slide { var at = Date.distantPast; var isTap: Bool { Date().timeIntervalSince(at) > 0.35 } }

/// Slide a row left for quick choices. The same ones are in its menu: long press, or right-click on a Mac.
struct SwipeRow<Content: View>: View {
    var actions: [SwipeAction]
    var slide: Slide
    @ViewBuilder var content: Content
    @State private var open = false
    @GestureState private var drag: CGFloat = 0
    private var full: CGFloat { CGFloat(actions.count) * 78 }

    var body: some View {
        if actions.isEmpty { content } else {
            let x = min(0, max(-full - 20, (open ? -full : 0) + drag))
            ZStack(alignment: .trailing) {
                if x < -4 {
                    HStack(spacing: 4) {
                        ForEach(actions) { a in
                            Button { withAnimation(.snappy) { open = false }; a.act() } label: {
                                VStack(spacing: 2) { IconView(a.icon, size: 24); Text(a.title).pixel(13, bold: true, Theme.cream).lineLimit(1).minimumScaleFactor(0.8) }
                                    .frame(width: 74).frame(maxHeight: .infinity).background { PixelRect().fill(a.color) }.contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(width: full).opacity(min(1, Double(-x / full) * 1.4))
                }
                content.offset(x: x)
                    // Slid open, the row itself just closes again.
                    .overlay { if open { Rectangle().fill(Color.white.opacity(0.001)).offset(x: x).onTapGesture { if slide.isTap { open = false } }.accessibilityHidden(true) } }
            }
            .animation(.snappy(duration: 0.22), value: open)
            .simultaneousGesture(
                DragGesture(minimumDistance: 18)
                    .updating($drag) { v, d, _ in if abs(v.translation.width) > abs(v.translation.height) * 1.5 || d != 0 { d = v.translation.width; slide.at = Date() } }
                    .onEnded { v in
                        guard abs(v.translation.width) > abs(v.translation.height) * 1.5 else { return }
                        slide.at = Date(); open = (open ? -full : 0) + v.predictedEndTranslation.width < -full / 2
                    }
            )
            .contextMenu { ForEach(actions) { a in Button(a.title, action: a.act) } }
            .accessibilityActions { ForEach(actions) { a in Button(a.title, action: a.act) } }
        }
    }
}

/// One tap to add to a number: "+$25".
struct BumpButtons: View {
    @Environment(Game.self) private var game
    var step: ChapterState
    var most = 3
    var body: some View {
        if case .amount(_, _, let unit, _) = step.chapter.goal, !step.bumps.isEmpty {
            HStack(spacing: 6) {
                ForEach(Array(step.bumps.prefix(most)), id: \.self) { v in
                    let name = Rewards.bump(v, unit)
                    Button { game.bump(step, by: v) } label: { Text(name).lineLimit(1).minimumScaleFactor(0.7) }
                        .buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C), full: true)).accessibilityLabel("\(name) toward \(step.chapter.title)")
                }
            }
        }
    }
}

// MARK: - Reaching a goal

/// The finale: the walk, the flag, fireworks, the statue, and the story of how it went.
struct FinaleView: View {
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    @Environment(\.accessibilityReduceMotion) private var still
    var goal: String
    /// Seen again later, from its statue.
    var again = false
    var coins = 0
    var close: () -> Void
    @State private var finale: Finale?
    @State private var tale: GoalTale?
    @State private var began = Date()
    @State private var card = false
    @State private var beat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: 0x141A33).ignoresSafeArea()
            if let finale {
                TimelineView(.animation(minimumInterval: 1.0 / 24, paused: still)) { now in
                    let t = still ? Finale.settled + 0.6 : now.date.timeIntervalSince(began)
                    GeometryReader { geo in
                        let k = max(1, geo.size.width / 192, geo.size.height / 288), w = max(1, Int((geo.size.width / k).rounded(.up))), h = max(1, Int((geo.size.height / k).rounded(.up)))
                        PixelImage(finale.frame(t, width: w, height: h, player: game.profile.player, coach: game.profile.coach))
                            .frame(width: CGFloat(min(w, 192)) * k, height: CGFloat(min(h, 288)) * k).position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                    .ignoresSafeArea()
                }
                .accessibilityHidden(true)
            }
            if card, let tale { story(tale).transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .contentShape(Rectangle())
        .onTapGesture { if !card { began = Date(timeIntervalSinceNow: -Finale.settled); show() } }
        .sensoryFeedback(.success, trigger: beat)
        .onAppear(perform: prepare)
        .onDisappear { stage.music.quiet(false) }
        .task {
            if !still {
                try? await Task.sleep(for: .seconds(Finale.planted)); if Task.isCancelled { return }
                if !card { Sounds.shared.play(.goal) }; beat += 1
                try? await Task.sleep(for: .seconds(Finale.statue - Finale.planted)); if Task.isCancelled { return }
                beat += 1
                try? await Task.sleep(for: .seconds(Finale.settled - Finale.statue)); if Task.isCancelled { return }
            } else { Sounds.shared.play(.goal); beat += 1 }
            show()
        }
        .accessibilityAddTraits(.isModal)
    }
    func show() { guard !card else { return }; withAnimation(still ? nil : .spring(duration: 0.5, bounce: 0.25)) { card = true } }
    func prepare() {
        guard finale == nil, let g = game.state.story.first(where: { $0.id == goal }) else { if finale == nil { close() }; return }
        var look = HomesteadLook(game.state, minute: game.minute)
        // Only the statues that stood by then, with this one last.
        let all = game.state.monuments, here = all.firstIndex { $0.id == goal } ?? all.count - 1
        look.monuments = all.prefix(here + 1).suffix(Homestead.monumentPlaces).map(\.trail.face.rawValue)
        finale = Finale(g.trail, look: look, season: Season(game.today)); tale = game.engine.tale(of: g); began = Date()
        stage.music.quiet(true)
    }

    func story(_ t: GoalTale) -> some View {
        VStack(spacing: 12) {
            Text(again ? "Remember this?" : "Goal reached!").pixel(28, bold: true, Theme.accent)
            HStack(spacing: 12) {
                PixelImage(Homestead.monument(t.icon.rawValue)).frame(width: 57, height: 81)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.title).pixel(21, bold: true).fixedSize(horizontal: false, vertical: true)
                    if !t.why.isEmpty { Text(t.why).pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true) }
                    Text("\(t.days) day\(t.days == 1 ? "" : "s"), from \(t.began.short) to \(t.reached.short), \(String(t.reached.year))").pixel(15, Theme.soft).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if !t.lines.isEmpty {
                VStack(spacing: 5) { ForEach(t.lines, id: \.self) { l in HStack { Text(l.name).pixel(16, Theme.soft); Spacer(); Text(l.value).pixel(18, bold: true) } } }.framed(Theme.inset, padding: 9)
            }
            HStack(alignment: .top, spacing: 8) {
                PixelImage(Villager.draw(game.profile.coach, cheer: true).cropped(0, 0, 26, 24)).frame(width: 44)
                Text(again ? "I still think about that day." : "You said you would, and you did. This stands by the cottage for good now. Tap it whenever you need reminding.").pixel(16).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            if coins > 0 { HStack(spacing: 4) { Text("+").pixel(20, bold: true); CoinLabel(coins: coins, size: 20) } }
            Button(again ? "Close" : "Onward", action: close).buttonStyle(PixelButton(full: true)).keyboardShortcut(.defaultAction)
        }
        .framed(padding: 16).padding(12).frame(maxWidth: 460)
    }
}
