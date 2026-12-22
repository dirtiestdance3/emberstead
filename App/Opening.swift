import SwiftUI

/// Keeps the descent and the living homestead ready between frames.
@MainActor final class OpeningScene {
    let descent: Descent, home: Homestead
    private var tick = Int.min, frame = PixelCanvas(1, 1)
    init(_ look: HomesteadLook) { descent = Descent(look); home = Homestead(look) }

    func draw(fall: Double, seconds: Double, width: Int, height: Int, player: Look, coach: Look?, cheer: Bool = false) -> PixelCanvas {
        let t = Int(seconds * 4)
        if t != tick || cheer { tick = t; frame = home.frame(t, player: player, coach: coach, cheer: cheer) }
        return descent.frame(fall: fall, tick: seconds, width: width, height: height, home: frame)
    }
}

/// The scene filling whatever space there is, in whole pixels.
struct SkyView: View {
    var scene: OpeningScene
    var fall: Double
    var seconds: Double
    var player: Look
    var coach: Look?
    var cheer = false
    var body: some View {
        GeometryReader { geo in
            let k = max(1, geo.size.width / 192, geo.size.height / 288)
            let w = max(1, Int((geo.size.width / k).rounded(.up))), h = max(1, Int((geo.size.height / k).rounded(.up)))
            PixelImage(scene.draw(fall: fall, seconds: seconds, width: w, height: h, player: player, coach: coach, cheer: cheer))
                .frame(width: CGFloat(min(w, 192)) * k, height: CGFloat(min(h, 288)) * k)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Plays over everything when the app opens: clouds, a quick fall, the cottage, the name.
struct OpeningView: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var reduced
    /// With Reduce Motion on, the clouds fade into the cottage instead of falling, unless you ask for the fall.
    @AppStorage("fullOpening") private var full = false
    var still: Bool { reduced && !full }
    var short: Bool
    var done: () -> Void
    @State private var scene: OpeningScene?
    @State private var began = Date()
    @State private var leaving = false

    /// Seconds in the clouds, falling, and at home before moving on.
    var times: (wait: Double, fall: Double, stay: Double) { short ? (0.2, 1.7, 0.7) : (0.9, 2.5, 1.5) }

    var body: some View {
        let t = times
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: scene == nil)) { now in
            let s = max(0, now.date.timeIntervalSince(began))
            let fall: Double = min(1, max(0, (s - t.wait) / t.fall))
            let name: Double = min(1, max(0, (fall - 0.86) / 0.14))
            let fade: Double = min(1, max(0, (fall - 0.1) / 0.5))
            ZStack {
                Color(hex: 0x3E78B8).ignoresSafeArea()
                if let scene {
                    let coach = game.profile.onboarded ? game.profile.coach : nil
                    SkyView(scene: scene, fall: still ? 0 : fall, seconds: still ? 0 : s, player: game.profile.player, coach: coach)
                    if still { SkyView(scene: scene, fall: 1, seconds: 0, player: game.profile.player, coach: coach).opacity(fade) }
                }
                Wordmark().opacity(name)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear { if scene == nil { scene = OpeningScene(HomesteadLook(game.state, minute: game.minute)); began = Date() } }
        .task {
            try? await Task.sleep(for: .seconds(t.wait + t.fall + t.stay))
            finish()
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Emberstead").accessibilityHint("Skips the opening").accessibilityAddTraits(.isButton)
    }
    func finish() { guard !leaving else { return }; leaving = true; done() }
}

struct Wordmark: View {
    var body: some View {
        VStack {
            Text("Emberstead").pixel(52, bold: true, Theme.cream).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 26).padding(.vertical, 8)
                .background { ZStack { PixelRect(step: 4).fill(Color(hex: 0x3A2226)); PixelRect(step: 4, inset: 4).fill(Theme.button) } }
            Spacer()
        }
        .padding(.top, 70).padding(.horizontal, 20)
    }
}

/// First steps, told over the homestead itself: who you are, who walks with you, and what
/// you want to do. The opening settles into this without a cut.
struct WelcomeView: View {
    enum Step: Int, CaseIterable { case title, you, coach, board, goals, ready }
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var step = Step.title
    @State private var name = ""
    @State private var coachName = "Bramble"
    @State private var coach = Look.defaultCoach
    @State private var player = Look.defaultPlayer
    @State private var reminders = true
    @State private var goals: [GoalDraft] = []
    @State private var scene: OpeningScene?
    @State private var joining = false
    @State private var drafting = false
    @State private var start = Game.Beginning.starter(.gentle)
    @State private var picking = false
    @State private var problem: String?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                TimelineView(.animation(minimumInterval: 0.25, paused: still)) { t in
                    if let scene { SkyView(scene: scene, fall: 1, seconds: seconds(t.date), player: player, coach: step.rawValue >= Step.coach.rawValue ? coach : nil, cheer: step == .ready) }
                }
                if step == .title { Wordmark() }
                panel.frame(maxWidth: 560).frame(maxHeight: panelHeight(geo.size.height)).padding(.horizontal, 10).padding(.bottom, 10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            if scene == nil { scene = OpeningScene(HomesteadLook(game.state, minute: game.minute)) }
            // `-startFile <path>` picks a routine file ahead of time, for testing.
            if game.isDemo, let path = Demo.argument("-startFile") { open(URL(fileURLWithPath: path)) }
        }
    }

    /// Leaves the homestead in view, unless the keyboard needs the room.
    func panelHeight(_ h: CGFloat) -> CGFloat? {
        if step == .title { return nil }
        return h < 560 ? h * 0.97 : h < 760 ? h * 0.74 : h * 0.66
    }
    func summary(_ g: GoalDraft) -> String {
        guard let d = g.date else { return g.measureText }
        return "\(g.measureText), by \(d.short), \(d.year)"
    }

    @ViewBuilder var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if step != .title {
                HStack {
                    Button { back() } label: { Text("‹").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Back")
                    Spacer()
                    HStack(spacing: 6) { ForEach(1..<Step.allCases.count, id: \.self) { i in Rectangle().fill(i <= step.rawValue ? Theme.button : Theme.edge).frame(width: 22, height: 8) } }
                        .accessibilityElement().accessibilityLabel("Step \(step.rawValue) of \(Step.allCases.count - 1)")
                    Spacer()
                    MusicButton()
                }
            }
            switch step {
            case .title:
                Text("Your goals, workouts, study and chores, turned into a homestead that grows when you show up.").pixel(19).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                next("Begin")
                Button("I already play on another device") { joining = true }.buttonStyle(PixelButton(fill: Theme.inset, text: Theme.ink, full: true))
                    .fileImporter(isPresented: $joining, allowedContentTypes: [.folder]) { r in if case .success(let url) = r { Task { await game.join(url) } } }
            case .you:
                Text("Who's moving in?").pixel(26, bold: true)
                scrolling { input("Your name", $name); LookOptions(look: player) { $0(&player) } }
                next("That's me")
            case .coach:
                Text("Meet your coach").pixel(26, bold: true)
                scrolling { input("Coach's name", $coachName); LookOptions(look: coach) { $0(&coach) } }
                next("Nice to meet you")
            case .board:
                Text("How should your days start?").pixel(26, bold: true)
                scrolling {
                    choice(.sprout, "A gentle start", "Five small daily habits. Change or remove any of them.", start == .starter(.gentle)) { start = .starter(.gentle); problem = nil }
                    choice(.plus, "An empty board", "Add your own as you go.", start == .starter(.empty)) { start = .starter(.empty); problem = nil }
                    choice(.scroll, "I have a routine file", fileName ?? "An assistant can write one for you.", fileName != nil) { picking = true }
                        .fileImporter(isPresented: $picking, allowedContentTypes: [.json, .plainText]) { r in if case .success(let u) = r { open(u) } }
                    if let problem { Text(problem).pixel(16, Theme.accent).fixedSize(horizontal: false, vertical: true) }
                }
                next("Continue")
            case .goals:
                Text(goals.isEmpty ? "What do you want to do?" : "Anything else?").pixel(26, bold: true)
                scrolling {
                    ForEach(Array(goals.enumerated()), id: \.offset) { i, g in
                        HStack(spacing: 10) {
                            IconView(g.icon, size: 26)
                            VStack(alignment: .leading, spacing: 0) { Text(g.title).pixel(17, bold: true).multilineTextAlignment(.leading); Text(summary(g)).pixel(14, Theme.soft) }
                            Spacer(minLength: 0)
                            Button { goals.remove(at: i) } label: { Text("×").pixel(18, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Remove \(g.title)")
                        }
                        .framed(Theme.inset, padding: 8)
                    }
                    Composer(goalsOnly: true, busy: { drafting = $0 }) { made in if case .goal(let g) = made { goals.append(g); drafting = false } }.id(goals.count)
                }
                // While a goal is half made, the only way on is to finish it or clear it.
                if !drafting { next(goals.isEmpty ? "Skip for now" : "Continue", quiet: goals.isEmpty) }
            case .ready:
                Text("Light the fire\(name.trimmingCharacters(in: .whitespaces).isEmpty ? "" : ", \(name.trimmingCharacters(in: .whitespaces))")").pixel(26, bold: true)
                scrolling {
                    rule(.scroll, "Finish quests", "Each one earns XP and coins, sized easy, medium or hard.")
                    rule(.flame, "Keep the fire lit", "A little of what the day asks for is enough. Rest tokens cover sick days and travel.")
                    rule(.map, "Follow your trails", "Every goal is a trail. Finishing quests walks you along it.")
                    Toggle(isOn: $reminders) { Text("Send me a few reminders a day").pixel(18) }
                }
                Button("Let's go", action: begin).buttonStyle(PixelButton(full: true)).keyboardShortcut(.defaultAction)
            }
        }
        .framed(padding: 16)
    }

    func seconds(_ d: Date) -> Double { still ? 0 : d.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000) }
    func scrolling<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ScrollView { VStack(alignment: .leading, spacing: 12) { content() }.frame(maxWidth: .infinity, alignment: .leading) }
    }
    func next(_ title: String, quiet: Bool = false) -> some View {
        Button(title) { go(1) }.buttonStyle(PixelButton(fill: quiet ? Theme.inset : Theme.button, text: quiet ? Theme.ink : Theme.cream, full: true))
    }
    func go(_ n: Int) { if let s = Step(rawValue: step.rawValue + n) { withAnimation { step = s } } }
    func back() { go(-1) }
    func begin() {
        let c = coachName.trimmingCharacters(in: .whitespaces)
        game.begin(start) { p in
            p.playerName = name.trimmingCharacters(in: .whitespaces); p.coachName = c.isEmpty ? "Bramble" : c
            p.coach = coach; p.player = player; p.reminders = reminders
        }
        for g in goals { game.add(g) }
    }
    func input(_ title: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).pixel(16, Theme.soft)
            TextField(title, text: text).textFieldStyle(.plain).font(Theme.font(20, bold: true)).foregroundStyle(Theme.ink).padding(12).background { PixelRect().fill(Theme.paper) }
        }
    }
    var fileName: String? { if case .file(let n, _) = start { n } else { nil } }
    /// Reads a routine file and says right away if anything in it is wrong.
    func open(_ url: URL) {
        let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url), let text = String(data: d, encoding: .utf8) else { problem = "That file couldn't be opened."; return }
        do { let r = try RoutineSync.load(text, journal: game.journal, today: game.today); start = .file(name: r.name, text: text); problem = nil; for case .profile(let p) in r.entries { reminders = p.reminders } }
        catch let p as Routine.Problems { problem = "That file can't be used yet. \(p.list[0])" }
        catch { problem = "That file can't be used." }
    }
    func choice(_ icon: Icon, _ title: String, _ text: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: 12) {
                IconView(icon, size: 30)
                VStack(alignment: .leading, spacing: 2) { Text(title).pixel(18, bold: true); Text(text).pixel(15, Theme.soft).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                Spacer(minLength: 0)
                if on { IconView(.check, size: 24) }
            }
            .framed(on ? Theme.card : Theme.inset, border: on ? Theme.button : Theme.frame, padding: 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    func rule(_ icon: Icon, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconView(icon, size: 30)
            VStack(alignment: .leading, spacing: 2) { Text(title).pixel(18, bold: true); Text(text).pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true) }
        }
    }
}
