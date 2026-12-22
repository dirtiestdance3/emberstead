import SwiftUI

/// Every goal at a glance, and each one's trail.
struct TrailsView: View {
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    var wide: Bool
    /// The goal on screen, or nil for the overview.
    @State private var trail = Demo.argument("-goal")
    @State private var picked: String?
    @State private var adding = false
    @State private var editing: Trail?

    var body: some View {
        let story = game.state.story, goal = story.first { $0.id == trail }
        ScrollViewReader { scroll in
            Page(maxWidth: wide ? 980 : 720) {
                if story.count > 1 || goal == nil { chooser(story, goal?.id) }
                if let goal { page(goal, scroll) } else { overview(story) }
            }
        }
        .sheet(isPresented: $adding) { AddSheet(goalsOnly: true) }
        .sheet(item: $editing) { GoalEditor(original: $0) }
        .onAppear(perform: follow)
        .onChange(of: game.goalToShow) { follow() }
    }
    func follow() {
        guard let g = game.goalToShow else { return }
        trail = g.isEmpty ? nil : g; picked = nil; game.goalToShow = nil
    }

    func chooser(_ story: [GoalState], _ on: String?) -> some View {
        ScrollViewReader { row in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip("All goals", .map, on == nil) { trail = nil }.id("")
                    ForEach(story) { g in chip(g.trail.title, g.trail.face, g.id == on) { trail = g.id; picked = nil }.id(g.id) }
                }
            }
            .onAppear { row.scrollTo(on ?? "", anchor: .center) }
            .onChange(of: on) { withAnimation { row.scrollTo(on ?? "", anchor: .center) } }
        }
    }
    func chip(_ name: String, _ icon: Icon, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) { IconView(icon, size: 20); Text(name).pixel(16, bold: on, on ? Theme.cream : Theme.ink) }
                .padding(.horizontal, 10).frame(minHeight: 44).background { PixelRect().fill(on ? Theme.button : Theme.inset) }
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Overview

    /// Goals grouped by how far off they are, from this month to years away.
    @ViewBuilder func overview(_ story: [GoalState]) -> some View {
        HStack {
            SectionTitle("Your goals", note: story.isEmpty ? "" : "\(story.filter { $0.horizon == .finished }.count) of \(story.count) finished")
            Button { adding = true } label: { IconView(.plus, size: 22) }.buttonStyle(.pixel).accessibilityLabel("New goal")
        }
        if story.isEmpty { Text("Every goal becomes a trail. Start with something for this week, or something that takes years.").pixel(18).fixedSize(horizontal: false, vertical: true) }
        if !story.isEmpty, stage.practice == nil {
            Button { stage.startPractice() } label: {
                HStack(spacing: 10) {
                    IconView(.sun, size: 26)
                    VStack(alignment: .leading, spacing: 0) { Text("See how it plays out").pixel(17, bold: true); Text("A practice run through your goals, days at a time").pixel(15, Theme.soft).multilineTextAlignment(.leading) }
                    Spacer(minLength: 0)
                }
                .framed(Theme.inset, padding: 9).contentShape(Rectangle())
            }
            .buttonStyle(.plain).spot(.practice)
        }
        ForEach(GoalState.Horizon.allCases, id: \.self) { h in
            let list = story.filter { $0.horizon == h }.sorted { ($0.end ?? Day(.max), $0.id) < ($1.end ?? Day(.max), $1.id) }
            if !list.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) { Text(h.title).pixel(18, bold: true, Theme.accent); Text(h.note).pixel(14, Theme.soft); Rectangle().fill(Theme.edge).frame(height: 2) }
                let columns = wide ? [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)] : [GridItem(.flexible())]
                LazyVGrid(columns: columns, spacing: 12) { ForEach(list) { g in GoalRow(goal: g) { trail = g.id; picked = nil }.framed().spot(.goals, if: g.id == stage.walk?.goal) } }
            }
        }
    }

    // MARK: One goal

    @ViewBuilder func page(_ g: GoalState, _ scroll: ScrollViewProxy) -> some View {
        let current = g.chapters.first { $0.id == picked } ?? g.current ?? g.chapters[g.chapters.count - 1]
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(g.trail.title).pixel(22, bold: true).accessibilityAddTraits(.isHeader)
                if !g.trail.subtitle.isEmpty { Text(g.trail.subtitle).pixel(17, Theme.soft) }
                if g.chapters.count > 1 { Text("\(g.doneCount) of \(g.chapters.count) steps").pixel(15, Theme.soft) }
            }
            Spacer()
            Button("Edit goal") { editing = g.trail }.buttonStyle(.pixelQuiet)
        }
        if wide {
            HStack(alignment: .top, spacing: 18) { map(g, current); ChapterCard(chapter: current).id(current.id).frame(maxWidth: 380) }
        } else {
            VStack { ChapterCard(chapter: current).id(current.id) }.id("card")
            map(g, current) { withAnimation { scroll.scrollTo("card", anchor: .top) } }
        }
    }

    /// A place on the map. Goals with a single number get way-markers at each quarter.
    struct Stop: Identifiable { var id: String, title: String, note: String, done: Bool, boss: Boss?, chapter: String }
    func stops(_ g: GoalState) -> [Stop] {
        if g.chapters.count == 1, let c = g.chapters.first, c.chapter.goal != .tap, c.need != 0 {
            let start: Double = if case .amount(let s, _, _, _) = c.chapter.goal { s } else { 0 }
            // Small whole numbers can't be split into quarters.
            let parts = c.unit == "weeks" || c.unit == "days" || c.unit.isEmpty ? min(4, Int(abs(c.need - start))) : 4
            return (1...max(1, parts)).map { i in
                let last = i == parts, f = Double(i) / Double(max(1, parts)), v = start + (c.need - start) * f, whole = c.unit == "weeks" || c.unit == "days" || c.unit.isEmpty
                return Stop(id: "\(c.id)#\(i)", title: last ? c.chapter.title : quantity(whole ? v.rounded() : v, c.unit), note: last ? (c.finished ? "done" : c.date?.short ?? "") : "", done: c.finished || !last && c.progress >= f - 0.000_1, boss: last ? c.chapter.boss : nil, chapter: c.id)
            }
        }
        return g.chapters.map { c in Stop(id: c.id, title: c.chapter.title, note: c.finished ? "done" : c.status == .passed ? "missed" : c.date.map { $0.year == game.today.year ? $0.short : "\($0.short), \(String($0.year))" } ?? "", done: c.finished || c.status == .passed, boss: c.chapter.boss, chapter: c.id) }
    }

    func map(_ g: GoalState, _ current: ChapterState, tapped: @escaping () -> Void = {}) -> some View {
        let stops = stops(g), n = stops.count, h = TrailArt.height(n)
        let reached = stops.firstIndex { !$0.done } ?? n
        let bosses = Set(stops.indices.filter { stops[$0].boss != nil })
        let art = TrailCache.map(g.trail, n, reached, bosses, Season(game.today))
        return PixelImage(art)
            .overlay {
                GeometryReader { geo in
                    let k = geo.size.width / CGFloat(TrailArt.width)
                    ForEach(Array(stops.enumerated()), id: \.element.id) { i, s in
                        let p = TrailArt.stop(i, of: n, g.trail.layout ?? .winding), left = p.x > 90
                        Button { picked = s.chapter; tapped() } label: { label(s, left: left, on: s.chapter == current.id && (n == g.chapters.count || i == min(reached, n - 1))) }
                            .buttonStyle(.plain)
                            .frame(width: 88 * k, alignment: left ? .trailing : .leading)
                            .position(x: (CGFloat(p.x) + (left ? -58 : 58)) * k, y: CGFloat(p.y) * k)
                        if let boss = s.boss {
                            PixelImage(BossArt.draw(boss.sprite, defeated: s.done)).frame(width: 34 * k)
                                .position(x: CGFloat(p.x) * k, y: CGFloat(p.y - 17) * k).allowsHitTesting(false)
                        }
                        if i == min(reached, n - 1) {
                            PixelImage(Villager.draw(game.profile.player, frame: 0)).frame(width: 22 * k)
                                .position(x: CGFloat(p.x + (s.boss == nil ? 0 : left ? 24 : -24)) * k, y: CGFloat(p.y - 13) * k).allowsHitTesting(false)
                        }
                    }
                }
            }
            .aspectRatio(CGFloat(TrailArt.width) / CGFloat(h), contentMode: .fit)
            .framed(padding: 5)
    }
    func label(_ s: Stop, left: Bool, on: Bool) -> some View {
        VStack(alignment: left ? .trailing : .leading, spacing: 0) {
            Text(s.title).pixel(16, bold: true, on ? Theme.cream : Theme.ink).multilineTextAlignment(left ? .trailing : .leading).fixedSize(horizontal: false, vertical: true)
            if !s.note.isEmpty { Text(s.note).pixel(14, on ? Theme.cream : Theme.soft) }
        }
        .padding(.horizontal, 7).padding(.vertical, 4)
        .background { ZStack { PixelRect(step: 2).fill(Theme.frame); PixelRect(step: 2, inset: 2).fill(on ? Theme.button : Theme.card) } }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

@MainActor enum TrailCache {
    private static var key = "", art = PixelCanvas(1, 1)
    static func map(_ t: Trail, _ n: Int, _ reached: Int, _ bosses: Set<Int>, _ season: Season) -> PixelCanvas {
        let layout = t.layout ?? .winding, k = "\(t.theme?.rawValue ?? t.area.rawValue)\(layout)\(n)\(reached)\(bosses.sorted())\(season)"
        if k != key { key = k; art = TrailArt.draw(t.area, theme: t.theme, layout: layout, count: n, reached: reached, bosses: bosses, season: season) }
        return art
    }
}

struct ChapterCard: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    var chapter: ChapterState
    @State private var moving = false
    @State private var date = Date()

    var body: some View {
        let c = chapter
        VStack(alignment: .leading, spacing: 12) {
            if let boss = c.chapter.boss {
                HStack(alignment: .bottom, spacing: 14) {
                    TimelineView(.animation(minimumInterval: 0.5, paused: still || c.status == .done)) { t in
                        PixelImage(BossArt.draw(boss.sprite, frame: still ? 0 : Int(t.date.timeIntervalSinceReferenceDate * 2), defeated: c.status == .done), label: boss.name)
                    }
                    .frame(width: 118, height: 118)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(boss.name).pixel(20, bold: true, Theme.accent).fixedSize(horizontal: false, vertical: true)
                        Text(c.status == .done ? "Defeated" : "Health").pixel(15, Theme.soft)
                        PixelBar(value: c.bossHealth, fill: Color(hex: 0xC43D4B))
                        if c.status != .done { Text(c.detail).pixel(15, Theme.soft) }
                    }
                }
                if c.status != .done { Text(boss.taunt).pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true) }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(c.chapter.title).pixel(22, bold: true)
                Spacer()
                if let d = c.date { Text("\(d.short), \(String(d.year))").pixel(16, c.overdue ? Theme.accent : Theme.soft) }
            }
            if !c.chapter.summary.isEmpty { Text(c.chapter.summary).pixel(18).fixedSize(horizontal: false, vertical: true) }
            if c.status == .passed {
                Text("This one's time went by, and that's all right. The trail goes on.").pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true)
                Button("Count it anyway") { game.finish(c, true) }.buttonStyle(.pixelQuiet)
            } else if c.status != .done {
                if c.chapter.goal != .tap, !c.detail.isEmpty, c.chapter.boss == nil || c.chapter.boss?.needed ?? 0 > 0 {
                    PixelBar(value: c.progress)
                    Text(c.detail).pixel(16, Theme.soft)
                }
                if !c.note.isEmpty { Text(c.note).pixel(16, Theme.soft) }
                if c.pace != nil || c.date != nil {
                    HStack(spacing: 10) { if let p = c.pace { PaceTag(pace: p) }; if c.date != nil, !c.overdue { Text(c.when(game.today)).pixel(15, Theme.soft) } }
                }
                if !c.advice.isEmpty { Text(c.advice).pixel(16).fixedSize(horizontal: false, vertical: true) }
            }
            if !c.finished { AmountLog(step: c) }
            HStack(spacing: 12) {
                Label { Text("+\(c.chapter.xp) XP").pixel(17, bold: true) } icon: { IconView(.star, size: 22) }
                CoinLabel(coins: c.chapter.coins)
            }
            if c.overdue { Text("This date has passed. Mark it done, or move the date.").pixel(16, Theme.accent) }
            HStack {
                if c.chapter.goal == .tap {
                    if c.status == .done { Button("Not done yet") { game.finish(c, false) }.buttonStyle(.pixelQuiet) }
                    else { Button(c.chapter.boss == nil ? "Mark done" : "I did it!") { game.finish(c, true) }.buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C))) }
                }
                if c.status != .done && c.status != .passed && !fixedDate { Button("Move date") { date = (c.date ?? game.today).date(minute: 720); moving = true }.buttonStyle(.pixelQuiet) }
            }
            if moving {
                DatePicker(selection: $date, displayedComponents: .date) { Text("New date").pixel(17) }
                HStack { Button("Save") { game.move(c, to: Day(date)); moving = false }.buttonStyle(.pixel); Button("Cancel") { moving = false }.buttonStyle(.pixelQuiet) }
            }
        }
        .framed()
    }
    /// Steps that count quests between two dates are tied to those quests.
    var fixedDate: Bool { if case .quests(_, _, _, let to) = chapter.chapter.goal { to < Story.far } else { false } }
}
