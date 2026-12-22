import SwiftUI

/// Makes or changes a goal. A new one starts from the kind of thing it is.
struct GoalEditor: View {
    enum Start: String, CaseIterable, Identifiable {
        case finish, number, habit, total, journey
        var id: String { rawValue }
        var title: String {
            switch self { case .finish: "Finish one thing"; case .number: "Reach a number"; case .habit: "Build a habit"; case .total: "Add it up"; case .journey: "A long journey" }
        }
        var note: String {
            switch self {
            case .finish: "Send an application, clear out the garage"
            case .number: "Save $2,000, get to 185 lb, read 12 books"
            case .habit: "30 days in a row, or 3 times a week"
            case .total: "Run 100 miles, practice for 50 hours"
            case .journey: "A degree, a race, a new career, in steps"
            }
        }
        var icon: Icon { switch self { case .finish: .check; case .number: .star; case .habit: .flame; case .total: .run; case .journey: .map } }
        var days: Int { switch self { case .finish: 7; case .number: 90; case .habit: 35; case .total: 90; case .journey: 365 } }
    }
    /// A quest to put on the board along with the goal.
    struct NewQuest { var title = ""; var days: Set<Int> = Set(1...7) }

    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    var original: Trail?
    @State private var goal: Trail
    @State private var chosen: Bool
    @State private var quests: [String: NewQuest] = [:]
    @State private var confirmDelete = false

    init(original: Trail?) {
        self.original = original
        _goal = State(initialValue: original ?? Trail(id: "goal." + String(UUID().uuidString.prefix(6)).lowercased(), title: "", subtitle: "", area: .home, chapters: []))
        _chosen = State(initialValue: original != nil)
    }

    var body: some View {
        Page {
            HStack {
                Text(original == nil ? "New goal" : "Edit goal").pixel(26, bold: true)
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            if chosen { form } else { starts }
        }
        .frame(minWidth: 340, idealWidth: 540, minHeight: 460, idealHeight: 760)
        .confirmationDialog("Delete \(goal.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete goal", role: .destructive) { game.remove(original!); dismiss() }
        } message: { Text("XP and coins you earned along the way stay yours. Its quests stay on the board.") }
    }

