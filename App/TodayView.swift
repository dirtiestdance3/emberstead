import SwiftUI

/// What a sheet is showing. Quests and their day travel together.
struct OpenQuest: Identifiable { var block: Block; var day: Day; var id: String { "\(day.n)\(block.id)" } }

struct TodayView: View {
    @Environment(Game.self) private var game
    var wide: Bool
    @State private var open: OpenQuest?
    @State private var adding = false
    @State private var timeline = Demo.argument("-view") == "timeline"

    var body: some View {
        Page(maxWidth: wide ? 1080 : 720) {
            if wide {
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 16) { scene; HealthStrip().spot(.health); streak; GoalsToday(limit: 4); bounties }.frame(maxWidth: 460)
                    VStack(alignment: .leading, spacing: 16) { nowCard; board }
                }
            } else { Hud().spot(.stats); scene; HealthStrip().spot(.health); nowCard; DueSteps(day: game.today); streak; board; GoalsToday(limit: 3); bounties }
        }
        .sheet(item: $open) { QuestDetail(block: $0.block, day: $0.day) }
        .sheet(isPresented: $adding) { AddSheet() }
    }
    var summary: DaySummary { game.state.todaySummary }

    var scene: some View {
        VStack(spacing: -10) {
            SceneView(crop: true).framed(padding: 5)
                .accessibilityElement().accessibilityLabel("Your homestead with \(game.profile.coachName)")
            HStack(alignment: .top, spacing: 10) {
                PixelImage(Villager.draw(game.profile.coach, cheer: game.cheering).cropped(0, 0, 26, 24)).frame(width: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.profile.coachName).pixel(15, bold: true, Theme.accent)
                    Text(game.line.text).pixel(18).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .framed()
            .padding(.horizontal, 10)
            .accessibilityElement(children: .combine)
        }
        .spot(.cottage)
    }

    /// The block happening now, or the next quest.
    @ViewBuilder var nowCard: some View {
        let m = game.minute
        let current = summary.timeline.last { b in (b.start ?? .max) <= m && m < (b.end ?? (b.start ?? 0) + 30) }
        let next = summary.quests.first { !$0.done && ($0.block.start ?? -1) > m }
        if current != nil || next != nil {
            VStack(alignment: .leading, spacing: 8) {
                if let current {
                    row("Now", current, note: current.end.map { "until \(clock($0))" } ?? "")
                }
                if let next, next.block.id != current?.id { row(current == nil ? "Up next" : "Next", next.block, note: "at \(clock(next.block.start ?? 0))") }
            }
            .framed(Theme.inset)
        }
    }
    func row(_ label: String, _ b: Block, note: String) -> some View {
        Button { open = OpenQuest(block: b, day: game.today) } label: {
            HStack(spacing: 10) {
                Text(label).pixel(15, bold: true, Theme.accent).frame(width: 58, alignment: .leading)
                IconView(b.face, size: 24)
                Text(b.title).pixel(18, bold: true).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Text(note).pixel(15, Theme.soft)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    var streak: some View {
        let g = game.state, asked = Set(summary.quests.compactMap(\.block.role)), missing = game.engine.missingRoles(summary)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                IconView(.flame, size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(g.streak == 0 ? "Light the fire" : "\(g.streak)-day streak").pixel(20, bold: true)
                    Text(statusText).pixel(15, Theme.soft).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                HStack(spacing: 2) { ForEach(0..<g.restTokens, id: \.self) { _ in IconView(.token, size: 22) } }
                    .accessibilityElement().accessibilityLabel("\(g.restTokens) rest tokens")
            }
            HStack(spacing: 8) {
                ForEach([Role.training, .study].filter(asked.contains), id: \.self) { r in
                    let ok = !missing.contains(r)
                    HStack(spacing: 6) { IconView(ok ? .check : r == .training ? .training : .study, size: 20); Text(r == .training ? "Moved" : "Studied").pixel(16, ok ? Theme.good : Theme.soft) }
                        .padding(.horizontal, 10).frame(minHeight: 34).background { PixelRect(step: 2).fill(Theme.inset) }
                        .accessibilityElement(children: .ignore).accessibilityLabel(r == .training ? "Training" : "Study").accessibilityValue(ok ? "done" : "still to do")
                }
                Spacer(minLength: 0)
                if summary.status == .rested { Button("Undo rest day") { game.rest(game.today, false) }.buttonStyle(.pixelQuiet) }
                else if summary.status == .pending && g.restTokens > 0 { Button("Rest day") { game.rest(game.today, true) }.buttonStyle(.pixelQuiet).accessibilityHint("Uses one rest token to keep your streak") }
            }
        }
        .framed().spot(.streak)
    }
    var statusText: String {
        let g = game.state
        if g.embers > 0 && g.wilt == 0 || g.embers > 0 && g.streak > 0 { return "\(3 - g.emberDays) more good day\(3 - g.emberDays == 1 ? " relights" : "s relight") \(g.embers) days" }
        switch summary.status {
        case .kept: return "Safe for today"
        case .rested: return "Resting today. The streak holds."
        default: return "Keep it with a minimum day"
        }
    }

    var board: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(game.today.long, note: "\(summary.doneCount) of \(summary.quests.count)")
                Button { adding = true } label: { IconView(.plus, size: 22) }.buttonStyle(.pixel).accessibilityLabel("Add something").spot(.add)
            }
            PixelBar(value: summary.fraction)
            if wide { DueSteps(day: game.today) }
            PixelSegments(options: [(false, "Quests"), (true, "Timeline")], selection: $timeline)
            if timeline { TimelineList(summary: summary, minute: game.minute) { open = OpenQuest(block: $0, day: game.today) } }
            else { QuestGroups(summary: summary, tour: true) { open = OpenQuest(block: $0, day: game.today) } }
        }
    }
    var bounties: some View { BountyList(day: game.today) }
}

