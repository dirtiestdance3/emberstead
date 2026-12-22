import SwiftUI

extension Cottage.Place {
    var icon: Icon { switch self { case .garden: .sprout; case .coop: .food; case .pond: .wave; case .yard: .flame; case .coach: .heart } }
}

/// How the cottage is doing, and what helps.
struct HealthStrip: View {
    @Environment(Game.self) private var game
    var body: some View {
        let g = game.state
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconView(.heart, size: 24)
                Text("Cottage").pixel(17, bold: true)
                Spacer(minLength: 4)
                Text(Vigor.word(g.gloom)).pixel(16, bold: true, g.gloom == 0 ? Theme.good : Theme.accent)
            }
            PixelBar(value: Double(g.health) / 100, fill: g.gloom == 0 ? Theme.leaf : g.gloom == 1 ? Theme.gold : Theme.button)
            if let hint { Text(hint).pixel(15, Theme.soft).fixedSize(horizontal: false, vertical: true) }
        }
        .framed(border: g.gloom > 0 ? Theme.button : Theme.frame)
        .accessibilityElement(children: .ignore).accessibilityLabel("Cottage health").accessibilityValue("\(Vigor.word(g.gloom)), \(g.health) percent. \(hint ?? "")")
    }
    var hint: String? {
        let g = game.state
        if !g.late.isEmpty, g.health >= 100 - g.late.count * 10 { return g.late.count == 1 ? "\(g.late[0].chapter.title) is late and holds it back. Finish it or move its date." : "\(g.late.count) late goals hold it back. Finish them or move their dates." }
        if g.gloom == 0 { return nil }
        return g.todaySummary.status == .kept ? "Healing. Keep today going, and do it again tomorrow." : "Work on your goals to bring it back. Today's minimum gives it a big lift."
    }
}

/// Energy left for today, as a row of bolts.
struct EnergyRow: View {
    @Environment(Game.self) private var game
    var body: some View {
        let e = game.state.cottage.energy
        HStack(spacing: 8) {
            Text("Energy").pixel(17, bold: true)
            if e == 0 { Text("All spent").pixel(16, Theme.soft) }
            else { HStack(spacing: -3) { ForEach(0..<e, id: \.self) { _ in IconView(.bolt, size: 22) } } }
            Spacer(minLength: 4)
            Text("+1 per quest").pixel(15, Theme.soft)
        }
        .framed(Theme.inset, padding: 9)
        .accessibilityElement(children: .ignore).accessibilityLabel("Energy").accessibilityValue("\(e). Each finished quest adds one.")
    }
}

/// The homestead you can touch: tap a place and look after it.
struct CottageScene: View {
    struct Prize: Equatable { var find: Find?; var text: String; let id = UUID() }
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var at = Demo.argument("-place").flatMap(Cottage.Place.init(rawValue:))
    @State private var prize: Prize?

