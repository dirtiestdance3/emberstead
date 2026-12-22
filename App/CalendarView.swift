import SwiftUI

/// Day, week, month and year pages over the same plan.
struct CalendarView: View {
    enum Span: String, CaseIterable { case day = "Day", week = "Week", month = "Month", year = "Year" }
    @Environment(Game.self) private var game
    var wide: Bool
    @State private var span = Demo.argument("-view").flatMap(Span.init(rawValue:)) ?? .week
    @State private var picked: Day?
    @State private var filter: Area?
    @State private var open: OpenQuest?
    @State private var step: OpenStep?

    var day: Day { picked ?? game.today }

    var body: some View {
        Page(maxWidth: wide ? 980 : 720) {
            PixelSegments(options: Span.allCases.map { ($0, $0.rawValue) }, selection: $span).spot(.calendar)
            HStack {
                Button { step(-1) } label: { Text("‹").pixel(24, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Previous \(span.rawValue.lowercased())")
                Spacer()
                VStack(spacing: 0) {
                    Text(title).pixel(21, bold: true)
                    if day != game.today { Button("Back to today") { picked = nil }.buttonStyle(.plain).pixel(15, Theme.accent) }
                }
                Spacer()
                Button { step(1) } label: { Text("›").pixel(24, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Next \(span.rawValue.lowercased())")
            }
            if span != .day { filters }
            switch span {
            case .day: DayPage(day: day) { open = OpenQuest(block: $0, day: day) }
            case .week: week
            case .month: month
            case .year: YearPage(year: day.year, filter: filter)
            }
        }
        .sheet(item: $step) { StepSheet(id: $0.id) }
        .sheet(item: $open) { QuestDetail(block: $0.block, day: $0.day) }
    }

    var title: String {
        switch span {
        case .day: day == game.today ? "Today, \(day.short)" : "\(day.weekdayShort), \(day.short)"
        case .week: "\(day.weekStart.short) – \((day.weekStart + 6).short)"
        case .month: "\(day.monthName) \(String(day.year))"
        case .year: String(day.year)
        }
    }
    func step(_ n: Int) {
        switch span {
        case .day: picked = day + n
        case .week: picked = day + 7 * n
        case .month: picked = n > 0 ? day.nextMonthStart : day.previousMonthStart
        case .year: picked = day.year + n == game.today.year ? nil : Day(day.year + n, 1, 1)
        }
    }

    /// Narrow the week or month to one part of life.
    var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip(nil, "Everything", nil)
                ForEach(Area.earning) { a in chip(a, a.title, Icon(a)) }
            }
        }
    }
    func chip(_ a: Area?, _ name: String, _ icon: Icon?) -> some View {
        let on = filter == a
        return Button { filter = a } label: {
            HStack(spacing: 5) { if let icon { IconView(icon, size: 20) }; Text(name).pixel(16, bold: on, on ? Theme.cream : Theme.ink) }
                .padding(.horizontal, 10).frame(minHeight: 44)
                .background { PixelRect().fill(on ? Theme.button : Theme.inset) }
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Week

    @ViewBuilder var week: some View {
        let days = (0..<7).map { day.weekStart + $0 }, stones = milestones
        GoalsThisWeek(day: day, filter: filter)
        if wide {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(days) { d in weekCard(d, stones[d] ?? []) }
            }
        } else { ForEach(days) { d in weekCard(d, stones[d] ?? []) } }
        BountyList(day: day)
    }
    func weekCard(_ d: Day, _ stones: [ChapterState]) -> some View {
        let s = game.engine.summary(d)
        // With no filter the big quests are listed and the small ones are counted.
        let shown = s.quests.filter { q in filter.map { q.block.area == $0 } ?? (q.block.effort != .easy || q.block.tag == "appointment") }
        let small = filter == nil ? s.quests.count - shown.count : 0
        let isToday = d == game.today
        return VStack(alignment: .leading, spacing: 7) {
            Button { picked = d; span = .day } label: {
                HStack(spacing: 8) {
                    Text(d.weekdayName).pixel(19, bold: true, isToday ? Theme.accent : Theme.ink)
                    Text(d.short).pixel(16, Theme.soft)
                    Spacer()
                    StatusPip(status: s.status)
                    Text(d > game.today ? "\(s.quests.count) quests" : "\(s.doneCount)/\(s.quests.count)").pixel(16, Theme.soft)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityHint("Opens this day")
            ForEach(stones) { c in milestone(c) }
            ForEach(shown) { q in
                Button { open = OpenQuest(block: q.block, day: d) } label: {
                    HStack(spacing: 8) {
                        IconView(q.block.face, size: 20)
                        Text(q.block.title).pixel(17, q.done ? Theme.soft : Theme.ink).strikethrough(q.done).multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        Text(q.block.start.map(clock) ?? "").pixel(15, Theme.soft).monospacedDigit()
                        if q.done { IconView(.check, size: 16) }
                    }
                    .frame(minHeight: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if small > 0 { Text("and \(small) small quest\(small == 1 ? "" : "s")").pixel(15, Theme.soft) }
            if shown.isEmpty && small == 0 { Text("Nothing here this day").pixel(15, Theme.soft) }
        }
        .framed(border: isToday ? Theme.button : Theme.frame)
    }
    func milestone(_ c: ChapterState) -> some View {
        Button { step = OpenStep(id: c.id) } label: {
            HStack(spacing: 8) {
                IconView(c.chapter.boss == nil ? .flag : .crown, size: 20)
                Text(c.chapter.boss == nil ? c.chapter.title : "Boss: \(c.chapter.title)").pixel(16, bold: true, c.status == .done ? Theme.good : Theme.accent).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if c.finished { IconView(.check, size: 16) }
            }
            .frame(minHeight: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    /// Goal steps by day, within the chosen part of life.
    var milestones: [Day: [ChapterState]] {
        var out: [Day: [ChapterState]] = [:]
        for g in game.state.story where filter == nil || g.trail.area == filter { for c in g.chapters { if let d = c.date { out[d, default: []].append(c) } } }
        return out
    }

    // MARK: Month

    @ViewBuilder var month: some View {
        let first = day.monthStart, count = first.nextMonthStart - first, lead = first.weekday - 1
        let stones = milestones
        VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 5) {
                ForEach(0..<7, id: \.self) { i in Text(Day.weekdayNames[i].prefix(1)).pixel(15, bold: true, Theme.soft).accessibilityHidden(true) }
                ForEach(0..<lead, id: \.self) { i in Color.clear.frame(height: 1).id("lead\(i)") }
                ForEach((0..<count).map { first + $0 }) { d in cell(d, stones[d] ?? []) }
            }
            legend
        }
        .framed(Theme.inset, padding: 10)
        let list = stones.filter { $0.key >= first && $0.key < first.nextMonthStart }.sorted { $0.key < $1.key }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("Milestones")
                ForEach(list, id: \.key) { d, cs in ForEach(cs) { c in HStack(spacing: 10) { Text(d.short).pixel(16, Theme.soft).frame(width: 56, alignment: .leading); milestone(c) } } }
            }
            .framed()
        }
        GoalsUnderWay(from: first, to: first.nextMonthStart - 1, filter: filter)
        DayPage(day: day, filter: filter) { open = OpenQuest(block: $0, day: day) }
    }
    func cell(_ d: Day, _ stones: [ChapterState]) -> some View {
        let s = game.engine.summary(d), on = d == day
        let pips = s.areas.filter { filter == nil || $0.area == filter }
        return Button { picked = d } label: {
            VStack(spacing: 4) {
                HStack(spacing: 2) {
                    Text("\(d.dayOfMonth)").pixel(16, bold: d == game.today || on, d == game.today ? Theme.accent : Theme.ink)
                    if let c = stones.first(where: { $0.chapter.boss != nil }) ?? stones.first { IconView(c.chapter.boss == nil ? .flag : .crown, size: 13) }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(8), spacing: 2), count: 3), spacing: 2) {
                    ForEach(pips, id: \.area) { p in
                        Rectangle().fill(Theme.color(p.area).opacity(p.value >= 0.99 ? 1 : p.value > 0 ? 0.65 : 0.22)).frame(width: 8, height: 8)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 5).frame(maxWidth: .infinity, minHeight: 58)
            .background { ZStack { PixelRect(step: 2).fill(on ? Theme.button : s.status == .kept ? Theme.leaf : Theme.edge); PixelRect(step: 2, inset: 2).fill(Theme.card) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(d.long).accessibilityValue("\(s.doneCount) of \(s.quests.count) quests done" + (stones.first.map { ", \($0.chapter.title)" } ?? ""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
    var legend: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), alignment: .leading)], alignment: .leading, spacing: 4) {
            ForEach(Area.earning) { a in HStack(spacing: 5) { Rectangle().fill(Theme.color(a)).frame(width: 9, height: 9); Text(a.title).pixel(14, Theme.soft) } }
        }
        .accessibilityHidden(true)
    }
}

struct StatusPip: View {
    var status: DayStatus
    var body: some View {
        switch status {
        case .kept: IconView(.flame, size: 18).accessibilityElement().accessibilityLabel("Streak kept")
        case .rested: IconView(.token, size: 18).accessibilityElement().accessibilityLabel("Rest day")
        case .missed: Text("missed").pixel(14, Theme.soft)
        default: EmptyView()
        }
    }
}

struct DayPage: View {
    @Environment(Game.self) private var game
    var day: Day
    var filter: Area?
    var open: (Block) -> Void
    @State private var timeline = false
    var body: some View {
        var s = game.engine.summary(day)
        if let filter { s.quests.removeAll { $0.block.area != filter }; s.timeline.removeAll { $0.area != filter } }
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(day.long, note: day > game.today ? "\(s.quests.count) quests" : "\(s.doneCount) of \(s.quests.count)")
            DueSteps(day: day, filter: filter)
            PixelSegments(options: [(false, "Quests"), (true, "Timeline")], selection: $timeline)
            if timeline { TimelineList(summary: s, minute: day == game.today ? game.minute : nil, open: open) } else { QuestGroups(summary: s, open: open) }
            if s.status == .missed && game.state.restTokens > 0 {
                Button("Use a rest token for this day") { game.rest(day, true) }.buttonStyle(.pixelQuiet)
                Text("For sick days and travel. It mends the streak.").pixel(15, Theme.soft)
            }
        }
    }
}