    @ViewBuilder var starts: some View {
        Text("What kind of goal is it?").pixel(19, Theme.soft)
        ForEach(Start.allCases) { k in
            Button { begin(k) } label: {
                HStack(spacing: 12) {
                    IconView(k.icon, size: 32)
                    VStack(alignment: .leading, spacing: 2) { Text(k.title).pixel(20, bold: true); Text(k.note).pixel(16, Theme.soft).multilineTextAlignment(.leading) }
                    Spacer(minLength: 0)
                }
                .framed().contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
    func begin(_ k: Start) {
        let t = game.today, end = t + k.days
        func step(_ g: Chapter.Goal, _ size: Effort?, _ date: Day? = nil) -> Chapter { Chapter(id: newID(), title: "", summary: "", date: date ?? end, goal: g, boss: nil, effort: size) }
        goal.starts = t
        switch k {
        case .finish: goal.chapters = [step(.tap, .easy)]
        case .number: goal.chapters = [step(.amount(start: 0, target: 0, unit: "", from: t), .hard)]
        case .habit:
            goal.chapters = [step(.streak(tags: [], days: 30, from: t), nil)]
            quests[goal.chapters[0].id] = NewQuest()
        case .total: goal.area = .training; goal.chapters = [step(.total(.miles, tags: [], amount: 100, from: t, to: Story.far), .hard)]
        case .journey: goal.chapters = [step(.tap, nil, t + 30), step(.tap, nil, t + 180), step(.tap, .epic, end)]
        }
        chosen = true
    }
    func newID() -> String { goal.id + "." + String(UUID().uuidString.prefix(4)).lowercased() }

    @ViewBuilder var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            EditorField("Goal") { TextField("Emergency fund", text: $goal.title).textFieldStyle(.plain) }
            EditorField("Why it matters") { TextField("Optional", text: $goal.subtitle).textFieldStyle(.plain) }
            HStack {
                Text("Area").pixel(17); Spacer()
                Picker("Area", selection: $goal.area) { ForEach(Area.earning + [.play]) { Text($0.title).tag($0) } }.labelsHidden()
            }
        }
        .framed()
        ForEach(Array(goal.chapters.enumerated()), id: \.element.id) { i, c in
            VStack(alignment: .leading, spacing: 14) {
                if goal.chapters.count > 1 {
                    HStack(spacing: 6) {
                        Text("Step \(i + 1)").pixel(18, bold: true)
                        Spacer()
                        if i > 0 { small("↑", "Move up") { goal.chapters.swapAt(i, i - 1) } }
                        if i < goal.chapters.count - 1 { small("↓", "Move down") { goal.chapters.swapAt(i, i + 1) } }
                        small("×", "Remove step") { goal.chapters.remove(at: i); quests[c.id] = nil }
                    }
                }
                StepFields(step: binding(c.id), area: goal.area, only: goal.chapters.count == 1, quest: Binding(get: { quests[c.id] }, set: { quests[c.id] = $0 }))
            }
            .framed()
        }
        Button("Add a step") { goal.chapters.append(Chapter(id: newID(), title: "", summary: "", date: (goal.chapters.compactMap(\.date).max() ?? game.today) + 30, goal: .tap, boss: nil)) }.buttonStyle(.pixelQuiet)
        if let problem { Text(problem).pixel(16, Theme.accent).fixedSize(horizontal: false, vertical: true) }
        Button(original == nil ? "Set out" : "Save changes", action: save).buttonStyle(PixelButton(full: true)).disabled(problem != nil)
        if original != nil { Button("Delete goal") { confirmDelete = true }.buttonStyle(.pixelQuiet) }
    }
    func small(_ t: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(t).pixel(18, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel(name)
    }
    func binding(_ id: String) -> Binding<Chapter> {
        Binding(get: { goal.chapters.first { $0.id == id } ?? Chapter(id: id, title: "", summary: "", date: nil, goal: .tap, boss: nil) },
                set: { new in if let i = goal.chapters.firstIndex(where: { $0.id == id }) { goal.chapters[i] = new } })
    }

    /// What still has to be filled in, or nil when it's ready.
    var problem: String? {
        if goal.title.trimmingCharacters(in: .whitespaces).isEmpty { return "Give the goal a name." }
        if goal.chapters.isEmpty { return "Add at least one step." }
        for (i, c) in goal.chapters.enumerated() {
            let which = goal.chapters.count > 1 ? "Step \(i + 1)" : "This goal"
            if goal.chapters.count > 1, c.title.trimmingCharacters(in: .whitespaces).isEmpty { return "\(which) needs a name." }
            if case .amount(let a, let b, _, _) = c.goal, a == b { return "\(which) needs a target that's different from where it starts." }
            if let tags = c.goal.tags, tags.isEmpty {
                guard let q = quests[c.id] else { return "\(which) needs to know which quests count." }
                if q.title.trimmingCharacters(in: .whitespaces).isEmpty { return "Name the new quest." }
                if q.days.isEmpty { return "Pick at least one day for the new quest." }
            }
        }
        return nil
    }

    func save() {
        var g = goal, new: [Block] = [], tagging: [(Block, String)] = []
        g.title = g.title.trimmingCharacters(in: .whitespaces); g.subtitle = g.subtitle.trimmingCharacters(in: .whitespaces)
        let live = game.engine.blocks.filter { $0.isLive(game.today) }
        for i in g.chapters.indices {
            var c = g.chapters[i]
            c.title = c.title.trimmingCharacters(in: .whitespaces); c.summary = c.summary.trimmingCharacters(in: .whitespaces)
            if c.title.isEmpty { c.title = g.title }
            if var tags = c.goal.tags {
                // Quests without a tag of their own get one, so only they count.
                for (k, t) in tags.enumerated() where t.hasPrefix("quest:") {
                    let root = String(t.dropFirst(6)), tag = "q-" + root.replacingOccurrences(of: ".", with: "-")
                    tags[k] = tag
                    if !tagging.contains(where: { $0.1 == tag }) { tagging += live.filter { $0.root == root }.map { ($0, tag) } }
                }
                if let q = quests[c.id] {
                    let id = "my." + String(UUID().uuidString.prefix(8)), tag = "q-" + id.replacingOccurrences(of: ".", with: "-"), study = c.goal.isHours
                    new.append(Block(id: id, title: q.title.trimmingCharacters(in: .whitespaces), area: g.area, isQuest: true, effort: .easy, repeats: .weekly(q.days.sorted()), minutes: study || g.area == .study ? 30 : 0, tag: tag))
                    tags.append(tag)
                }
                c.goal = c.goal.with(tags: tags)
            }
            g.chapters[i] = c
        }
        game.save(g, adding: new, tagging: tagging); game.goalToShow = g.id; dismiss()
    }
}

extension Chapter.Goal {
    /// The quests that count, for goals that count quests.
    var tags: [String]? {
        switch self {
        case .tap, .amount: nil
        case .quests(let t, _, _, _), .total(_, let t, _, _, _), .streak(let t, _, _), .weeks(let t, _, _, _): t
        }
    }
    func with(tags t: [String]) -> Self {
        switch self {
        case .tap, .amount: self
        case .quests(_, let n, let a, let b): .quests(tags: t, count: n, from: a, to: b)
        case .total(let m, _, let n, let a, let b): .total(m, tags: t, amount: n, from: a, to: b)
        case .streak(_, let n, let a): .streak(tags: t, days: n, from: a)
        case .weeks(_, let p, let n, let a): .weeks(tags: t, perWeek: p, weeks: n, from: a)
        }
    }
    var isHours: Bool { if case .total(.hours, _, _, _, _) = self { true } else { false } }
}

struct EditorField<Content: View>: View {
    var title: String
    var content: Content
    init(_ title: String, @ViewBuilder _ content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).pixel(15, Theme.soft)
            content.font(Theme.font(17)).foregroundStyle(Theme.ink).padding(10).background { PixelRect().fill(Theme.paper) }
        }
    }
}