    var body: some View {
        let c = game.state.cottage
        SceneView()
            .overlay {
                GeometryReader { geo in
                    let k = geo.size.width / CGFloat(Homestead.width)
                    ForEach(Cottage.Place.allCases) { p in
                        let a = p.area, wants = c.wants(p)
                        Button { withAnimation(.easeOut(duration: 0.15)) { at = at == p ? nil : p } } label: {
                            Rectangle().fill(Color.white.opacity(0.001))
                                .overlay { if at == p { Rectangle().strokeBorder(Theme.gold, lineWidth: 3) } }
                                .overlay(alignment: .top) { if wants && at != p { Marker(icon: p.icon).offset(y: -26) } }
                        }
                        .buttonStyle(.plain)
                        .frame(width: CGFloat(a.w) * k, height: CGFloat(a.h) * k)
                        .position(x: (CGFloat(a.x) + CGFloat(a.w) / 2) * k, y: (CGFloat(a.y) + CGFloat(a.h) / 2) * k)
                        .accessibilityLabel(p.title).accessibilityValue(wants ? "Something to do" : "")
                    }
                    // Statues of goals you've reached. Tap one to see that day again.
                    ForEach(Array(game.state.monuments.suffix(Homestead.monumentPlaces).enumerated()), id: \.element.id) { i, g in
                        let a = Homestead.monumentArea(i)
                        Button { game.finaleAgain = g.id } label: { Rectangle().fill(Color.white.opacity(0.001)) }
                            .buttonStyle(.plain).frame(width: CGFloat(a.w) * k, height: CGFloat(a.h) * k)
                            .position(x: (CGFloat(a.x) + CGFloat(a.w) / 2) * k, y: (CGFloat(a.y) + CGFloat(a.h) / 2) * k)
                            .accessibilityLabel("Statue: \(g.trail.title)")
                    }
                }
            }
            // The panel sits over the sky, so what you're tending stays in view.
            .overlay(alignment: .top) { if let at { panel(at).padding(8).transition(.move(edge: .top).combined(with: .opacity)) } }
            .overlay { if let prize { PrizeView(prize: prize).id(prize.id).transition(.scale.combined(with: .opacity)).allowsHitTesting(false) } }
            .task(id: prize) {
                guard prize != nil else { return }
                try? await Task.sleep(for: .seconds(1.9))
                if !Task.isCancelled { withAnimation { prize = nil } }
            }
            .clipped()
    }

    @ViewBuilder func panel(_ p: Cottage.Place) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                IconView(p.icon, size: 22); Text(p == .coach ? game.profile.coachName : p.title).pixel(18, bold: true)
                Spacer()
                Button { withAnimation(.easeOut(duration: 0.15)) { at = nil } } label: { Text("×").pixel(20, bold: true).frame(width: 34, height: 28).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Close")
            }
            switch p {
            case .garden: GardenPanel(act: act)
            case .coop: coop
            case .pond: PondPanel(act: act) { show(nil, "It got away. There's always the next one.") }
            case .yard: yard
            case .coach: coach
            }
        }
        .framed(padding: 10)
    }
    var tired: some View { Text("Out of energy. Finish a quest to get more.").pixel(15, Theme.accent).fixedSize(horizontal: false, vertical: true) }

    @ViewBuilder var coop: some View {
        let c = game.state.cottage
        if c.fed { Text("The hens are fed and happy. Come back tomorrow.").pixel(16, Theme.soft) }
        else {
            Text("Scatter some grain and see what they've laid.").pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true)
            if c.energy == 0 { tired } else { EnergyButton("Feed the hens") { act(.feed, "") } }
        }
    }
    @ViewBuilder var yard: some View {
        let c = game.state.cottage
        if c.stoked && c.weeds == 0 { Text("Swept, stoked and tidy.").pixel(16, Theme.soft) }
        else if c.energy == 0 { tired }
        HStack(spacing: 8) {
            if !c.stoked { EnergyButton("Stoke the fire") { act(.stoke, "The fire crackles up.") }.disabled(c.energy == 0) }
            if c.weeds > 0 { EnergyButton("Pull weeds (\(c.weeds))") { act(.weed, "One less weed.") }.disabled(c.energy == 0) }
        }
        if game.state.gloom > 0 { Text("Chores help the cottage a little. Your quests help it a lot.").pixel(14, Theme.soft).fixedSize(horizontal: false, vertical: true) }
    }
    @ViewBuilder var coach: some View {
        if let w = game.state.cottage.wish {
            let what = w.need == 1 ? (("AEIOU".contains(w.find.name.first ?? "x") ? "an " : "a ") + w.find.name.lowercased()) : "\(w.need) of \(w.find.name.lowercased())"
            HStack(alignment: .top, spacing: 10) {
                PixelImage(FindArt.draw(w.find.id)).frame(width: 44, height: 44)
                Text(w.granted ? "That was just what I wanted. I'll think of something new on Monday." : "This week I'm wishing for \(what). You've brought \(min(w.have, w.need)) of \(w.need).").pixel(16).fixedSize(horizontal: false, vertical: true)
            }
            if !w.granted {
                Button("Here you go: +\(Cottage.wishCoins) coins") { act(.wish, "\(game.profile.coachName) is delighted!") }.buttonStyle(.pixel).disabled(w.have < w.need)
            }
        }
    }

    func act(_ a: Cottage.Act, _ text: String) {
        guard let done = game.tend(a) else { return }
        if let f = done.find { show(f, "") } else if !text.isEmpty { show(nil, text) }
    }
    func show(_ f: Find?, _ text: String) { withAnimation(.spring(duration: 0.3)) { prize = Prize(find: f, text: text) } }
}

