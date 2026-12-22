import SwiftUI

struct TrailsView: View {
    @Environment(Game.self) private var game
    var wide: Bool
    @State private var trail = "road"
    @State private var picked: String?

    var body: some View {
        let story = game.engine.story()
        if let t = story.first(where: { $0.trail.id == trail }) ?? story.first, !t.chapters.isEmpty { page(story, t) }
        else {
            Page {
                SectionTitle("No trails yet")
                Text("Goals become trails here. Add them to the \"goals\" part of your routine file. The guide next to it shows how.").pixel(18).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    func page(_ story: [(trail: Trail, chapters: [ChapterState])], _ t: (trail: Trail, chapters: [ChapterState])) -> some View {
        let current = t.chapters.first { $0.id == picked } ?? t.chapters.first { $0.status == .current } ?? t.chapters[t.chapters.count - 1]
        return ScrollViewReader { scroll in
            Page(maxWidth: wide ? 980 : 720) {
                if story.count > 1 { chooser(story.map(\.trail), t.trail.id) }
                SectionTitle(t.trail.title, note: "\(t.chapters.filter { $0.status == .done }.count) of \(t.chapters.count)")
                Text(t.trail.subtitle).pixel(17, Theme.soft)
                if wide {
                    HStack(alignment: .top, spacing: 18) { map(t.trail, t.chapters, current); ChapterCard(chapter: current).frame(maxWidth: 380) }
                } else {
                    ChapterCard(chapter: current).id("card")
                    map(t.trail, t.chapters, current) { withAnimation { scroll.scrollTo("card", anchor: .top) } }
                }
            }
        }
    }

    /// A few goals fit in one row by area. More of them, or two in the same area, scroll.
    @ViewBuilder func chooser(_ trails: [Trail], _ on: String) -> some View {
        let short = Set(trails.map(\.area)).count == trails.count
        let pick = Binding(get: { on }, set: { trail = $0; picked = nil })
        if trails.count <= 3 && (wide || short) {
            PixelSegments(options: trails.map { ($0.id, wide ? $0.title : $0.area.title) }, selection: pick)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(trails) { t in
                        Button { pick.wrappedValue = t.id } label: {
                            HStack(spacing: 5) { IconView(Icon(t.area), size: 20); Text(t.title).pixel(16, bold: t.id == on, t.id == on ? Theme.cream : Theme.ink) }
                                .padding(.horizontal, 10).frame(minHeight: 44).background { PixelRect().fill(t.id == on ? Theme.button : Theme.inset) }
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(t.id == on ? .isSelected : [])
                    }
                }
            }
        }
    }

    func map(_ trail: Trail, _ chapters: [ChapterState], _ current: ChapterState, tapped: @escaping () -> Void = {}) -> some View {
        let n = chapters.count, h = TrailArt.height(n)
        let reached = chapters.firstIndex { $0.status != .done } ?? n
        let bosses = Set(chapters.indices.filter { chapters[$0].chapter.boss != nil })
        let art = TrailCache.map(trail.scenery, n, reached, bosses, Season(game.today))
        return PixelImage(art)
            .overlay {
                GeometryReader { geo in
                    let k = geo.size.width / CGFloat(TrailArt.width)
                    ForEach(Array(chapters.enumerated()), id: \.element.id) { i, c in
                        let p = TrailArt.stop(i, of: n), left = p.x > 90
                        Button { picked = c.id; tapped() } label: { label(c, left: left, on: c.id == current.id) }
                            .buttonStyle(.plain)
                            .frame(width: 88 * k, alignment: left ? .trailing : .leading)
                            .position(x: (CGFloat(p.x) + (left ? -58 : 58)) * k, y: CGFloat(p.y) * k)
                        if let boss = c.chapter.boss {
                            PixelImage(BossArt.draw(boss.sprite, defeated: c.status == .done)).frame(width: 34 * k)
                                .position(x: CGFloat(p.x) * k, y: CGFloat(p.y - 17) * k).allowsHitTesting(false)
                        }
                        if i == min(reached, n - 1) {
                            PixelImage(Villager.draw(game.profile.player, frame: 0)).frame(width: 22 * k)
                                .position(x: CGFloat(p.x + (c.chapter.boss == nil ? 0 : left ? 24 : -24)) * k, y: CGFloat(p.y - 13) * k).allowsHitTesting(false)
                        }
                    }
                }
            }
            .aspectRatio(CGFloat(TrailArt.width) / CGFloat(h), contentMode: .fit)
            .framed(padding: 5)
    }
    func label(_ c: ChapterState, left: Bool, on: Bool) -> some View {
        VStack(alignment: left ? .trailing : .leading, spacing: 0) {
            Text(c.chapter.title).pixel(16, bold: true, on ? Theme.cream : Theme.ink).multilineTextAlignment(left ? .trailing : .leading).fixedSize(horizontal: false, vertical: true)
            if let d = c.date { Text(c.status == .done ? "done" : d.short).pixel(14, on ? Theme.cream : Theme.soft) }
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
    static func map(_ id: String, _ n: Int, _ reached: Int, _ bosses: Set<Int>, _ season: Season) -> PixelCanvas {
        let k = "\(id)\(n)\(reached)\(bosses.sorted())\(season)"
        if k != key { key = k; art = TrailArt.draw(id, count: n, reached: reached, bosses: bosses, season: season) }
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
            Text(c.chapter.summary).pixel(18).fixedSize(horizontal: false, vertical: true)
            if c.chapter.boss == nil, c.status != .done, !c.detail.isEmpty {
                HStack { PixelBar(value: c.progress); Text(c.detail).pixel(15, Theme.soft) }
            }
            HStack(spacing: 12) {
                Label { Text("+\(c.chapter.xp) XP").pixel(17, bold: true) } icon: { IconView(.star, size: 22) }
                CoinLabel(coins: c.chapter.coins)
            }
            if c.overdue { Text("This date has passed. Mark it done, or move the date.").pixel(16, Theme.accent) }
            HStack {
                if c.chapter.goal == .tap {
                    if c.status == .done { Button("Not done yet") { game.finish(c, false) }.buttonStyle(.pixelQuiet) }
                    else { Button(c.chapter.boss == nil ? "Mark done" : "I passed!") { game.finish(c, true) }.buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C))) }
                }
                if c.status != .done && !fixedDate { Button("Move date") { date = (c.date ?? game.today).date(minute: 720); moving = true }.buttonStyle(.pixelQuiet) }
            }
            if moving {
                DatePicker(selection: $date, displayedComponents: .date) { Text("New date").pixel(17) }
                HStack { Button("Save") { game.move(c, to: Day(date)); moving = false }.buttonStyle(.pixel); Button("Cancel") { moving = false }.buttonStyle(.pixelQuiet) }
            }
        }
        .framed()
    }
    /// Steps that count quests between two dates are tied to those quests.
    var fixedDate: Bool { if case .quests(_, _, _, let to) = chapter.chapter.goal { to < Day(2030, 1, 1) } else { false } }
}
