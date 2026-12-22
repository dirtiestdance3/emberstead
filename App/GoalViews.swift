import SwiftUI

struct OpenStep: Identifiable { var id: String }

/// A box to tick, the same one quests use.
struct TickBox: View {
    var done: Bool
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                PixelRect().fill(Theme.frame)
                PixelRect(inset: 3).fill(done ? Color(hex: 0xDCEBB8) : Theme.paper)
                if done { IconView(.check, size: 28) }
            }
            .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label).accessibilityValue(done ? "Done" : "Not done")
    }
}

/// Whether a goal is on pace. Kind on purpose: being behind is a nudge, not a scolding.
struct PaceTag: View {
    var pace: ChapterState.Pace
    var body: some View {
        let (text, color): (String, Color) = switch pace {
        case .ahead: ("Ahead", Theme.good); case .onTrack: ("On pace", Theme.good); case .behind: ("Needs a push", Theme.accent)
        }
        Text(text).pixel(14, bold: true, color)
    }
}

/// One goal at a glance: what's next, when, how far along and whether it's on pace.
struct GoalRow: View {
    @Environment(Game.self) private var game
    var goal: GoalState
    var week: (done: Int, planned: Int)?
    var action: () -> Void

    var body: some View {
        let c = goal.current
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                IconView(Icon(goal.trail.area), size: 26).padding(5).background { PixelRect().fill(Theme.color(goal.trail.area).opacity(0.28)) }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(goal.trail.title).pixel(18, bold: true).multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if goal.horizon == .finished { IconView(.check, size: 18) } else if let p = c?.pace { PaceTag(pace: p) }
                    }
                    if let c {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(c.chapter.title).pixel(15, Theme.soft).multilineTextAlignment(.leading)
                            Spacer(minLength: 4)
                            if c.date != nil { Text(c.when(game.today)).pixel(15, c.overdue || c.date == game.today ? Theme.accent : Theme.soft).fixedSize() }
                        }
                    }
                    PixelBar(value: goal.progress, fill: Theme.color(goal.trail.area), height: 12)
                    if let line { Text(line).pixel(14, Theme.soft).multilineTextAlignment(.leading) }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine).accessibilityHint("Opens this goal")
    }
    var line: String? {
        var parts: [String] = []
        if goal.chapters.count > 1 { parts.append("\(goal.doneCount) of \(goal.chapters.count) steps") }
        if let c = goal.current, !c.detail.isEmpty { parts.append(c.detail) }
        if let week, week.planned > 0 { parts.append("\(week.done) of \(week.planned) this week") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// The few goals that matter today.
struct GoalsToday: View {
    @Environment(Game.self) private var game
    var limit: Int
    @State private var adding = false
    var body: some View {
        let play = game.state.goalsInPlay(), open = game.state.story.filter { $0.horizon != .finished }.count
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Goals", note: open > 0 ? "\(open) under way" : "")
            if open == 0 { Text("Nothing on the horizon yet. Pick something for this week, or for years from now.").pixel(17, Theme.soft).fixedSize(horizontal: false, vertical: true) }
            ForEach(play.prefix(limit)) { g in GoalRow(goal: g, week: game.engine.week(of: game.today, for: g)) { game.goalToShow = g.id } }
            HStack {
                if open > min(limit, play.count) { Button("See all goals") { game.goalToShow = "" }.buttonStyle(.pixelQuiet) }
                Button("New goal") { adding = true }.buttonStyle(.pixelQuiet)
            }
        }
        .framed()
        .sheet(isPresented: $adding) { GoalEditor(original: nil) }
    }
}

/// Steps you finish by hand, on the day they're due. Today keeps late ones in sight.
struct DueSteps: View {
    @Environment(Game.self) private var game
    var day: Day
    var filter: Area?
    @State private var open: OpenStep?
    var body: some View {
        let list = game.state.due(on: day).filter { filter == nil || $0.goal.trail.area == filter }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { Text("Due for a goal").pixel(16, bold: true, Theme.accent); Rectangle().fill(Theme.edge).frame(height: 2) }
                ForEach(list, id: \.step.id) { goal, c in
                    HStack(spacing: 10) {
                        Button { open = OpenStep(id: c.id) } label: {
                            HStack(spacing: 10) {
                                IconView(c.chapter.boss == nil ? .flag : .crown, size: 30).padding(6).background { PixelRect().fill(Theme.color(goal.trail.area).opacity(0.28)) }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.chapter.title).pixel(18, bold: true, c.finished ? Theme.soft : Theme.ink).strikethrough(c.finished, color: Theme.soft).multilineTextAlignment(.leading)
                                    Text([goal.trail.title, c.finished ? "done" : c.overdue ? c.when(game.today) : c.detail].filter { !$0.isEmpty }.joined(separator: " · ")).pixel(15, c.overdue ? Theme.accent : Theme.soft).multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if c.chapter.goal == .tap { TickBox(done: c.finished, label: c.chapter.title) { game.finish(c, !c.finished) } }
                        else if !c.finished { Button("Log") { open = OpenStep(id: c.id) }.buttonStyle(.pixel) }
                    }
                    .framed(c.finished ? Theme.inset : Theme.card, border: c.overdue || day == game.today && !c.finished ? Theme.button : Theme.frame, padding: 10)
                }
            }
            .sheet(item: $open) { StepSheet(id: $0.id) }
        }
    }
}

