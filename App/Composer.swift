import SwiftUI

/// One place to add anything. Say it in your own words and the rest fills itself in; every
/// part can then be changed with a tap.
struct Composer: View {
    enum Made { case goal(GoalDraft), quest(Block) }
    enum Part: String { case what, measure, effort, why, date, look, outcome, obstacle, plan }

    @Environment(Game.self) private var game
    var goalsOnly = false
    var start = ""
    /// Reads a task the way the list or day it's for would. Nil when the words aren't a task there.
    var asTask: ((String) -> Block?)?
    /// Told when a goal or quest is being put together, and when it no longer is.
    var busy: ((Bool) -> Void)?
    var done: (Made) -> Void
    @State private var text = ""
    @State private var goal: GoalDraft?
    @State private var quest: Block?
    /// Parts changed by hand. Typing more doesn't undo them.
    @State private var touched: Set<Part> = []
    @State private var open: Part?
    @State private var asGoal = false

    static let examples: [(name: String, icon: Icon, text: String)] = [
        ("Finish something", .flag, "Send my application by Friday"), ("Reach a number", .jar, "Save $2,000 by June 30"), ("Build a habit", .flame, "Journal every day for 30 days"),
        ("Show up often", .training, "Gym 3 times a week for 8 weeks"), ("Add it up", .run, "Run 100 miles by May 1"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorField("Say it in your own words") {
                TextField(goalsOnly ? "Save $2,000 by June 30" : "Gym mon wed fri at 5:30pm", text: $text, axis: .vertical).textFieldStyle(.plain).lineLimit(1...3)
            }
            .onChange(of: text) { read() }
            if let g = goal { smart(g) }
            else if let q = quest { board(q) }
            else { starters }
        }
        .onAppear { if !start.isEmpty, text.isEmpty { text = start; read() } }
        .onChange(of: goal == nil && quest == nil) { _, idle in busy?(!idle) }
    }

    // MARK: Reading

    func read() {
        if !goalsOnly, !asGoal, let b = asTask?(text) { show(b); return }
        switch Quick.read(text, today: game.today) {
        case .goal(let g)?: merge(g)
        case .quest(let b)?:
            if goalsOnly || asGoal { merge(draft(from: b)) } else { show(b) }
        case nil: if !touched.isEmpty, goal != nil { return }; goal = nil; quest = nil
        }
    }
    func show(_ b: Block) {
        var n = b
        if touched.contains(.effort), let q = quest { n.effort = q.effort }
        if touched.contains(.look), let q = quest { n.icon = q.icon }
        goal = nil; quest = n
    }
    func merge(_ new: GoalDraft) {
        var g = new
        if let old = goal {
            if touched.contains(.what) { g.title = old.title }
            if touched.contains(.measure) { g.measure = old.measure; g.days = old.days; g.quest = old.quest }
            if touched.contains(.effort) { g.effort = old.effort }
            if touched.contains(.why) { g.why = old.why }
            if touched.contains(.date) { g.date = old.date }
            g.woop = old.woop // never read from the sentence, so always typed by hand
            if touched.contains(.look) { g.icon = old.icon; g.theme = old.theme; g.layout = old.layout; g.boss = old.boss }
        }
        quest = nil; goal = g
    }
    func draft(from b: Block) -> GoalDraft {
        var g = GoalDraft(); g.title = b.title; g.area = b.area; g.icon = b.face; g.effort = b.effort
        if case .weekly(let d) = b.repeats { g.measure = .weekly(times: d.count, weeks: 8); g.days = Set(d); g.quest = b.title; g.time = b.start }
        else if case .once(let d) = b.repeats, d > game.today { g.date = d }
        g.date = g.date ?? g.usualDate(game.today)
        return g
    }
    func change(_ part: Part, _ f: (inout GoalDraft) -> Void) { guard var g = goal else { return }; f(&g); goal = g; touched.insert(part) }

    // MARK: Before anything is typed

