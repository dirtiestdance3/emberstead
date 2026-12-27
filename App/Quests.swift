import SwiftUI

/// One quest: tap the box to finish it, tap the rest for details.
struct QuestRow: View {
    @Environment(Game.self) private var game
    var quest: QuestState
    var day: Day
    var open: () -> Void

    @State private var box = Box()
    @State private var slide = Slide()
    /// Where the box is on screen. Not observed, so scrolling doesn't redraw anything.
    final class Box { var frame = CGRect.zero }

    /// Quick choices for a quest that hasn't been started.
    var actions: [SwipeAction] {
        let b = quest.block
        guard !quest.started, day >= game.today else { return [] }
        var out: [SwipeAction] = []
        if b.hasMinimum, day == game.today { out.append(.init(title: "Short", icon: .clock, color: Color(hex: 0x4B8A3C)) { game.set(quest, on: day, to: 0.5, minimum: true, from: CGPoint(x: box.frame.midX, y: box.frame.midY)) }) }
        if game.canPostpone(b, from: day) { out.append(.init(title: "Tomorrow", icon: .sun, color: Color(hex: 0x4D86B8)) { game.postpone(b, from: day) }) }
        out.append(.init(title: "Skip", icon: .rest, color: Color(hex: 0x7A5C9E)) { game.skip(b, on: day) })
        return out
    }
    var body: some View { SwipeRow(actions: actions, slide: slide) { row } }
    var row: some View {
        let b = quest.block
        let live = day == game.today && !quest.done && (b.start ?? .max) <= game.minute && game.minute < (b.end ?? (b.start ?? 0) + 30)
        return HStack(spacing: 12) {
            CheckBox(state: quest) { if slide.isTap { game.tap(quest, on: day, from: CGPoint(x: box.frame.midX, y: box.frame.midY)) } }.disabled(day > game.today)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { box.frame = $0 }
            Button { if slide.isTap { open() } } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        TaskTitle(block: b, done: quest.done)
                        if !meta.isEmpty { Text(meta).pixel(15, live ? Theme.accent : Theme.soft).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 0)
                    if !quest.done { TaskMarks(block: b) }
                    if let g = game.goals(for: b, on: day).first { IconView(g.trail.face, size: 20).opacity(quest.done ? 0.4 : 0.9).accessibilityElement().accessibilityLabel("Toward \(g.trail.title)") }
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Shows details")
        }
        .framed(quest.done ? Theme.inset : Theme.card, padding: 8)
    }
    /// Only what helps you do it: when, and how far in you are.
    var meta: String {
        let b = quest.block
        var parts = b.start == nil ? [] : [b.timeText]
        let ticked = b.steps.isEmpty || quest.done ? 0 : game.journal.ticks(day, b.id).count
        if ticked > 0 { parts.append("\(ticked) of \(b.steps.count) ticked") }
        if !quest.done, b.target > 1 { parts.append("\(quest.count) of \(b.target)") } else if quest.started && !quest.done { parts.append("short version done") }
        return parts.joined(separator: " · ")
    }
}

struct CheckBox: View {
    var state: QuestState
    var action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            Stamp(done: state.done, partly: state.started, locked: !enabled)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.block.title)
        .accessibilityValue(state.done ? "Done" : state.started ? "Partly done" : "Not done")
        .accessibilityHint(state.block.target > 1 ? "Adds one" : "Marks it done or not done")
    }
}

/// Sheet with everything about a quest.
struct QuestDetail: View {
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    var block: Block
    var day: Day
    @State private var editing = false
    @State private var confirmDelete = false

