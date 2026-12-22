import SwiftUI

/// Pick a day, see that day. The week shows first; tap the month's name for all of it.
struct CalendarView: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    var wide: Bool
    @State private var picked: Day?
    @State private var month = Demo.argument("-view") == "month"

    var day: Day { picked ?? game.today }
    var full: Bool { wide || month }

    var body: some View {
        Page(maxWidth: wide ? 980 : 680) {
            if wide { HStack(alignment: .top, spacing: 20) { VStack(spacing: 12) { bar; grid }.frame(maxWidth: 440); VStack(alignment: .leading, spacing: 12) { DayList(day: day) } } }
            else { bar; grid; DayList(day: day) }
        }
    }

    var bar: some View {
        HStack(spacing: 8) {
            Button { withAnimation(still ? nil : .snappy) { month.toggle() } } label: {
                HStack(spacing: 6) { Text("\(day.monthName) \(String(day.year))").pixel(23, bold: true); if !wide { Text(month ? "–" : "+").pixel(20, bold: true, Theme.accent) } }.frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).allowsHitTesting(!wide).spot(.calendar).accessibilityHint(month ? "Shows one week" : "Shows the whole month")
            Spacer()
            if day != game.today { Button("Today") { picked = nil }.buttonStyle(.pixelQuiet) }
            Button { move(-1) } label: { Text("‹").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel(full ? "Previous month" : "Previous week")
            Button { move(1) } label: { Text("›").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel(full ? "Next month" : "Next week")
        }
    }
    func move(_ n: Int) { picked = full ? (n > 0 ? day.nextMonthStart : day.previousMonthStart) : day + 7 * n }

    var grid: some View {
        let first = full ? day.monthStart : day.weekStart, count = full ? first.nextMonthStart - first : 7, lead = full ? first.weekday - 1 : 0
        let stones = game.engine.milestones()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
            ForEach(0..<7, id: \.self) { i in Text(Day.weekdayNames[i].prefix(1)).pixel(15, bold: true, Theme.soft).accessibilityHidden(true) }
            ForEach(0..<lead, id: \.self) { i in Color.clear.frame(height: 1).id("lead\(i)") }
            ForEach((0..<count).map { first + $0 }) { d in cell(d, stones[d] ?? []) }
        }
    }
    /// The date, how full or how finished the day is, and a flag when a goal step lands on it.
    func cell(_ d: Day, _ stones: [ChapterState]) -> some View {
        let s = game.engine.summary(d), on = d == day, now = d == game.today
        return Button { picked = d } label: {
            VStack(spacing: 3) {
                Text("\(d.dayOfMonth)").pixel(18, bold: on || now, on ? Theme.cream : now ? Theme.accent : Theme.ink)
                Group {
                    if !stones.isEmpty { IconView(stones.contains { $0.chapter.boss != nil } ? .crown : .flag, size: 14) }
                    else if s.status == .kept, d <= game.today, !s.quests.isEmpty { Rectangle().fill(Theme.leaf).frame(width: 14, height: 5) }
                    else if s.status == .rested { Rectangle().fill(Theme.gold).frame(width: 14, height: 5) }
                    else if s.status == .missed { Rectangle().fill(Theme.edge).frame(width: 14, height: 5) }
                    else if s.quests.contains(where: { $0.block.effort == .hard }) { Rectangle().fill(on ? Theme.cream : Theme.button).frame(width: 5, height: 5) }
                    else { Color.clear.frame(width: 5, height: 5) }
                }
                .frame(height: 14)
            }
            .frame(maxWidth: .infinity, minHeight: 48).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(d.long).accessibilityValue("\(s.doneCount) of \(s.quests.count) done" + (stones.first.map { ", \($0.chapter.title)" } ?? ""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// One day from top to bottom. Work and other fixed things sit between the tasks as plain lines.
struct DayList: View {
    @Environment(Game.self) private var game
    var day: Day
    @State private var open: OpenQuest?
    var body: some View {
        let s = game.engine.summary(day)
        HStack(alignment: .firstTextBaseline) {
            Text(day == game.today ? "Today" : day.long).pixel(20, bold: true).accessibilityAddTraits(.isHeader)
            Spacer()
            Text(s.quests.isEmpty ? "" : day > game.today ? "\(s.quests.count) tasks" : "\(s.doneCount) of \(s.quests.count) done").pixel(16, Theme.soft)
        }
        if day >= game.today { QuickAdd(day: day).id(day) }
        VStack(spacing: 8) {
            DueSteps(day: day)
            ForEach(s.timeline) { b in
                if let q = s.quests.first(where: { $0.id == b.id }) { QuestRow(quest: q, day: day) { open = OpenQuest(block: b, day: day) } }
                else {
                    Button { open = OpenQuest(block: b, day: day) } label: {
                        HStack(spacing: 8) { Text(b.timeText).pixel(15, Theme.soft).monospacedDigit(); Text(b.title).pixel(16, Theme.soft).multilineTextAlignment(.leading); Spacer(minLength: 0) }
                            .padding(.horizontal, 12).frame(minHeight: 32).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $open) { QuestDetail(block: $0.block, day: $0.day) }
        if s.timeline.isEmpty { Text("Nothing planned.").pixel(17, Theme.soft) }
        if s.status == .missed && game.state.restTokens > 0 {
            Button("Use a rest token for this day") { game.rest(day, true) }.buttonStyle(.pixelQuiet)
        }
    }
}