/// A button that says it costs one energy.
struct EnergyButton: View {
    var title: String
    var action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View {
        Button(action: action) { HStack(spacing: 4) { Text(title); IconView(.bolt, size: 18) } }
            .buttonStyle(.pixel).accessibilityLabel(title).accessibilityHint("Uses one energy")
    }
}

/// Bobs over a place that has something to do.
struct Marker: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var icon: Icon
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.12, paused: still)) { t in
            IconView(icon, size: 18).padding(5)
                .background { ZStack { PixelRect(step: 2).fill(Color(hex: 0x43261D)); PixelRect(step: 2, inset: 2).fill(Theme.cream) } }
                .offset(y: still ? 0 : 3 * sin(t.date.timeIntervalSinceReferenceDate * 3))
        }
        .accessibilityHidden(true)
    }
}

struct PrizeView: View {
    var prize: CottageScene.Prize
    var body: some View {
        VStack(spacing: 6) {
            if let f = prize.find {
                PixelImage(FindArt.draw(f.id)).frame(width: 84, height: 84)
                Text(f.name).pixel(20, bold: true)
                HStack(spacing: 8) { Text(f.rarity.title).pixel(15, f.rarity == .common ? Theme.soft : Theme.accent); HStack(spacing: 2) { Text("+").pixel(17, bold: true); CoinLabel(coins: f.coins) } }
            } else { Text(prize.text).pixel(18, bold: true).multilineTextAlignment(.center) }
        }
        .framed(padding: 14).frame(maxWidth: 260)
    }
}

/// Four plots of your own. Water once a day, and pick when it's ready.
struct GardenPanel: View {
    @Environment(Game.self) private var game
    var act: (Cottage.Act, String) -> Void
    @State private var planting: Int?

