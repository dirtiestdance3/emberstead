import SwiftUI

/// Everything about one goal: the step you're on, its trail, and a way to change it.
struct GoalPage: View {
    @Environment(Game.self) private var game
    var goal: GoalState
    var back: String
    var close: () -> Void
    @State private var picked: String?
    @State private var editing: Trail?

    var body: some View {
        let g = goal
        let current = g.chapters.first { $0.id == picked } ?? g.current ?? g.chapters[g.chapters.count - 1]
        HStack {
            Button(action: close) { HStack(spacing: 6) { Text("‹").pixel(20, bold: true); Text(back) } }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction).accessibilityLabel("Back to \(back)")
            Spacer()
            Button("Edit") { editing = g.trail }.buttonStyle(.pixelQuiet).accessibilityLabel("Edit goal")
        }
        .sheet(item: $editing) { GoalEditor(original: $0) }
        HStack(spacing: 10) {
            IconView(g.trail.face, size: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(g.trail.title).pixel(24, bold: true).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if !g.trail.subtitle.isEmpty { Text(g.trail.subtitle).pixel(16, Theme.soft) }
            }
        }
        ChapterCard(chapter: current).id(current.id)
        if let w = g.trail.woop?.tidy { WoopCard(woop: w) }
        else if g.horizon != .finished { Button("Plan for when it gets hard") { editing = g.trail }.buttonStyle(.pixelQuiet).accessibilityHint("Add an outcome, an obstacle and a plan") }
        map(g, current)
        if g.horizon != .finished {
            SectionTitle("Tasks")
            TaskGroups(filter: .goal(g.id))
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

    func map(_ g: GoalState, _ current: ChapterState) -> some View {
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
                        Button { picked = s.chapter } label: { label(s, left: left, on: s.chapter == current.id && (n == g.chapters.count || i == min(reached, n - 1))) }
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

/// The outcome, and what to do when the obstacle turns up. Parts left empty don't show.
struct WoopCard: View {
    var woop: Woop
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("For when it gets hard").pixel(18, bold: true).accessibilityAddTraits(.isHeader)
            part("If", woop.obstacle)
            part("Then I'll", woop.plan)
            part("Because then", woop.outcome)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .framed()
    }
    @ViewBuilder func part(_ name: String, _ text: String) -> some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(name).pixel(15, Theme.soft)
                Text(text).pixel(18).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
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
    @State private var more = false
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
            if !c.finished { AmountLog(step: c, typed: more) }
            if c.overdue { Text("This date has passed. Mark it done, or move the date.").pixel(16, Theme.accent) }
            HStack {
                if c.chapter.goal == .tap {
                    if c.status == .done { Button("Not done yet") { game.finish(c, false) }.buttonStyle(.pixelQuiet) }
                    else { Button(c.chapter.boss == nil ? "Mark done" : "I did it!") { game.finish(c, true) }.buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C))) }
                }
                if !c.finished { Spacer(minLength: 0); Button(more ? "Less" : "More") { withAnimation(.snappy) { more.toggle() } }.buttonStyle(.pixelQuiet) }
            }
            if more {
                HStack(spacing: 12) {
                    Label { Text("+\(c.chapter.xp) XP").pixel(17, bold: true) } icon: { IconView(.star, size: 22) }
                    CoinLabel(coins: c.chapter.coins)
                    Spacer(minLength: 0)
                    if c.status != .done && c.status != .passed && !fixedDate { Button("Move date") { date = (c.date ?? game.today).date(minute: 720); moving = true }.buttonStyle(.pixelQuiet) }
                }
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