struct Hud: View {
    @Environment(Game.self) private var game
    var body: some View {
        let g = game.state
        HStack(spacing: 10) {
            Text("\(g.level.number)").pixel(20, bold: true, Theme.cream).frame(minWidth: 38, minHeight: 38).background { PixelRect().fill(Theme.button) }.accessibilityLabel("Level \(g.level.number)")
            VStack(alignment: .leading, spacing: 3) {
                Text(g.level.title).pixel(15, bold: true).lineLimit(1).minimumScaleFactor(0.8)
                PixelBar(value: g.level.fraction, fill: Theme.gold)
                Text("\(g.level.into) / \(g.level.needed) XP").pixel(13, Theme.soft).lineLimit(1)
            }
            HStack(spacing: 3) { IconView(.flame, size: 24); Text("\(g.streak)").pixel(18, bold: true) }.accessibilityElement(children: .ignore).accessibilityLabel("\(g.streak)-day streak")
            CoinLabel(coins: g.coins, size: 18)
            MusicButton()
        }
        .framed(padding: 9)
    }
}

struct QuestGroups: View {
    var summary: DaySummary
    /// Whether the tour can point at the first quest here.
    var tour = false
    var first: String? { tour ? Block.Part.allCases.lazy.compactMap { p in summary.quests.first { $0.block.part == p } }.first?.id : nil }
    var open: (Block) -> Void
    var body: some View {
        if summary.quests.isEmpty { Text("Nothing on the board. Enjoy the quiet.").pixel(17, Theme.soft) }
        ForEach(Block.Part.allCases, id: \.self) { part in
            let list = summary.quests.filter { $0.block.part == part }
            if !list.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(part == .anytime ? "Any time" : part.rawValue.capitalized).pixel(16, bold: true, Theme.soft)
                        Rectangle().fill(Theme.edge).frame(height: 2)
                    }
                    ForEach(list) { q in QuestRow(quest: q, day: summary.day) { open(q.block) }.spot(.quests, if: q.id == first) }
                }
            }
        }
    }
}

/// Every block of the day in order, quests and plain blocks alike.
struct TimelineList: View {
    var summary: DaySummary
    /// Minutes now, or nil when the day shown isn't today.
    var minute: Int?
    var open: (Block) -> Void
    var body: some View {
        VStack(spacing: 0) {
            ForEach(summary.timeline) { b in
                let q = summary.quests.first { $0.block.id == b.id }
                let live = minute.map { m in (b.start ?? .max) <= m && m < (b.end ?? (b.start ?? 0) + 15) } ?? false
                Button { open(b) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Text(b.start.map(clock) ?? "Any").pixel(16, bold: live, live ? Theme.accent : Theme.soft).monospacedDigit().frame(width: 46, alignment: .leading)
                        Rectangle().fill(Theme.color(b.area)).frame(width: 5)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(b.title).pixel(17, bold: b.isQuest, b.isQuest ? Theme.ink : Theme.soft).strikethrough(q?.done ?? false)
                            if !b.detail.isEmpty { Text(b.detail).pixel(14, Theme.soft).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                        }
                        Spacer(minLength: 0)
                        if let q { if q.done { IconView(.check, size: 20) } else { Text("+\(q.xp)").pixel(15, Theme.soft) } }
                    }
                    .padding(.vertical, 7).padding(.horizontal, 6)
                    .background { if live { PixelRect().fill(Theme.inset) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .framed(padding: 8)
    }
}

struct BountyList: View {
    @Environment(Game.self) private var game
    var day: Day
    var body: some View {
        let list = game.engine.bounties(weekOf: day)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle("Weekly bounties", note: "+\(Bounty.coins) coins each")
                ForEach(list) { b in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            IconView(Icon(b.area), size: 22)
                            Text(b.title).pixel(17, bold: true)
                            Spacer(minLength: 4)
                            Text("\(num(b.have)) / \(num(b.need)) \(b.unit)").pixel(15, b.done ? Theme.good : Theme.soft)
                            if b.done { IconView(.check, size: 18) }
                        }
                        PixelBar(value: b.fraction, fill: Theme.color(b.area), height: 12)
                    }
                }
            }
            .framed()
        }
    }
    func num(_ d: Double) -> String { d == d.rounded() ? "\(Int(d))" : "\((d * 10).rounded() / 10)" }
}

/// The living homestead. Redraws four times a second, or once if motion is reduced.
struct SceneView: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    var crop = false
    var body: some View {
        let home = SceneCache.home(HomesteadLook(game.state, minute: game.minute))
        TimelineView(.animation(minimumInterval: 0.25, paused: still)) { t in
            let f = still ? 0 : Int(t.date.timeIntervalSinceReferenceDate * 4) % 100_000
            let c = home.frame(f, player: game.profile.player, coach: game.profile.coach, cheer: game.cheering)
            let b = Homestead.banner
            PixelImage(crop ? c.cropped(b.x, b.y, b.w, b.h) : c)
        }
    }
}
@MainActor enum SceneCache {
    private static var last: Homestead?
    static func home(_ look: HomesteadLook) -> Homestead {
        if let last, last.look == look { return last }
        let h = Homestead(look); last = h; return h
    }
}