    var body: some View {
        let g = game.state, c = g.cottage
        if let i = planting, c.plots[i] == nil {
            Text("What goes in?").pixel(16, Theme.soft)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Cottage.crops) { f in
                        let open = f.level <= g.level.number
                        Button { act(.plant(plot: i, crop: f.id), ""); planting = nil } label: {
                            VStack(spacing: 1) {
                                PixelImage(FindArt.draw(f.id, hidden: !open)).frame(width: 40, height: 40)
                                Text(f.name).pixel(14, bold: true)
                                Text(open ? "\(f.waters) waterings" : "Level \(f.level)").pixel(12, Theme.soft)
                            }
                            .frame(width: 84, height: 82).background { PixelRect(step: 2).fill(Theme.inset) }.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).disabled(!open).opacity(open ? 1 : 0.6).accessibilityLabel(open ? "Plant \(f.name)" : "\(f.name), from level \(f.level)")
                    }
                }
            }
        } else {
            HStack(spacing: 6) { ForEach(c.plots.indices, id: \.self) { i in plot(i, c.plots[i], energy: c.energy) } }
            Text(note(g)).pixel(14, g.gloom >= 2 ? Theme.accent : Theme.soft).fixedSize(horizontal: false, vertical: true)
        }
    }
    func note(_ g: GameState) -> String {
        if g.gloom >= 2 { return "The ground is worn out. Perk the cottage up before you pick anything." }
        if g.cottage.energy == 0, g.cottage.plots.contains(where: { !($0?.wateredToday ?? true) && !($0?.ready ?? true) }) { return "Out of energy. Finish a quest to water." }
        return "Plant for free, water once a day, then pick it for coins."
    }
    func plot(_ i: Int, _ p: Cottage.Plot?, energy: Int) -> some View {
        let word = p == nil ? "Plant" : p!.ready ? "Pick" : p!.wateredToday ? "Watered" : "Water"
        let off = p.map { $0.ready ? game.state.gloom >= 2 : $0.wateredToday || energy == 0 } ?? false
        return Button {
            guard let p else { planting = i; return }
            act(p.ready ? .harvest(plot: i) : .water(plot: i), "")
        } label: {
            VStack(spacing: 2) {
                if let p { PixelImage(FindArt.draw(p.crop.id)).frame(width: 34, height: 34).opacity(p.ready ? 1 : 0.55); PixelBar(value: Double(p.waters) / Double(p.crop.waters), fill: Theme.leaf, height: 9) }
                else { IconView(.plus, size: 30).frame(height: 45) }
                Text(word).pixel(14, bold: !off, off ? Theme.soft : p?.ready == true ? Theme.accent : Theme.ink)
            }
            .padding(6).frame(maxWidth: .infinity, minHeight: 74).background { PixelRect(step: 2).fill(p?.ready == true ? Theme.gold : Theme.inset) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(off).accessibilityLabel("Plot \(i + 1)").accessibilityValue(p.map { "\($0.crop.name), \($0.waters) of \($0.crop.waters) waterings, \(word)" } ?? "Empty, Plant")
    }
}

/// Fishing: stop the float in the green. Dead center brings up something better.
struct PondPanel: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    var act: (Cottage.Act, String) -> Void
    var missed: () -> Void
    @State private var began: Date?
    @State private var spot = 0.5

    var body: some View {
        let c = game.state.cottage, left = Cottage.castsADay - c.casts
        if let began {
            TimelineView(.animation) { t in Water(at: PondPanel.float(t.date.timeIntervalSince(began), slow: still), spot: spot) }.frame(height: 34)
            Button("Reel it in!") { reel(PondPanel.float(Date().timeIntervalSince(began), slow: still)) }.buttonStyle(PixelButton(full: true)).keyboardShortcut(.defaultAction)
        } else if left == 0 { Text("The fish have had enough of you today.").pixel(16, Theme.soft) }
        else {
            Text(Season(game.today) == .winter ? "There's a hole in the ice. Stop the float in the green." : "Stop the float in the green. The middle brings up something better.").pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true)
            if c.energy == 0 { Text("Out of energy. Finish a quest to get more.").pixel(15, Theme.accent) }
            else { HStack(spacing: 10) { EnergyButton("Cast a line") { spot = .random(in: 0.22...0.78); began = Date() }; Text("\(left) left today").pixel(15, Theme.soft) } }
        }
    }
    /// Back and forth, from 0 to 1.
    static func float(_ t: Double, slow: Bool) -> Double { let x = (t / (slow ? 2.6 : 1.3)).truncatingRemainder(dividingBy: 2); return x < 1 ? x : 2 - x }
    func reel(_ at: Double) {
        let off = abs(at - spot), quality = off < 0.05 ? 2 : off < 0.15 ? 1 : 0
        began = nil
        act(.cast(quality: quality), ""); if quality == 0 { missed() }
    }
    struct Water: View {
        var at: Double, spot: Double
        var body: some View {
            GeometryReader { geo in
                let w = geo.size.width - 8, h = geo.size.height
                ZStack(alignment: .leading) {
                    PixelRect(step: 2).fill(Color(hex: 0x43261D)); PixelRect(step: 1, inset: 3).fill(Color(hex: 0x5698CC))
                    Rectangle().fill(Color(hex: 0x5B9C48)).frame(width: w * 0.3, height: h - 8).offset(x: 4 + w * (spot - 0.15))
                    Rectangle().fill(Theme.gold).frame(width: w * 0.1, height: h - 8).offset(x: 4 + w * (spot - 0.05))
                    VStack(spacing: 0) { Rectangle().fill(Color(hex: 0xE2523A)).frame(width: 10, height: h / 2 - 2); Rectangle().fill(Color.white).frame(width: 10, height: h / 2 - 2) }
                        .overlay { Rectangle().strokeBorder(Color(hex: 0x43261D), lineWidth: 2) }.offset(x: w * at - 1)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// Everything grown, caught and gathered so far.
struct BookView: View {
    @Environment(Game.self) private var game
    var body: some View {
        let book = game.state.cottage.book, all = Cottage.finds
        VStack(alignment: .leading, spacing: 14) {
            if !game.state.monuments.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Goals reached").pixel(17, bold: true, Theme.accent)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                        ForEach(game.state.monuments.reversed()) { g in
                            Button { game.finaleAgain = g.id } label: {
                                VStack(spacing: 4) {
                                    PixelImage(Homestead.monument(g.trail.face.rawValue)).frame(width: 57, height: 81)
                                    Text(g.trail.title).pixel(15, bold: true).multilineTextAlignment(.center).lineLimit(2)
                                    Text(game.engine.tale(of: g).reached.short).pixel(13, Theme.soft)
                                }
                                .padding(8).frame(maxWidth: .infinity, minHeight: 140).background { PixelRect().fill(Theme.card) }.contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityLabel("\(g.trail.title), reached").accessibilityHint("Shows that day again")
                        }
                    }
                }
            }
            SectionTitle("The cottage book", note: "\(all.filter { book[$0.id] != nil }.count) of \(all.count) found")
            section("Grown", all.filter(\.isCrop), book); section("Caught", all.filter(\.isFish), book); section("Gathered", all.filter { !$0.isCrop && !$0.isFish }, book)
        }
    }
    func section(_ title: String, _ list: [Find], _ book: [String: Int]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).pixel(17, bold: true, Theme.accent)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 8)], spacing: 8) {
                ForEach(list) { f in
                    let n = book[f.id] ?? 0
                    VStack(spacing: 2) {
                        PixelImage(FindArt.draw(f.id, hidden: n == 0)).frame(width: 52, height: 52)
                        Text(n == 0 ? "?" : f.name).pixel(15, bold: true).lineLimit(1).minimumScaleFactor(0.8)
                        Text(n == 0 ? hint(f) : "\(n) so far").pixel(13, Theme.soft)
                    }
                    .padding(.vertical, 8).frame(maxWidth: .infinity).background { PixelRect().fill(n == 0 ? Theme.inset : Theme.card) }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
    func hint(_ f: Find) -> String { f.isCrop && f.level > game.state.level.number ? "Level \(f.level)" : f.season.map { "In \($0.rawValue)" } ?? f.rarity.title }
}

/// What greets you when the cottage has gone downhill: the scene as it is, and the coach.
struct SetbackView: View {
    @Environment(Game.self) private var game
    var close: () -> Void
    var body: some View {
        let word = Coach.setback(game.state)
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            ViewThatFits(in: .vertical) { card(word); ScrollView { card(word) } }
        }
        .accessibilityAddTraits(.isModal)
    }
    func card(_ word: (title: String, text: String)) -> some View {
            VStack(spacing: 14) {
                SceneView(crop: true).framed(padding: 5).accessibilityHidden(true)
                Text(word.title).pixel(26, bold: true, Theme.accent).multilineTextAlignment(.center)
                HStack(alignment: .top, spacing: 10) {
                    PixelImage(Villager.draw(game.profile.coach).cropped(0, 0, 26, 24)).frame(width: 56)
                    Text(word.text).pixel(17).fixedSize(horizontal: false, vertical: true)
                }
                HealthStrip()
                Button("Let's put it right", action: close).buttonStyle(PixelButton(full: true)).keyboardShortcut(.defaultAction)
            }
            .framed(padding: 16).padding(16).frame(maxWidth: 460)
    }
}