    @ViewBuilder var starters: some View {
        Text("Or start from one of these").pixel(16, Theme.soft)
        ForEach(Composer.examples, id: \.name) { e in
            Button { text = e.text } label: {
                HStack(spacing: 10) {
                    IconView(e.icon, size: 26)
                    VStack(alignment: .leading, spacing: 0) { Text(e.name).pixel(17, bold: true); Text(e.text).pixel(15, Theme.soft) }
                    Spacer(minLength: 0)
                }
                .framed(Theme.inset, padding: 9).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        Button {
            var g = GoalDraft(); g.title = ""; g.measure = .steps(["", "", ""]); g.icon = .map; g.area = .career; g.date = game.today + 365; g.theme = .night; g.boss = true
            goal = g; touched = [.measure, .date, .look]; open = .what
        } label: {
            HStack(spacing: 10) {
                IconView(.map, size: 26)
                VStack(alignment: .leading, spacing: 0) { Text("A long journey").pixel(17, bold: true); Text("Several steps, over months or years").pixel(15, Theme.soft) }
                Spacer(minLength: 0)
            }
            .framed(Theme.inset, padding: 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: A quest for the board

    func when(_ q: Block) -> String { q.repeats.words(game.today) + (q.start == nil ? ", any time" : ", " + q.timeText) }

    @ViewBuilder func board(_ q: Block) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                IconView(q.face, size: 32).padding(6).background { PixelRect().fill(Theme.color(q.area).opacity(0.28)) }
                VStack(alignment: .leading, spacing: 2) { Text(q.title).pixel(20, bold: true).fixedSize(horizontal: false, vertical: true); Text(when(q)).pixel(16, Theme.soft) }
                Spacer(minLength: 0)
            }
            EffortPicker(effort: Binding(get: { q.effort }, set: { quest?.effort = $0; touched.insert(.effort) }), worth: { ($0.xp, $0.coins) })
            IconPicker(icon: Binding(get: { q.face }, set: { quest?.icon = $0.rawValue; touched.insert(.look) }))
        }
        .framed()
        Button("Put it on the board") { done(.quest(q)) }.buttonStyle(PixelButton(full: true)).keyboardShortcut(.defaultAction)
        Button("Make it a goal instead") { asGoal = true; merge(draft(from: q)) }.buttonStyle(PixelButton(fill: Theme.inset, text: Theme.ink, full: true))
    }

    // MARK: A SMART goal

    @ViewBuilder func smart(_ g: GoalDraft) -> some View {
        let parts = g.smart(today: game.today)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(parts.enumerated()), id: \.offset) { i, p in
                row(p, [Part.what, .measure, .effort, .why, .date][i], g)
                if i < 4 { Rectangle().fill(Theme.edge.opacity(0.6)).frame(height: 1) }
            }
        }
        .framed()
        woop(g)
        LookPicker(goal: g, open: open == .look) { withAnimation { open = open == .look ? nil : .look } } change: { f in change(.look, f) }
        Button("Set out") { done(.goal(g)) }.buttonStyle(PixelButton(full: true)).disabled(!g.isReady).keyboardShortcut(.defaultAction)
        if !g.isReady { Text(g.title.trimmingCharacters(in: .whitespaces).isEmpty ? "Give it a name under Specific." : g.needsQuest && g.days.isEmpty ? "Pick some days under Achievable." : "Finish the Measurable part.").pixel(16, Theme.accent) }
    }