/// How one step finishes, and when.
struct StepFields: View {
    enum Kind: String, CaseIterable, Identifiable {
        case tap = "I'll mark it done", amount = "A number I log", times = "Quests, so many times", miles = "Miles from quests", hours = "Hours from quests", streak = "Days in a row", weeks = "Good weeks"
        var id: String { rawValue }
    }
    @Environment(Game.self) private var game
    @Binding var step: Chapter
    var area: Area
    var only: Bool
    @Binding var quest: GoalEditor.NewQuest?
    @State private var showAll = false

    var kind: Kind {
        switch step.goal { case .tap: .tap; case .amount: .amount; case .quests: .times; case .total(.miles, _, _, _, _): .miles; case .total: .hours; case .streak: .streak; case .weeks: .weeks }
    }
    func set(_ k: Kind) {
        let tags = step.goal.tags ?? [], from = step.start ?? game.today
        switch k {
        case .tap: step.goal = .tap; quest = nil
        case .amount: step.goal = .amount(start: 0, target: 0, unit: "", from: from); quest = nil
        case .times: step.goal = .quests(tags: tags, count: 10, from: from, to: Story.far)
        case .miles: step.goal = .total(.miles, tags: tags, amount: 100, from: from, to: Story.far)
        case .hours: step.goal = .total(.hours, tags: tags, amount: 50, from: from, to: Story.far)
        case .streak: step.goal = .streak(tags: tags, days: 30, from: from)
        case .weeks: step.goal = .weeks(tags: tags, perWeek: 3, weeks: 8, from: from)
        }
    }

