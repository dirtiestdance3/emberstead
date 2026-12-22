import SwiftUI

/// One quest: tap the box to finish it, tap the rest for details.
struct QuestRow: View {
    @Environment(Game.self) private var game
    var quest: QuestState
    var day: Day
    var open: () -> Void

    var body: some View {
        let b = quest.block
        HStack(spacing: 10) {
            Button(action: open) {
                HStack(spacing: 10) {
                    IconView(b.tag == "run" || b.tag == "longrun" || b.tag == "race" ? .run : Icon(b.area), size: 30)
                        .padding(6).background { PixelRect().fill(Theme.color(b.area).opacity(0.28)) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(b.title).pixel(18, bold: true, quest.done ? Theme.soft : Theme.ink).strikethrough(quest.done, color: Theme.soft)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Text(meta).pixel(15, Theme.soft).multilineTextAlignment(.leading)
                        if !quest.done, let g = game.goals(for: b, on: day).first {
                            HStack(spacing: 4) { IconView(.flag, size: 14); Text(g.trail.title).pixel(14, Theme.accent).lineLimit(1) }
                                .accessibilityElement(children: .ignore).accessibilityLabel("Toward \(g.trail.title)")
                        }
                        if b.target > 1 {
                            HStack(spacing: 4) { ForEach(0..<b.target, id: \.self) { i in PixelRect(step: 2).fill(i < quest.count ? Theme.leaf : Theme.inset).frame(width: 26, height: 9) } }
                                .padding(.top, 2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Shows details")
            CheckBox(state: quest) { game.tap(quest, on: day) }.disabled(day > game.today)
        }
        .framed(quest.done ? Theme.inset : Theme.card, padding: 10)
    }
    var meta: String {
        let b = quest.block
        var parts = [b.timeText, "+\(quest.xp) XP"]
        if quest.started && !quest.done { parts.append(b.target > 1 ? "\(quest.count) of \(b.target)" : "minimum done") }
        return parts.joined(separator: " · ")
    }
}

struct CheckBox: View {
    var state: QuestState
    var action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            ZStack {
                PixelRect().fill(Theme.frame)
                PixelRect(inset: 3).fill(state.done ? Color(hex: 0xDCEBB8) : Theme.paper)
                if state.done { IconView(.check, size: 28) }
                else if state.started { Rectangle().fill(Theme.leaf).frame(width: 16, height: 6) }
                else if !enabled { IconView(.lock, size: 20).opacity(0.6) }
            }
            .frame(width: 44, height: 44).contentShape(Rectangle())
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
    @State private var ticked: Set<Int> = []
    @State private var editing = false
    @State private var confirmDelete = false

    var quest: QuestState {
        game.engine.summary(day).quests.first { $0.block.id == block.id } ?? QuestState(block: block, value: 0, xp: 0, coins: 0)
    }
    var body: some View {
        let q = quest
        Page {
            HStack(alignment: .top, spacing: 12) {
                IconView(Icon(block.area), size: 44).padding(8).background { PixelRect().fill(Theme.color(block.area).opacity(0.28)) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(block.title).pixel(26, bold: true).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text("\(day.long) · \(block.timeText)").pixel(16, Theme.soft)
                }
                Spacer(minLength: 0)
                Button("Close") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            if !block.detail.isEmpty { Text(block.detail).pixel(18).fixedSize(horizontal: false, vertical: true) }
            if !block.steps.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(block.steps.enumerated()), id: \.offset) { i, step in
                        let on = ticked.contains(i)
                        Button { if on { ticked.remove(i) } else { ticked.insert(i) } } label: {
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
            if block.isQuest {
                HStack(spacing: 14) {
                    Label { Text("+\(q.xp) XP").pixel(18, bold: true) } icon: { IconView(.star, size: 24) }
                    CoinLabel(coins: q.coins, size: 18)
                    if block.miles > 0 { Label { Text(Plan.miles(block.miles)).pixel(18, bold: true) } icon: { IconView(.run, size: 24) } }
                    Spacer()
                    Text(block.effort.title).pixel(16, Theme.soft)
                }
                if day > game.today { Text("Unlocks on \(day.long).").pixel(17, Theme.soft) }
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
                if day >= game.today && !quest.started { Button("Skip this day") { game.skip(block, on: day); dismiss() }.buttonStyle(.pixelQuiet) }
                Button("Remove") { confirmDelete = true }.buttonStyle(.pixelQuiet)
            }
            Text("Edits apply from today on. What you've already done stays as it was.").pixel(15, Theme.soft)
        }
        .frame(minWidth: 340, idealWidth: 520, minHeight: 420, idealHeight: 640)
        .sheet(isPresented: $editing, onDismiss: { dismiss() }) { QuestEditor(original: block, day: day) }
        .confirmationDialog("Remove \(block.title) from today on?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { game.remove(block); dismiss() }
        }
    }
}

struct QuestEditor: View {
    enum Frequency: String, CaseIterable, Identifiable { case weekly = "Weekly", once = "One time", other = "Keep as is"; var id: String { rawValue } }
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
                if b.isQuest { pick("Effort", $b.effort, Effort.allCases.map { ($0, "\($0.title), \($0.xp) XP") }) }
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
                Toggle(isOn: $timed) { Text("Set a time").pixel(17) }
                if timed {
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
            Button(original == nil ? "Add quest" : "Save changes", action: save).buttonStyle(PixelButton(full: true)).disabled(!valid)
        }
        .frame(minWidth: 340, idealWidth: 520, minHeight: 420, idealHeight: 720)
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
        case .other: break
        }
        n.start = timed ? Game.minute(of: start) : nil
        if let s = n.start, s < game.profile.resetHour * 60 { n.start = s + 1440 }
        n.end = timed ? { let e = Game.minute(of: end), s = n.start! % 1440; return n.start! + (e >= s ? e - s : e - s + 1440) }() : nil
        n.steps = steps.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        n.role = !counts || !n.isQuest ? nil : n.area == .training ? .training : n.area == .study ? .study : nil
        if original == nil, n.role != nil || n.area == .study {
            n.minutes = timed ? max(15, (n.end ?? 0) - (n.start ?? 0)) : 30
        }
        if original == nil { n.from = frequency == .weekly ? game.today : nil; n.tag = n.area == .study ? "study" : "" }
        game.save(n, replacing: original); dismiss()
    }
}
