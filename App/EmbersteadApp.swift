import SwiftUI

@main
struct EmbersteadApp: App {
    @State private var stage = Stage()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            StageView()
                .environment(stage)
                .task { await stage.home.wake() }
                .onChange(of: phase) { _, new in
                    if new == .active { stage.returned(); Task { await stage.home.wake() } }
                    #if os(macOS)
                    if new != .active { stage.left() }
                    #else
                    if new == .background { stage.left() }
                    #endif
                }
                .tint(Theme.accent)
        }
        #if os(macOS)
        .defaultSize(width: 1080, height: 820)
        #endif
    }
}

/// The opening, the welcome or the game itself, and the music that goes with each.
struct StageView: View {
    @Environment(Stage.self) private var stage
    var body: some View {
        let game = stage.game
        ZStack {
            RootView().id(stage.practice != nil)
            if stage.opening != .none {
                OpeningView(short: stage.opening == .short) { withAnimation(.easeInOut(duration: 0.7)) { stage.opening = .none } }.transition(.opacity).zIndex(1)
            }
        }
        .environment(game)
        #if DEBUG && os(macOS)
        .task { await Snapshot.take { stage.music.playing?.title ?? "none" } }
        #endif
        .onAppear { stage.music.play(track) }
        .onChange(of: track) { stage.music.play(track) }
    }
    var track: Chiptune.Track { stage.opening != .none || !stage.game.profile.onboarded || stage.music.dreams > 0 ? .clouds : stage.game.state.gloom >= 2 ? .embers : .onward }
}

enum Tab: String, CaseIterable, Identifiable {
    case tasks, calendar, cottage
    var id: String { rawValue }
    var title: String {
        switch self { case .tasks: "Tasks"; case .calendar: "Calendar"; case .cottage: "Cottage" }
    }
    var icon: Icon {
        switch self { case .tasks: .scroll; case .calendar: .calendar; case .cottage: .house }
    }
}

struct RootView: View {
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    /// The keyboard is up, so the tabs make room.
    @State private var typing = false
    @State private var tab = Demo.argument("-tab").flatMap(Tab.init(rawValue:)) ?? .tasks

