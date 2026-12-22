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
    case today, calendar, trails, homestead, coach
    var id: String { rawValue }
    var title: String {
        switch self { case .today: "Today"; case .calendar: "Calendar"; case .trails: "Trails"; case .homestead: "Homestead"; case .coach: "Coach" }
    }
    var icon: Icon {
        switch self { case .today: .scroll; case .calendar: .calendar; case .trails: .map; case .homestead: .house; case .coach: .shirt }
    }
}

struct RootView: View {
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    @Environment(\.scenePhase) private var phase
    @State private var tab = Demo.argument("-tab").flatMap(Tab.init(rawValue:)) ?? .today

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
                            stage.walk = nil; tab = .today; game.finishTour(whole)
                        }
                    }
                }
            }
            .overlay { if game.setback, stage.opening == .none, stage.walk == nil { SetbackView { game.faceSetback(); tab = .today } } }
            .task(id: firstGoal) {
                // The first goal is made: once the sheet is out of the way, the coach steps in.
                guard let g = firstGoal else { return }
                try? await Task.sleep(for: .seconds(0.9))
                if !Task.isCancelled { stage.showAround(game, goal: game.state.story.first { $0.id == g }) }
            }
            .onChange(of: stage.walk?.at) { follow() }
            // `-tour 5` opens on the fifth stop, for screenshots.
            .onAppear { if game.isDemo, let n = Demo.argument("-tour").flatMap({ Int($0) }) { stage.showAround(game, goal: nil); if var w = stage.walk { w.at = min(max(0, n - 1), w.stops.count - 1); stage.walk = w } } }
            .overlay { if let c = game.celebrations.first { CelebrationView(item: c) { game.celebrations.removeFirst() } } }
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
            .onChange(of: game.goalToShow) { if game.goalToShow != nil { tab = .trails } }
            .modifier(AskAboutRoutine())
    }
    /// The goal that starts the tour, when it's time for one.
    var firstGoal: String? {
        guard game.profile.onboarded, !game.profile.toured, stage.opening == .none, stage.practice == nil, stage.walk == nil, game.celebrations.isEmpty, !game.setback else { return nil }
        return game.state.story.last { $0.id.hasPrefix("goal.") }?.id
    }
    func follow() {
        guard let t = stage.walk.flatMap({ Tab(rawValue: $0.stop.tab) }) else { return }
        if t == .trails { game.goalToShow = "" }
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
                } else { screen(wide: false); BottomBar(tab: $tab) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    @ViewBuilder func screen(wide: Bool) -> some View {
        Group {
            switch tab {
            case .today: TodayView(wide: wide)
            case .calendar: CalendarView(wide: wide)
            case .trails: TrailsView(wide: wide)
            case .homestead: HomesteadView(wide: wide)
            case .coach: CoachView(wide: wide)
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
            VStack(alignment: .leading, spacing: 8) {
                HStack { IconView(.flame, size: 24); Text("\(game.state.streak)-day streak").pixel(16, bold: true) }
                CoinLabel(coins: game.state.coins)
                Text("Level \(game.state.level.number)").pixel(16)
                PixelBar(value: game.state.level.fraction, fill: Theme.gold)
            }
            .framed(Theme.inset).spot(.stats)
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
    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture(perform: close)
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
        print("music playing:", music())
        guard let view = NSApp.windows.first(where: \.isVisible)?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        exit(0)
    }
}
#endif
