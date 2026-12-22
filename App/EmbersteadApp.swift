import SwiftUI

@main
struct EmbersteadApp: App {
    @State private var game = Game()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(game)
                .task { await game.wake() }
                .onChange(of: phase) { _, new in if new == .active { Task { await game.wake() } } }
                .tint(Theme.accent)
        }
        #if os(macOS)
        .defaultSize(width: 1080, height: 820)
        #endif
    }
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
    @Environment(\.scenePhase) private var phase
    @State private var tab = Demo.argument("-tab").flatMap(Tab.init(rawValue:)) ?? .today

    var body: some View {
        pages
            .background(Theme.paper.ignoresSafeArea())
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
    var pages: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 760
            Group {
                if !game.profile.onboarded { WelcomeView() }
                else if wide {
                    HStack(spacing: 0) { SideBar(tab: $tab); screen(wide: true) }
                } else {
                    VStack(spacing: 0) { screen(wide: false); BottomBar(tab: $tab) }
                }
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
            Text("Emberstead").pixel(26, bold: true, Theme.accent).padding(.horizontal, 10).padding(.vertical, 12)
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
            .framed(Theme.inset)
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