    var quest: QuestState {
        game.engine.summary(day).quests.first { $0.block.id == block.id } ?? QuestState(block: block, value: 0, xp: game.engine.worth(block).xp, coins: game.engine.worth(block).coins)
    }
    var body: some View {
        let q = quest
        Page {
            HStack(alignment: .top, spacing: 12) {
                IconView(block.face, size: 44).padding(8).background { PixelRect().fill(Theme.color(block.area).opacity(0.28)) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(block.title).pixel(26, bold: true).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(block.isUndated ? "No date" : "\(day.long) · \(block.timeText)").pixel(16, Theme.soft)
                }
                Spacer(minLength: 0)
                Button("Close") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            if !block.detail.isEmpty { Text(block.detail).pixel(18).fixedSize(horizontal: false, vertical: true) }
            if !block.steps.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(block.steps.enumerated()), id: \.offset) { i, step in
                        let on = game.journal.ticks(block.tickDay(day), block.id).contains(i)
                        // Finished early, it moves to today, so this sheet is done with it.
                        Button { if game.tick(i, of: quest, on: day), early { dismiss() } } label: {
                            HStack(alignment: .top, spacing: 10) {
                                ZStack { PixelRect(step: 2).fill(Theme.frame); PixelRect(step: 2, inset: 2).fill(on ? Theme.leaf : Theme.paper) }.frame(width: 20, height: 20)
                                Text(step).pixel(17, on ? Theme.soft : Theme.ink).strikethrough(on).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 6).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .framed()
            }
            extras
            if block.isQuest {
                HStack(spacing: 14) {
                    Label { Text("+\(q.xp) XP").pixel(18, bold: true) } icon: { IconView(.star, size: 24) }
                    CoinLabel(coins: q.coins, size: 18)
                    if block.miles > 0 { Label { Text(Plan.miles(block.miles)).pixel(18, bold: true) } icon: { IconView(.run, size: 24) } }
                    Spacer()
                    Text(block.effort.title).pixel(16, Theme.soft)
                }
                if early {
                    Button("Quest complete") { game.finish(TaskItem(quest: q, day: block.isUndated ? nil : day, late: false)); dismiss() }.buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C), full: true))
                }
                else if day > game.today { Text("Unlocks on \(day.long).").pixel(17, Theme.soft) }
                else if q.done {
                    Button("Mark as not done") { game.set(q, on: day, to: 0) }.buttonStyle(PixelButton(fill: Theme.inset, text: Theme.ink, full: true))
                } else {
                    Button(block.target > 1 ? "Finish \(q.count + 1) of \(block.target)" : "Quest complete") { game.tap(q, on: day); if block.target == 1 { dismiss() } }
                        .buttonStyle(PixelButton(fill: Color(hex: 0x4B8A3C), full: true))
                    if block.hasMinimum && !q.started {
                        Button("I did the 30-minute version") { game.set(q, on: day, to: 0.5, minimum: true); dismiss() }.buttonStyle(PixelButton(fill: Theme.inset, text: Theme.ink, full: true))
                        Text("Half the XP, and it still counts as a minimum day.").pixel(15, Theme.soft)
                    }
                    if q.started && block.target > 1 { Button("Start over") { game.set(q, on: day, to: 0) }.buttonStyle(.pixelQuiet) }
                }
            }
            let goals = game.goals(for: block, on: day)
            if !goals.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle("Moves forward")
                    ForEach(goals) { g in GoalRow(goal: g) { dismiss(); game.goalToShow = g.id } }
                }
                .framed()
            }
            SectionTitle("Change it")
            HStack {
                Button("Edit") { editing = true }.buttonStyle(.pixelQuiet)
                Button(block.flagged == true ? "Unflag" : "Flag") { game.flag(block); dismiss() }.buttonStyle(.pixelQuiet)
                Button("Remove") { confirmDelete = true }.buttonStyle(.pixelQuiet)
            }
            if day >= game.today && !quest.started && !block.isUndated { Button("Skip this day") { game.skip(block, on: day); dismiss() }.buttonStyle(.pixelQuiet) }
            Text("Edits apply from today on. What you've already done stays as it was.").pixel(15, Theme.soft)
        }
        .frame(minWidth: 340, idealWidth: 520, minHeight: 420, idealHeight: 640)
        .sheet(isPresented: $editing, onDismiss: { dismiss() }) { QuestEditor(original: block, day: day) }
        .confirmationDialog(block.isSingle ? "Remove \(block.title)?" : "Remove \(block.title) from today on?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { game.remove(block); dismiss() }
        }
    }
    /// Something done once can be done before its day, or without one.
    var early: Bool { block.isSingle && (block.isUndated || day > game.today) }
    /// Its list, reminder, place and link. Nothing shows when there are none.
    @ViewBuilder var extras: some View {
        let list = block.goal.flatMap { id in game.state.story.first { $0.id == id } }
        if list != nil || block.alert != nil || block.place != nil || block.url != nil || block.priority != nil {
            VStack(alignment: .leading, spacing: 8) {
                if let g = list { line(g.trail.face, "On the list for \(g.trail.title)") }
                if let p = block.priority { line(.star, "\(p.title) priority") }
                if let a = block.alert { line(.bell, "Reminder: \(Alert.words(a, timed: block.start != nil).lowercased())") }
                if let p = block.place { line(.map, p.words) }
                if let u = block.url { Link(destination: u) { HStack(spacing: 8) { IconView(.globe, size: 22); Text(u.host() ?? "Open link").pixel(17, bold: true, Theme.accent) } } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .framed(Theme.inset)
        }
    }
    func line(_ icon: Icon, _ text: String) -> some View {
        HStack(spacing: 8) { IconView(icon, size: 22); Text(text).pixel(17).fixedSize(horizontal: false, vertical: true) }
    }
}

struct QuestEditor: View {
    enum Frequency: String, CaseIterable, Identifiable { case weekly = "Weekly", once = "One time", someday = "No date", other = "Keep as is"; var id: String { rawValue } }
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    var original: Block?
    var day: Day
    @State private var b: Block
    @State private var frequency: Frequency
    @State private var days: Set<Int>
    @State private var date: Date
    @State private var timed: Bool
    @State private var start: Date
    @State private var end: Date
    @State private var steps: String
    @State private var counts: Bool

    init(original: Block?, day: Day) {
        self.original = original; self.day = day
        let x = original ?? Block(id: "my." + String(UUID().uuidString.prefix(8)), title: "", area: .home, repeats: .weekly([day.weekday]))
        _b = State(initialValue: x)
        var f = Frequency.other, ds: Set<Int> = [day.weekday], when = day
        switch x.repeats {
        case .weekly(let w): f = .weekly; ds = Set(w)
        case .once(let d): f = .once; when = d
        case .someday: f = .someday
        default: break
        }
        _frequency = State(initialValue: f); _days = State(initialValue: ds); _date = State(initialValue: when.date(minute: 720))
        _timed = State(initialValue: x.start != nil)
        _start = State(initialValue: day.date(minute: x.start ?? 540)); _end = State(initialValue: day.date(minute: x.end ?? (x.start ?? 540) + 30))
        _steps = State(initialValue: x.steps.joined(separator: "\n")); _counts = State(initialValue: x.role != nil)
    }
    var valid: Bool { !b.title.trimmingCharacters(in: .whitespaces).isEmpty && (frequency != .weekly || !days.isEmpty) }

    var body: some View {
        Page {
            HStack {
                Text(original == nil ? "New quest" : "Edit quest").pixel(26, bold: true)
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            VStack(alignment: .leading, spacing: 14) {
                field("Name") { TextField("Water the plants", text: $b.title).textFieldStyle(.plain) }
                field("Notes") { TextField("Optional", text: $b.detail, axis: .vertical).textFieldStyle(.plain).lineLimit(1...4) }
                Toggle(isOn: $b.isQuest) { Text("Earns XP").pixel(17) }
                pick("Area", $b.area, Area.allCases.map { ($0, $0.title) })
                if b.isQuest { EffortPicker(effort: $b.effort, worth: { ($0.xp, $0.coins) }) }
                IconPicker(icon: Binding(get: { b.face }, set: { b.icon = $0.rawValue }))
                pick("Repeats", $frequency, Frequency.allCases.filter { $0 != .other || isUnusual }.map { ($0, $0.rawValue) })
                if frequency == .weekly {
                    HStack(spacing: 4) {
                        ForEach(1...7, id: \.self) { d in
                            let on = days.contains(d)
                            Button { if on { days.remove(d) } else { days.insert(d) } } label: {
                                Text(String(Day.weekdayNames[d - 1].prefix(2))).pixel(16, bold: on, on ? Theme.cream : Theme.ink)
                                    .frame(maxWidth: .infinity, minHeight: 44).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) }
                            }
                            .buttonStyle(.plain).accessibilityLabel(Day.weekdayNames[d - 1]).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                } else if frequency == .once { DatePicker(selection: $date, displayedComponents: .date) { Text("Date").pixel(17) } }
                if frequency != .someday { Toggle(isOn: $timed) { Text("Set a time").pixel(17) } }
                if timed, frequency != .someday {
                    DatePicker(selection: $start, displayedComponents: .hourAndMinute) { Text("Starts").pixel(17) }
                    DatePicker(selection: $end, displayedComponents: .hourAndMinute) { Text("Ends").pixel(17) }
                }
                if b.isQuest {
                    Stepper(value: $b.target, in: 1...10) { Text(b.target == 1 ? "Done in one go" : "\(b.target) rounds").pixel(17) }
                    if b.area == .training || b.area == .study { Toggle(isOn: $counts) { Text("Counts toward the minimum day").pixel(17) } }
                }
                field("Steps, one per line") { TextField("Optional", text: $steps, axis: .vertical).textFieldStyle(.plain).lineLimit(1...8) }
            }
            .framed()
            VStack(alignment: .leading, spacing: 14) {
                Text("List and reminders").pixel(18, bold: true)
                pick("List", $b.goal, lists)
                Toggle(isOn: Binding(get: { b.flagged == true }, set: { b.flagged = $0 ? true : nil })) { Text("Flag").pixel(17) }
                pick("Priority", $b.priority, [(Priority?.none, "None")] + Priority.allCases.map { (Priority?.some($0), $0.title) })
                if frequency != .someday { pick("Reminder", $b.alert, alerts) }
                PlaceField(place: $b.place, repeating: frequency == .weekly || frequency == .other)
                field("Link") { TextField("Optional", text: Binding(get: { b.link ?? "" }, set: { b.link = $0 })).textFieldStyle(.plain).autocorrectionDisabled() }
            }
            .framed()
            Button(original == nil ? "Add quest" : "Save changes", action: save).buttonStyle(PixelButton(full: true)).disabled(!valid)
        }
        .frame(minWidth: 340, idealWidth: 520, minHeight: 420, idealHeight: 720)
    }
    /// Goals under way, and the one it's on already.
    var lists: [(String?, String)] {
        let goals = game.state.story.filter { $0.horizon != .finished || $0.id == b.goal }
        var out: [(String?, String)] = [(nil, "Everything else")]
        out += goals.map { ($0.id, $0.trail.title) }
        // Its goal is gone. Without this the menu would show nothing.
        if let g = b.goal, !goals.contains(where: { $0.id == g }) { out.append((g, "A removed goal")) }
        return out
    }
    var alerts: [(Int?, String)] {
        // Minutes and hours only mean something next to a time.
        var minutes = Alert.choices.filter { timed || $0 % 1440 == 0 }
        if let a = b.alert, !minutes.contains(a) { minutes.append(a) }
        var out: [(Int?, String)] = [(nil, "None")]
        out += minutes.map { ($0, Alert.words($0, timed: timed)) }
        return out
    }
    var isUnusual: Bool {
        switch original?.repeats { case .everyOtherWeek?, .firstOfMonth?, .interval?, .monthly?: true; default: false }
    }
    func field(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).pixel(15, Theme.soft)
            content().font(Theme.font(17)).foregroundStyle(Theme.ink).padding(10).background { PixelRect().fill(Theme.paper) }
        }
    }
    func pick<T: Hashable>(_ title: String, _ value: Binding<T>, _ options: [(T, String)]) -> some View {
        HStack {
            Text(title).pixel(17)
            Spacer()
            Picker(title, selection: value) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }.labelsHidden()
        }
    }
    func save() {
        var n = b
        n.title = b.title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch frequency {
        case .weekly: n.repeats = .weekly(days.sorted())
        case .once: n.repeats = .once(Day(date))
        case .someday: n.repeats = .someday
        case .other: break
        }
        let hasTime = timed && frequency != .someday
        if frequency == .someday { n.alert = nil }
        n.link = b.link.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        if let p = n.place, p.name.trimmingCharacters(in: .whitespaces).isEmpty { n.place?.name = "This spot" }
        n.start = hasTime ? Game.minute(of: start) : nil
        if let s = n.start, s < game.profile.resetHour * 60 { n.start = s + 1440 }
        n.end = hasTime ? { let e = Game.minute(of: end), s = n.start! % 1440; return n.start! + (e >= s ? e - s : e - s + 1440) }() : nil
        n.steps = steps.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        n.role = !counts || !n.isQuest ? nil : n.area == .training ? .training : n.area == .study ? .study : nil
        if original == nil, n.role != nil || n.area == .study {
            n.minutes = hasTime ? max(15, (n.end ?? 0) - (n.start ?? 0)) : 30
        }
        if original == nil { n.from = frequency == .weekly ? game.today : nil; n.tag = n.area == .study ? "study" : "" }
        game.save(n, replacing: original); dismiss()
    }
}