/// A step on its own, opened from Today or the calendar.
struct StepSheet: View {
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    var id: String
    var body: some View {
        Page {
            HStack {
                Text(game.step(id)?.goal.trail.title ?? "").pixel(22, bold: true)
                Spacer()
                Button("Close") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            if let (goal, c) = game.step(id) {
                ChapterCard(chapter: c)
                Button("See the whole trail") { dismiss(); game.goalToShow = goal.id }.buttonStyle(.pixelQuiet)
            }
        }
        .frame(minWidth: 340, idealWidth: 480, minHeight: 380, idealHeight: 560)
    }
}

/// Type where the number is now. Shows the last dozen readings.
struct AmountLog: View {
    @Environment(Game.self) private var game
    var step: ChapterState
    @State private var text = ""

    static func number(_ s: String) -> Double? { Double(s.filter { "0123456789.-".contains($0) }) }
    var body: some View {
        if case .amount(let start, _, let unit, _) = step.chapter.goal {
            VStack(alignment: .leading, spacing: 10) {
                if step.readings.count > 1 { chart(Array(step.readings.suffix(12)), start, unit) }
                Text("Where is it now?").pixel(16, Theme.soft)
                HStack(spacing: 8) {
                    if isMoney(unit) { Text(unit).pixel(17, Theme.soft) }
                    TextField(plain(step.have), text: $text).textFieldStyle(.plain).font(Theme.font(20, bold: true)).foregroundStyle(Theme.ink)
                        .padding(10).background { PixelRect().fill(Theme.paper) }.frame(maxWidth: 150)
                        #if os(iOS)
                        .keyboardType(.numbersAndPunctuation)
                        #endif
                        .onSubmit(save).accessibilityLabel("New number")
                    if !unit.isEmpty, !isMoney(unit) { Text(unit).pixel(17, Theme.soft) }
                    Button("Log it", action: save).buttonStyle(.pixel).disabled(AmountLog.number(text) == nil)
                }
            }
        }
    }
    func chart(_ list: [Double], _ start: Double, _ unit: String) -> some View {
        let low = min(start, list.min() ?? start), high = max(start, list.max() ?? start)
        return HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(list.enumerated()), id: \.offset) { i, v in
                Rectangle().fill(i == list.count - 1 ? Theme.accent : Theme.edge).frame(maxWidth: 26).frame(height: 6 + 38 * CGFloat(high > low ? (v - low) / (high - low) : 0))
            }
            Spacer(minLength: 0)
        }
        .frame(height: 46, alignment: .bottom)
        .accessibilityElement().accessibilityLabel("Last \(list.count) readings, from \(quantity(list[0], unit)) to \(quantity(list[list.count - 1], unit))")
    }
    func save() { if let v = AmountLog.number(text) { game.log(step.id, v); text = "" } }
}

// MARK: - Calendar

/// What this week does for each goal.
struct GoalsThisWeek: View {
    @Environment(Game.self) private var game
    var day: Day
    var filter: Area?
    var body: some View {
        let list = game.state.story.filter { filter == nil || $0.trail.area == filter }.map { ($0, game.engine.week(of: day, for: $0)) }.filter { $0.1.planned > 0 }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                SectionTitle("This week's steps toward")
                ForEach(list, id: \.0.id) { g, w in
                    Button { game.goalToShow = g.id } label: {
                        HStack(spacing: 8) {
                            IconView(Icon(g.trail.area), size: 20)
                            Text(g.trail.title).pixel(17, bold: true).multilineTextAlignment(.leading)
                            Spacer(minLength: 4)
                            PixelBar(value: Double(w.done) / Double(w.planned), fill: Theme.color(g.trail.area), height: 10).frame(width: 70)
                            Text("\(w.done) of \(w.planned)").pixel(15, Theme.soft).frame(minWidth: 52, alignment: .trailing)
                        }
                        .frame(minHeight: 28).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .framed()
        }
    }
}

/// Goals that run through these days, so long ones stay visible between milestones.
struct GoalsUnderWay: View {
    @Environment(Game.self) private var game
    var from: Day, to: Day
    var filter: Area?
    var body: some View {
        let list = game.state.story.filter { g in
            (filter == nil || g.trail.area == filter) && g.horizon != .finished && g.start <= to && (g.end ?? to) >= from
        }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("Goals under way")
                ForEach(list) { g in GoalRow(goal: g) { game.goalToShow = g.id } }
            }
            .framed()
        }
    }
}