    var body: some View {
        pages
            .background(Theme.paper.ignoresSafeArea())
            // When the cottage fades, so does everything around it.
            .saturation([1, 0.8, 0.45, 0.2][game.state.gloom])
            .animation(.easeInOut(duration: 1.2), value: game.state.gloom)
            .overlayPreferenceValue(SpotKey.self) { spots in
                if let w = stage.walk {
                    GeometryReader { geo in
                        TourView(walk: w, target: w.stop.spot.flatMap { spots[$0.rawValue] }.map { geo[$0] }, tab: spots["tab." + w.stop.tab].map { geo[$0] }, size: geo.size) { n in
                            stage.walk?.at += n
                        } end: { whole in
                            stage.walk = nil; tab = .tasks; game.finishTour(whole)
                        }
                    }
                }
            }
            .overlay { if game.setback, stage.opening == .none, stage.walk == nil { SetbackView { game.faceSetback(); tab = .tasks } } }
            .task(id: firstGoal) {
                // The first goal is made: once the sheet is out of the way, the coach steps in.
                guard let g = firstGoal else { return }
                try? await Task.sleep(for: .seconds(0.9))
                if !Task.isCancelled { stage.showAround(game, goal: game.state.story.first { $0.id == g }) }
            }
            .onChange(of: stage.walk?.at) { follow() }
            // `-finale <goal>` shows a finished goal's finale.
            .onAppear { if game.isDemo, let g = Demo.argument("-finale") { game.finaleAgain = g } }
            // `-tour 5` opens on the fifth stop, for screenshots.
            .onAppear { if game.isDemo, let n = Demo.argument("-tour").flatMap({ Int($0) }) { stage.showAround(game, goal: nil); if var w = stage.walk { w.at = min(max(0, n - 1), w.stops.count - 1); stage.walk = w } } }
            .overlay {
                // Animated on its own, so the page behind it doesn't fade along. It comes in on the
                // far side from where you tapped, clear of whatever you're about to tick next.
                GeometryReader { geo in
                    if let m = game.moment {
                        let high = (m.from?.y ?? 0) - geo.frame(in: .global).minY > geo.size.height * 0.5
                        MomentView(moment: m).id(m.id).padding(.horizontal, 12).padding(high ? .top : .bottom, high ? 8 : 74)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: high ? .top : .bottom)
                            .transition(.move(edge: high ? .top : .bottom).combined(with: .opacity))
                            // Counted afresh for each one, or a second would stay up for good.
                            .task(id: m.id) { try? await Task.sleep(for: .seconds(4.5)); if !Task.isCancelled { game.clear(m.id) } }
                    }
                }
                .animation(.snappy(duration: 0.3), value: game.moment?.id)
            }
            .overlayPreferenceValue(SpotKey.self) { spots in
                if let m = game.moment, let from = m.from, !still {
                    GeometryReader { geo in
                        let origin = geo.frame(in: .global).origin, to = spots["stats"].map { geo[$0] }
                        // When the numbers are scrolled out of sight, the coins leave by the top.
                        FlightView(from: CGPoint(x: from.x - origin.x, y: from.y - origin.y), to: CGPoint(x: to?.midX ?? geo.size.width / 2, y: max(-30, to?.midY ?? -30)), stars: min(6, 1 + m.xp / 20), coins: min(5, m.coins / 2)).id(m.id)
                    }
                }
            }
            .overlay {
                if let c = game.celebrations.first, !game.hold {
                    if case .goal(let id) = c.kind, stage.practice == nil { FinaleView(goal: id, coins: c.coins) { next() }.id(c.id) }
                    else { CelebrationView(item: c) { next() }.id(c.id) }
                } else if let id = game.finaleAgain { FinaleView(goal: id, again: true) { game.finaleAgain = nil } }
            }
            .sensoryFeedback(trigger: game.pulse) { _, p in
                switch p.kind { case .tick: .impact(weight: .medium); case .big: .success; case .undo: .impact(flexibility: .soft); case .light: .selection }
            }
            .overlay(alignment: .top) { if let n = game.notice { NoticeView(text: n) { game.notice = nil } } }
            .task {
                // Keep the clock, light and Now card current while the app is open.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    await game.wake()
                }
            }
            .task {
                // Notice edits to the routine file within a few seconds.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(3))
                    if phase != .background { await game.glanceAtRoutine() }
                }
            }
            .onChange(of: game.goalToShow) { if game.goalToShow != nil { tab = .tasks } }
            .onChange(of: game.cottageToShow) { if game.cottageToShow { tab = .cottage; game.cottageToShow = false } }
            .modifier(AskAboutRoutine())
            #if os(iOS)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
            #endif
    }
    /// The goal that starts the tour, when it's time for one.
    var firstGoal: String? {
        guard game.profile.onboarded, !game.profile.toured, stage.opening == .none, stage.practice == nil, stage.walk == nil, game.celebrations.isEmpty, !game.setback else { return nil }
        return game.state.story.last { $0.id.hasPrefix("goal.") }?.id
    }
    func next() { if !game.celebrations.isEmpty { game.celebrations.removeFirst() } }
    func follow() {
        guard let t = stage.walk.flatMap({ Tab(rawValue: $0.stop.tab) }) else { return }
        tab = t
    }
    var pages: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 760
            VStack(spacing: 0) {
                if stage.practice != nil { PracticeBar() }
                if !game.profile.onboarded { WelcomeView() }
                else if wide {
                    HStack(spacing: 0) { SideBar(tab: $tab); screen(wide: true) }
                } else { screen(wide: false); if !typing { BottomBar(tab: $tab) } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    @ViewBuilder func screen(wide: Bool) -> some View {
        Group {
            switch tab {
            case .tasks: TasksView()
            case .calendar: CalendarView(wide: wide)
            case .cottage: HomesteadView(wide: wide)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct BottomBar: View {
    @Binding var tab: Tab
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases) { t in
                Button { tab = t } label: {
                    VStack(spacing: 2) {
                        IconView(t.icon, size: 28).opacity(t == tab ? 1 : 0.7).offset(y: t == tab ? -2 : 0)
                        Text(t.title).pixel(13, bold: t == tab, t == tab ? Theme.accent : Theme.soft).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).padding(.top, 9).padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .tabSpot(t)
                .buttonStyle(.plain)
                .accessibilityAddTraits(t == tab ? .isSelected : [])
            }
        }
        .background(alignment: .top) {
            Theme.card.ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) { VStack(spacing: 0) { Theme.frame.frame(height: 3); Theme.edge.frame(height: 2) } }
        }
    }
}

struct SideBar: View {
    @Environment(Game.self) private var game
    @State private var stats = false
    @Binding var tab: Tab
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text("Emberstead").pixel(26, bold: true, Theme.accent).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 0); MusicButton() }.padding(.leading, 10).padding(.vertical, 8)
            ForEach(Array(Tab.allCases.enumerated()), id: \.element) { i, t in
                Button { tab = t } label: {
                    HStack(spacing: 10) {
                        IconView(t.icon, size: 26)
                        Text(t.title).pixel(18, bold: t == tab, t == tab ? Theme.cream : Theme.ink)
                        Spacer()
                    }
                    .padding(.horizontal, 10).frame(minHeight: 44)
                    .background { if t == tab { PixelRect().fill(Theme.button) } }
                    .contentShape(Rectangle())
                }
                .tabSpot(t)
                .buttonStyle(.plain)
                .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                .accessibilityAddTraits(t == tab ? .isSelected : [])
            }
            Spacer()
            Button { stats = true } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Level \(game.state.level.number)").pixel(16)
                    PixelBar(value: game.state.level.fraction, fill: Theme.gold)
                }
                .framed(Theme.inset).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityHint("Shows your level, streak and bounties")
            .sheet(isPresented: $stats) { StatsSheet() }
        }
        .padding(12).frame(width: 206)
        .background(Theme.card)
        .overlay(alignment: .trailing) { Theme.frame.frame(width: 3) }
    }
}