    /// One letter with what's there so far. Tapping it opens that part.
    @ViewBuilder func row(_ p: (letter: String, name: String, value: String, ready: Bool), _ part: Part, _ g: GoalDraft) -> some View {
        Button { withAnimation { open = open == part ? nil : part } } label: {
            HStack(spacing: 10) {
                letter(p)
                Text(open == part ? "–" : "+").pixel(18, bold: true, Theme.accent)
            }
            .frame(minHeight: 46).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("\(p.name): \(p.value)").accessibilityHint("Opens this part to change it")
        if open == part { editor(part, g).padding(.leading, 42).padding(.bottom, 10) }
    }
    @ViewBuilder func letter(_ p: (letter: String, name: String, value: String, ready: Bool)) -> some View {
        Text(p.letter).pixel(20, bold: true, p.ready ? Theme.cream : Theme.soft).frame(width: 32, height: 32).background { PixelRect(step: 2).fill(p.ready ? Theme.leaf : Theme.edge) }
        VStack(alignment: .leading, spacing: 0) { Text(p.name).pixel(14, Theme.soft); Text(p.value).pixel(17, bold: true).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
        Spacer(minLength: 0)
    }

    // MARK: WOOP, for when it gets hard

    /// The wish is the goal above, so only the other three open.
    @ViewBuilder func woop(_ g: GoalDraft) -> some View {
        let parts = g.woopParts
        VStack(alignment: .leading, spacing: 0) {
            Text("For when it gets hard").pixel(16, Theme.soft).padding(.bottom, 6)
            HStack(spacing: 10) { letter(parts[0]) }.frame(minHeight: 46).accessibilityElement(children: .combine)
            ForEach(1..<4, id: \.self) { i in
                Rectangle().fill(Theme.edge.opacity(0.6)).frame(height: 1)
                row(parts[i], [Part.outcome, .obstacle, .plan][i - 1], g)
            }
        }
        .framed()
    }

    @ViewBuilder func editor(_ part: Part, _ g: GoalDraft) -> some View {
        switch part {
        case .what:
            EditorField("Name") { TextField("Emergency fund", text: Binding(get: { g.title }, set: { t in change(.what) { $0.title = t } })).textFieldStyle(.plain) }
        case .measure: MeasureFields(goal: g) { f in change(.measure, f) }
        case .effort:
            VStack(alignment: .leading, spacing: 10) {
                EffortPicker(effort: Binding(get: { g.effort }, set: { e in change(.effort) { $0.effort = e } }), worth: { worth($0, boss: g.boss) })
                if g.needsQuest || !g.days.isEmpty {
                    EditorField("Quest on the board") { TextField(g.title, text: Binding(get: { g.quest }, set: { t in change(.measure) { $0.quest = t } })).textFieldStyle(.plain) }
                    DayPicker(days: Binding(get: { g.days }, set: { d in change(.measure) { $0.days = d } }))
                }
            }
        case .why: EditorField("Why it matters") { TextField("So I can sleep better", text: Binding(get: { g.why }, set: { t in change(.why) { $0.why = t } })).textFieldStyle(.plain) }
        case .date:
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 6)], spacing: 6) {
                    ForEach([("1 week", 7), ("1 month", 30), ("3 months", 91), ("6 months", 182), ("1 year", 365), ("3 years", 1096)], id: \.1) { name, n in choice(name, g.date == game.today + n) { change(.date) { $0.date = game.today + n } } }
                    choice("No date", g.date == nil) { change(.date) { $0.date = nil } }
                }
                DatePicker(selection: Binding(get: { (g.date ?? game.today + 30).date(minute: 720) }, set: { v in change(.date) { $0.date = Day(v) } }), displayedComponents: .date) { Text("Or pick a day").pixel(16) }
            }
        case .outcome: EditorField("How it will feel to get there") { TextField("I'm ahead instead of scrambling", text: Binding(get: { g.woop.outcome }, set: { t in change(.outcome) { $0.woop.outcome = t } }), axis: .vertical).textFieldStyle(.plain).lineLimit(1...3) }
        case .obstacle: EditorField("If...") { TextField("I'm too tired after work", text: Binding(get: { g.woop.obstacle }, set: { t in change(.obstacle) { $0.woop.obstacle = t } }), axis: .vertical).textFieldStyle(.plain).lineLimit(1...3) }
        case .plan: EditorField("Then I'll...") { TextField("do just ten minutes", text: Binding(get: { g.woop.plan }, set: { t in change(.plan) { $0.woop.plan = t } }), axis: .vertical).textFieldStyle(.plain).lineLimit(1...3) }
        case .look: EmptyView()
        }
    }
    func worth(_ e: Effort, boss: Bool) -> (xp: Int, coins: Int) {
        (e.stepXP + (boss ? Effort.boss.xp : 0), e.stepCoins + (boss ? Effort.boss.coins : 0))
    }
    func choice(_ name: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(name).pixel(16, bold: on, on ? Theme.cream : Theme.ink).frame(maxWidth: .infinity, minHeight: 40).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) } }
            .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// How you'll know it's done.