/// The year as a row of trails: where each goal runs, its stops, and today.
struct YearPage: View {
    @Environment(Game.self) private var game
    var year: Int
    var filter: Area?
    @State private var open: OpenStep?

    var body: some View {
        let first = Day(year, 1, 1), last = Day(year, 12, 31)
        let goals = game.state.story.filter { (filter == nil || $0.trail.area == filter) && $0.start <= last && ($0.end ?? last) >= first }
            .sorted { ($0.end ?? Day(.max), $0.start, $0.id) < ($1.end ?? Day(.max), $1.start, $1.id) }
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) { ForEach(0..<12, id: \.self) { i in Text(Day.monthNames[i].prefix(1)).pixel(15, bold: year == game.today.year && i + 1 == game.today.month, year == game.today.year && i + 1 == game.today.month ? Theme.accent : Theme.soft).frame(maxWidth: .infinity) } }.accessibilityHidden(true)
            if goals.isEmpty { Text("No goals reach into \(String(year)) yet.").pixel(17, Theme.soft) }
            ForEach(goals) { g in
                Button { game.goalToShow = g.id } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            IconView(Icon(g.trail.area), size: 18)
                            Text(g.trail.title).pixel(16, bold: true).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(note(g, last)).pixel(14, Theme.soft)
                        }
                        lane(g, first, last)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityHint("Opens this goal")
            }
        }
        .framed(Theme.inset, padding: 10)
        let steps = goals.flatMap { g in g.chapters.compactMap { c in c.date.map { (day: $0, step: c, goal: g) } } }.filter { $0.day >= first && $0.day <= last }.sorted { $0.day < $1.day }
        if !steps.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle("Key dates", note: "\(steps.filter(\.step.finished).count) of \(steps.count) done")
                ForEach(1...12, id: \.self) { m in
                    let these = steps.filter { $0.day.month == m }
                    if !these.isEmpty {
                        Text(Day.monthNames[m - 1]).pixel(16, bold: true, Theme.soft).padding(.top, 4)
                        ForEach(these, id: \.step.id) { s in
                            Button { open = OpenStep(id: s.step.id) } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("\(s.day.dayOfMonth)").pixel(16, Theme.soft).monospacedDigit().frame(width: 24, alignment: .trailing)
                                    IconView(s.step.finished ? .check : s.step.chapter.boss == nil ? .flag : .crown, size: 16)
                                    Text(s.step.chapter.title).pixel(16, bold: true, s.step.finished ? Theme.good : Theme.ink).multilineTextAlignment(.leading)
                                    Spacer(minLength: 4)
                                    Text(s.goal.trail.title).pixel(14, Theme.soft).lineLimit(1)
                                }
                                .frame(minHeight: 28).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .framed()
            .sheet(item: $open) { StepSheet(id: $0.id) }
        }
    }
    func note(_ g: GoalState, _ last: Day) -> String {
        if g.horizon == .finished { return "finished" }
        guard let e = g.end else { return "no end date" }
        return e > last ? "until \(e.monthShort) \(String(e.year))" : "\(e.short)"
    }
    func lane(_ g: GoalState, _ first: Day, _ last: Day) -> some View {
        GeometryReader { geo in
            let w = geo.size.width, span = Double(last - first + 1)
            let x = { (d: Day) -> CGFloat in w * CGFloat(min(1, max(0, Double(d - first) / span))) }
            let a = x(g.start), b = max(a + 8, x(g.end ?? last + 1)), color = Theme.color(g.trail.area)
            ZStack(alignment: .topLeading) {
                ForEach(1..<12, id: \.self) { i in Rectangle().fill(Theme.edge.opacity(0.5)).frame(width: 1, height: 18).offset(x: x(Day(first.year, i + 1, 1))) }
                PixelRect(step: 2).fill(color.opacity(0.35)).frame(width: b - a, height: 10).offset(x: a, y: 4)
                // Solid up to today: the time behind you.
                if game.today > g.start && game.today >= first { PixelRect(step: 2).fill(color).frame(width: max(4, min(b, x(game.today)) - a), height: 10).offset(x: a, y: 4) }
                ForEach(g.chapters.filter { c in c.date.map { $0 >= first && $0 <= last } ?? false }) { c in
                    ZStack { PixelRect(step: 2).fill(Theme.ink); PixelRect(step: 1, inset: 2).fill(c.finished ? Theme.leaf : c.chapter.boss == nil ? Theme.cream : Theme.gold) }
                        .frame(width: 12, height: 12).offset(x: min(w - 12, max(0, x(c.date!) - 6)), y: 3)
                }
                if game.today >= first && game.today <= last { Rectangle().fill(Theme.accent).frame(width: 2, height: 18).offset(x: x(game.today)) }
            }
        }
        .frame(height: 18)
    }
}