struct NoticeView: View {
    var text: String
    var close: () -> Void
    var body: some View {
        Button(action: close) { Text(text).pixel(16).multilineTextAlignment(.leading).framed() }
            .buttonStyle(.plain).padding().frame(maxWidth: 480)
            .accessibilityHint("Dismisses this message")
            .task(id: text) { try? await Task.sleep(for: .seconds(5)); if !Task.isCancelled { close() } }
    }
}

struct CelebrationView: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    var item: Coach.Celebration
    var close: () -> Void
    @State private var beat = 0
    var sound: Chiptune.Sound {
        switch item.kind { case .level: .level; case .boss: .boss; case .chapter: .step; case .goal: .goal; case .perfect: .dayDone; case .streak, .rekindled, .restored: .level; case .bounty: .coin }
    }
    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture(perform: close)
            Confetti()
            VStack(spacing: 14) {
                Text(item.title).pixel(28, bold: true, Theme.accent).multilineTextAlignment(.center)
                TimelineView(.periodic(from: .now, by: 0.3)) { t in
                    let f = still ? 0 : Int(t.date.timeIntervalSinceReferenceDate / 0.3)
                    HStack(alignment: .bottom, spacing: 12) {
                        PixelImage(Villager.draw(game.profile.player, frame: f, cheer: f % 2 == 0)).frame(height: 126)
                        if case .boss(let id) = item.kind, let sprite = game.engine.trails.flatMap(\.chapters).first(where: { $0.id == id })?.boss?.sprite {
                            PixelImage(BossArt.draw(sprite, defeated: true)).frame(height: 104).rotationEffect(.degrees(80))
                        }
                        PixelImage(Villager.draw(game.profile.coach, frame: f + 1, cheer: f % 2 == 1)).frame(height: 126)
                    }
                }
                Text(item.text).pixel(18).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if item.coins > 0 { HStack(spacing: 4) { Text("+").pixel(20, bold: true); CoinLabel(coins: item.coins, size: 20) } }
                Button("Onward", action: close).buttonStyle(.pixel).keyboardShortcut(.defaultAction)
            }
            .framed(padding: 22).padding(24).frame(maxWidth: 420)
        }
        .onAppear { Sounds.shared.play(sound); beat += 1 }
        .sensoryFeedback(.success, trigger: beat)
        .accessibilityAddTraits(.isModal)
    }
}

/// Asks before a file replaces most of the routine.
struct AskAboutRoutine: ViewModifier {
    @Environment(Game.self) private var game
    @State private var asking: Game.PendingRoutine?
    func body(content: Content) -> some View {
        content
            .alert(asking.map { "Load “\($0.name)”?" } ?? "", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }), presenting: asking) { p in
                Button("Load it") { Task { await game.acceptRoutine() } }
                Button("Keep my current routine", role: .cancel) { Task { await game.declineRoutine() } }
            } message: { p in
                Text("This routine changes a lot: \(p.summary.text). It takes effect today. What you've already done keeps its XP" + (game.sync.folderName == nil ? "." : ", and a copy of your current routine is saved in Earlier Routines."))
            }
            .onChange(of: game.pendingRoutine?.id) { asking = game.pendingRoutine }
    }
}

#if DEBUG && os(macOS)
/// `-snap <file.png>` draws the window into a file and quits, for checking the Mac version
/// without screen recording. `-snapAfter` is how many seconds to wait first.
@MainActor enum Snapshot {
    static func take(_ music: () -> String) async {
        guard let path = Demo.argument("-snap") else { return }
        try? await Task.sleep(for: .seconds(Demo.argument("-snapAfter").flatMap { Double($0) } ?? 2.5))
        print("music playing:", music(), "| sounds:", Sounds.shared.played)
        guard let view = NSApp.windows.first(where: \.isVisible)?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        exit(0)
    }
}
#endif