    var body: some View {
        if !only { EditorField("Name") { TextField("First words", text: $step.title).textFieldStyle(.plain) } }
        EditorField("What done looks like") { TextField("Optional", text: $step.summary, axis: .vertical).textFieldStyle(.plain).lineLimit(1...3) }
        HStack {
            Text("Finishes by").pixel(17); Spacer()
            Picker("Finishes by", selection: Binding(get: { kind }, set: set)) { ForEach(Kind.allCases) { Text($0.rawValue).tag($0) } }.labelsHidden()
        }
        switch step.goal {
        case .tap: EmptyView()
        case .amount(let start, let target, let unit, let from):
            HStack(spacing: 10) {
                NumberField("From", start) { step.goal = .amount(start: $0, target: target, unit: unit, from: from) }
                NumberField("To", target) { step.goal = .amount(start: start, target: $0, unit: unit, from: from) }
                EditorField("Unit") { TextField("$, lb, books", text: Binding(get: { unit }, set: { step.goal = .amount(start: start, target: target, unit: $0, from: from) })).textFieldStyle(.plain) }
            }
        case .quests(let t, let n, let a, let b): NumberField("Times", Double(n)) { step.goal = .quests(tags: t, count: max(1, Int($0)), from: a, to: b) }
        case .total(let m, let t, let n, let a, let b): NumberField(m == .miles ? "Miles" : "Hours", n) { step.goal = .total(m, tags: t, amount: max(0.1, $0), from: a, to: b) }
        case .streak(let t, let n, let a): NumberField("Days in a row", Double(n)) { step.goal = .streak(tags: t, days: max(2, Int($0)), from: a) }
        case .weeks(let t, let p, let n, let a):
            HStack(spacing: 10) {
                NumberField("Times a week", Double(p)) { step.goal = .weeks(tags: t, perWeek: max(1, Int($0)), weeks: n, from: a) }
                NumberField("Weeks", Double(n)) { step.goal = .weeks(tags: t, perWeek: p, weeks: max(1, Int($0)), from: a) }
            }
        }
        if step.goal.tags != nil { counting }
        Toggle(isOn: Binding(get: { step.date != nil }, set: { step.date = $0 ? game.today + 30 : nil })) { Text("Aim for a date").pixel(17) }
        if let d = step.date { DatePicker(selection: Binding(get: { d.date(minute: 720) }, set: { step.date = Day($0) }), displayedComponents: .date) { Text("Date").pixel(17) } }
        HStack {
            Text("Size").pixel(17); Spacer()
            Picker("Size", selection: Binding(get: { step.size }, set: { step.effort = $0 })) { ForEach(Effort.allCases) { e in Text("\(e.title), \(xp(e)) XP").tag(e) } }.labelsHidden()
        }
        Toggle(isOn: Binding(get: { step.boss != nil }, set: { step.boss = $0 ? Boss(name: "The Big One", taunt: "", sprite: "giant", tags: [], from: game.today, needed: 0, unit: "") : nil })) { Text("Make it a boss").pixel(17) }
        if let boss = step.boss {
            HStack(spacing: 10) {
                PixelImage(BossArt.draw(boss.sprite)).frame(width: 64, height: 64)
                EditorField("Boss name") { TextField("The Rainy Day", text: Binding(get: { boss.name }, set: { step.boss?.name = $0 })).textFieldStyle(.plain) }
                Button { step.boss?.sprite = BossArt.all[((BossArt.all.firstIndex(of: boss.sprite) ?? 0) + 1) % BossArt.all.count] } label: { Text("Next").pixel(16, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Next drawing")
            }
        }
    }
    func xp(_ e: Effort) -> Int { var c = step; c.effort = e; return c.xp }

    /// Which quests move it forward: ones on the board, or a new one.
    @ViewBuilder var counting: some View {
        let tags = step.goal.tags ?? []
        VStack(alignment: .leading, spacing: 10) {
            Text("Quests that count").pixel(15, Theme.soft)
            if kind != .miles {
                Toggle(isOn: Binding(get: { quest != nil }, set: { quest = $0 ? .init() : nil })) { Text("Put a new quest on the board").pixel(17) }
                if let q = quest {
                    EditorField("Quest") { TextField("Write one page", text: Binding(get: { q.title }, set: { quest?.title = $0 })).textFieldStyle(.plain) }
                    HStack(spacing: 4) {
                        ForEach(1...7, id: \.self) { d in
                            let on = q.days.contains(d)
                            Button { if on { quest?.days.remove(d) } else { quest?.days.insert(d) } } label: {
                                Text(String(Day.weekdayNames[d - 1].prefix(2))).pixel(16, bold: on, on ? Theme.cream : Theme.ink)
                                    .frame(maxWidth: .infinity, minHeight: 44).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) }
                            }
                            .buttonStyle(.plain).accessibilityLabel(Day.weekdayNames[d - 1]).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
            }
            // The board can hold dozens of quests, so only the chosen ones show until you ask.
            let all = options, open = showAll || quest == nil && tags.isEmpty
            ForEach(open ? all : all.filter { tags.contains($0.tag) }, id: \.tag) { o in
                let on = tags.contains(o.tag)
                Button { step.goal = step.goal.with(tags: on ? tags.filter { $0 != o.tag } : tags + [o.tag]); showAll = true } label: {
                    HStack(spacing: 10) {
                        ZStack { PixelRect(step: 2).fill(Theme.frame); PixelRect(step: 2, inset: 2).fill(on ? Theme.leaf : Theme.paper) }.frame(width: 20, height: 20)
                        IconView(Icon(o.area), size: 18)
                        Text(o.title).pixel(16, bold: on).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
            if all.isEmpty && quest == nil { Text(kind == .miles ? "No quest on the board has miles yet. Add \"miles\" to one in the routine file." : "No quests on the board fit yet. Put a new one there.").pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true) }
            if !open, all.count > tags.count { Button("Choose from the board") { showAll = true }.buttonStyle(.pixelQuiet) }
        }
    }
    /// Quests on the board, grouped by tag, with the goal's own area first.
    var options: [(tag: String, title: String, area: Area)] {
        var out: [(tag: String, title: String, area: Area)] = [], titles: [String: [String]] = [:]
        for b in game.engine.blocks where b.isQuest && b.isLive(game.today) && (kind != .miles || b.miles > 0 || step.goal.tags?.contains(b.tag) == true) && (kind != .hours || b.minutes > 0) {
            let tag = b.tag.isEmpty || b.tag == "custom" ? "quest:" + b.root : b.tag
            if titles[tag] == nil { out.append((tag, "", b.area)) }
            if !(titles[tag]?.contains(b.title) ?? false) { titles[tag, default: []].append(b.title) }
        }
        return out.map { o in
            let t = titles[o.tag]!
            return (o.tag, t.prefix(2).joined(separator: ", ") + (t.count > 2 ? " and \(t.count - 2) more" : ""), o.area)
        }.sorted { ($0.area == area ? 0 : 1, $0.title) < ($1.area == area ? 0 : 1, $1.title) }
    }
}

struct NumberField: View {
    var title: String
    var value: Double
    var change: (Double) -> Void
    @State private var text: String
    init(_ title: String, _ value: Double, _ change: @escaping (Double) -> Void) {
        self.title = title; self.value = value; self.change = change
        _text = State(initialValue: value == 0 ? "" : plain(value))
    }
    var body: some View {
        EditorField(title) {
            TextField("0", text: $text).textFieldStyle(.plain)
                #if os(iOS)
                .keyboardType(.numbersAndPunctuation)
                #endif
                .onChange(of: text) { change(AmountLog.number(text) ?? 0) }.accessibilityLabel(title)
        }
    }
}