struct MeasureFields: View {
    var goal: GoalDraft
    var change: ((inout GoalDraft) -> Void) -> Void
    enum Kind: String, CaseIterable, Identifiable { case once = "I'll know", number = "A number", times = "So many times", miles = "Miles", hours = "Hours", streak = "Days in a row", weekly = "Times a week", steps = "Steps"; var id: String { rawValue } }
    var kind: Kind {
        switch goal.measure { case .once: .once; case .number: .number; case .times: .times; case .miles: .miles; case .hours: .hours; case .streak: .streak; case .weekly: .weekly; case .steps: .steps }
    }
    func set(_ k: Kind) {
        change { g in
            switch k {
            case .once: g.measure = .once
            case .number: g.measure = .number(from: 0, to: 10, unit: "")
            case .times: g.measure = .times(20)
            case .miles: g.measure = .miles(50)
            case .hours: g.measure = .hours(20)
            case .streak: g.measure = .streak(30); g.days = Set(1...7)
            case .weekly: g.measure = .weekly(times: 3, weeks: 8)
            case .steps: g.measure = .steps(["", "", ""])
            }
            if g.needsQuest, g.days.isEmpty { g.days = [1, 3, 5] }
            if g.needsQuest, g.quest.isEmpty { g.quest = g.title }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 6)], spacing: 6) {
                ForEach(Kind.allCases) { k in
                    let on = k == kind
                    Button { if !on { set(k) } } label: { Text(k.rawValue).pixel(15, bold: on, on ? Theme.cream : Theme.ink).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 40).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) } }
                        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            fields.id(kind)
        }
    }
    @ViewBuilder var fields: some View {
        switch goal.measure {
        case .once: Text("You'll mark it done yourself.").pixel(16, Theme.soft)
        case .number(let a, let b, let u):
            HStack(spacing: 8) {
                NumberField("From", a) { v in change { $0.measure = .number(from: v, to: b, unit: u) } }
                NumberField("To", b) { v in change { $0.measure = .number(from: a, to: v, unit: u) } }
                EditorField("Unit") { TextField("$, lb, books", text: Binding(get: { u }, set: { v in change { $0.measure = .number(from: a, to: b, unit: v) } })).textFieldStyle(.plain) }
            }
        case .times(let n): NumberField("How many times", Double(n)) { v in change { $0.measure = .times(max(1, Int(min(v, 10_000)))) } }
        case .miles(let n): NumberField("Miles in all", n) { v in change { $0.measure = .miles(min(100_000, max(0.1, v))) } }
        case .hours(let n): NumberField("Hours in all", n) { v in change { $0.measure = .hours(min(100_000, max(0.1, v))) } }
        case .streak(let n): NumberField("Days in a row", Double(n)) { v in change { $0.measure = .streak(max(2, Int(min(v, 3650)))) } }
        case .weekly(let t, let w):
            HStack(spacing: 8) {
                NumberField("Times a week", Double(t)) { v in change { $0.measure = .weekly(times: max(1, Int(min(v, 50))), weeks: w) } }
                NumberField("Weeks", Double(w)) { v in change { $0.measure = .weekly(times: t, weeks: max(1, Int(min(v, 520)))) } }
            }
        case .steps(let list):
            ForEach(list.indices, id: \.self) { i in
                HStack(spacing: 8) {
                    EditorField("Step \(i + 1)") { TextField(["First milestone", "Halfway there", "The finish"][min(i, 2)], text: Binding(get: { i < list.count ? list[i] : "" }, set: { v in change { if case .steps(var l) = $0.measure, i < l.count { l[i] = v; $0.measure = .steps(l) } } })).textFieldStyle(.plain) }
                    if list.count > 2 { Button { change { if case .steps(var l) = $0.measure { l.remove(at: i); $0.measure = .steps(l) } } } label: { Text("×").pixel(18, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Remove step \(i + 1)") }
                }
            }
            Button("Add a step") { change { if case .steps(let l) = $0.measure { $0.measure = .steps(l + [""]) } } }.buttonStyle(.pixelQuiet)
        }
    }
}

struct DayPicker: View {
    @Binding var days: Set<Int>
    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...7, id: \.self) { d in
                let on = days.contains(d)
                Button { if on { days.remove(d) } else { days.insert(d) } } label: {
                    Text(String(Day.weekdayNames[d - 1].prefix(2))).pixel(16, bold: on, on ? Theme.cream : Theme.ink).frame(maxWidth: .infinity, minHeight: 44).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) }
                }
                .buttonStyle(.plain).accessibilityLabel(Day.weekdayNames[d - 1]).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Easy, medium or hard. What it's worth follows, and is shown rather than chosen.
struct EffortPicker: View {
    @Binding var effort: Effort
    var worth: (Effort) -> (xp: Int, coins: Int)
    var body: some View {
        let w = worth(effort)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(Array(Effort.allCases.enumerated()), id: \.element) { i, e in
                    let on = e == effort
                    Button { effort = e } label: {
                        VStack(spacing: 2) {
                            HStack(spacing: 0) { ForEach(0...i, id: \.self) { _ in IconView(.flame, size: 18) } }
                            Text(e.title).pixel(16, bold: on, on ? Theme.cream : Theme.ink)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52).background { PixelRect().fill(on ? Theme.button : Theme.inset) }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel(e.title).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text("Worth \(w.xp) XP and \(w.coins) coins").pixel(14, Theme.soft)
        }
    }
}

struct IconPicker: View {
    @Binding var icon: Icon
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(Icon.choices, id: \.self) { i in
                    let on = i == icon
                    Button { icon = i } label: { IconView(i, size: 28).frame(width: 44, height: 44).background { PixelRect(step: 2).fill(on ? Theme.gold : Theme.inset) }.contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityLabel(i.name).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

/// The trail's icon, land and path, with a small picture of the result.
struct LookPicker: View {
    @Environment(Game.self) private var game
    var goal: GoalDraft
    var open: Bool
    var toggle: () -> Void
    var change: ((inout GoalDraft) -> Void) -> Void
    var icon: Binding<Icon> { Binding(get: { goal.icon }, set: { v in change { $0.icon = v } }) }
    var theme: Binding<TrailTheme?> { Binding(get: { goal.theme }, set: { v in change { $0.theme = v } }) }
    var layout: Binding<TrailLayout> { Binding(get: { goal.layout }, set: { v in change { $0.layout = v } }) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: toggle) {
                HStack(spacing: 10) {
                    TrailThumb(area: goal.area, theme: goal.theme, layout: goal.layout).frame(width: 64, height: 48)
                    IconView(goal.icon, size: 30)
                    VStack(alignment: .leading, spacing: 0) { Text("Its trail").pixel(14, Theme.soft); Text("\(goal.theme?.title ?? "Seasons"), \(goal.layout.title.lowercased())").pixel(17, bold: true) }
                    Spacer(minLength: 0)
                    Text(open ? "–" : "+").pixel(18, bold: true, Theme.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Trail look: \(goal.icon.name), \(goal.theme?.title ?? "Seasons"), \(goal.layout.title)")
            if open {
                TrailLook(area: goal.area, icon: icon, theme: theme, layout: layout)
                Toggle(isOn: Binding(get: { goal.boss }, set: { v in change { $0.boss = v } })) { Text("End it with a boss").pixel(17) }
            }
        }
        .framed()
    }
}

/// Pickers shared by new and existing goals.
struct TrailLook: View {
    var area: Area
    @Binding var icon: Icon
    @Binding var theme: TrailTheme?
    @Binding var layout: TrailLayout
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Icon").pixel(15, Theme.soft)
            IconPicker(icon: $icon)
            Text("Land").pixel(15, Theme.soft)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    tile("Seasons", TrailThumb(area: area, theme: nil, layout: layout), theme == nil) { theme = nil }
                    ForEach(TrailTheme.allCases) { t in tile(t.title, TrailThumb(area: area, theme: t, layout: layout), theme == t) { theme = t } }
                }
            }
            Text("Path").pixel(15, Theme.soft)
            HStack(spacing: 6) { ForEach(TrailLayout.allCases) { l in tile(l.title, TrailThumb(area: area, theme: theme, layout: l), layout == l) { layout = l } } }
        }
    }
    func tile(_ name: String, _ art: TrailThumb, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            VStack(spacing: 3) { art.frame(width: 72, height: 54); Text(name).pixel(13, bold: on, on ? Theme.accent : Theme.soft).lineLimit(1).minimumScaleFactor(0.7) }
                .padding(4).background { PixelRect().fill(on ? Theme.gold : Theme.inset) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A small window onto a trail.
struct TrailThumb: View {
    @Environment(Game.self) private var game
    var area: Area
    var theme: TrailTheme?
    var layout: TrailLayout
    var body: some View { PixelImage(TrailThumbs.draw(area, theme, layout, Season(game.today))) }
}
@MainActor enum TrailThumbs {
    private static var made: [String: PixelCanvas] = [:]
    static func draw(_ a: Area, _ t: TrailTheme?, _ l: TrailLayout, _ s: Season) -> PixelCanvas {
        let k = "\(t?.rawValue ?? a.rawValue)\(l)\(s)"
        if let c = made[k] { return c }
        let c = TrailArt.draw(a, theme: t, layout: l, count: 4, reached: 2, bosses: [], season: s).cropped(0, 80, 192, 144); made[k] = c; return c
    }
}

/// The composer in a sheet, saving what it makes.
struct AddSheet: View {
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    var goalsOnly = false
    /// What was already typed, to carry on from.
    var text = ""
    /// See `Composer.asTask`.
    var asTask: ((String) -> Block?)?
    var body: some View {
        Page {
            HStack {
                Text(goalsOnly ? "New goal" : "Add something").pixel(26, bold: true)
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            Composer(goalsOnly: goalsOnly, start: text, asTask: asTask) { made in
                switch made {
                case .goal(let g): game.goalToShow = game.add(g)
                case .quest(let q): game.add(quest: q)
                }
                dismiss()
            }
        }
        .frame(minWidth: 340, idealWidth: 520, minHeight: 460, idealHeight: 740)
        .dreamy()
    }
}
