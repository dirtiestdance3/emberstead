import SwiftUI

/// What a sheet is showing. Quests and their day travel together.
struct OpenQuest: Identifiable { var block: Block; var day: Day; var id: String { "\(day.n)\(block.id)" } }

/// The first page: today's tasks, with every list and the bigger goals one tap to the side.
struct TasksView: View {
    enum Span: String, CaseIterable { case today = "Today", lists = "Lists", medium = "Medium term", long = "Long term" }
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    @State private var span = Demo.argument("-view").flatMap { v in Span.allCases.first { $0.rawValue.lowercased().hasPrefix(v) } } ?? .today
    /// A goal opened from the list or from elsewhere in the app.
    @State private var goal = Demo.argument("-goal")
    /// A list opened from Lists.
    @State private var list: TaskFilter?

    var body: some View {
        Page(maxWidth: 680) {
            if let g = game.state.story.first(where: { $0.id == goal }) {
                GoalPage(goal: g, back: span == .today || list != nil ? "Back" : span.rawValue) { goal = nil }
            } else if let list {
                TaskListPage(filter: list, close: { self.list = nil }) { goal = $0 }
            } else {
                PixelSegments(options: Span.allCases.map { ($0, $0.rawValue) }, selection: $span).spot(.spans)
                switch span {
                case .today: TodayList()
                case .lists: ListsView { list = $0 }
                case .medium, .long: GoalList(long: span == .long) { goal = $0 }
                }
            }
        }
        .onAppear(perform: follow)
        .onChange(of: game.goalToShow) { follow() }
        .onChange(of: stage.walk?.at) { follow() }
    }
    func follow() {
        if let v = stage.walk?.stop.view { goal = nil; list = nil; span = v == "goals" ? .medium : .today }
        guard let g = game.goalToShow else { return }
        game.goalToShow = nil
        if let s = game.state.story.first(where: { $0.id == g }) { list = nil; span = GoalList.isLong(s) ? .long : .medium; goal = g }
    }
}

/// Today, and nothing else: what's left, a line to add more, and what's done tucked away.
struct TodayList: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var open: OpenQuest?
    @State private var stats = false
    @State private var showDone = false
    /// Done tasks that have moved out of the way. They wait a moment, so nothing jumps under your finger.
    @State private var tucked: Set<String>?

    var body: some View {
        let s = game.state.todaySummary, done = Set(s.quests.filter(\.done).map(\.id)), away = (tucked ?? done).intersection(done)
        let list = s.quests.filter { !away.contains($0.id) }, left = s.quests.count - done.count, first = list.first { !$0.done }?.id ?? list.first?.id
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text(game.today.long).pixel(24, bold: true).accessibilityAddTraits(.isHeader)
                Text(s.quests.isEmpty ? "Nothing planned" : left == 0 ? "All done" : "\(left) to go").pixel(16, left == 0 && !s.quests.isEmpty ? Theme.good : Theme.soft).contentTransition(.numericText())
            }
            Spacer()
            StatusChip { stats = true }
        }
        if game.state.gloom > 0 { CareRow { stats = true } }
        QuickAdd()
        let late = game.engine.lateTasks()
        if !late.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Late").pixel(16, bold: true, Theme.accent).accessibilityAddTraits(.isHeader)
                ForEach(late) { t in TaskRow(task: t) { open = OpenQuest(block: t.block, day: t.day ?? game.today) } }
            }
        }
        VStack(spacing: 8) {
            DueSteps(day: game.today)
            ForEach(list) { q in QuestRow(quest: q, day: game.today) { open = OpenQuest(block: q.block, day: game.today) }.spot(.quests, if: q.id == first) }
        }
        if left == 0, !s.quests.isEmpty { AllDone() }
        if !away.isEmpty {
            Button { withAnimation(still ? nil : .snappy) { showDone.toggle() } } label: {
                HStack(spacing: 8) { Text("Done").pixel(16, bold: true, Theme.soft); Text("\(away.count)").pixel(16, Theme.soft); Spacer(); Text(showDone ? "–" : "+").pixel(18, bold: true, Theme.soft) }
                    .padding(.horizontal, 4).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Done, \(away.count)").accessibilityHint(showDone ? "Hides them" : "Shows them")
            if showDone { VStack(spacing: 8) { ForEach(s.quests.filter { away.contains($0.id) }) { q in QuestRow(quest: q, day: game.today) { open = OpenQuest(block: q.block, day: game.today) } } } }
        }
        Color.clear.frame(height: 0)
            .task(id: done) {
                if tucked == nil { tucked = done; return }
                try? await Task.sleep(for: .seconds(2.4))
                if !Task.isCancelled { withAnimation(still ? nil : .snappy) { tucked = done } }
            }
            .sheet(item: $open) { QuestDetail(block: $0.block, day: $0.day) }
            .sheet(isPresented: $stats) { StatsSheet() }
    }
}

/// Streak at a glance. Tap for the rest of the numbers.
struct StatusChip: View {
    @Environment(Game.self) private var game
    var action: () -> Void
    var body: some View {
        let g = game.state
        Button(action: action) {
            HStack(spacing: 10) {
                HStack(spacing: 3) { IconView(.flame, size: 24); Text("\(g.streak)").pixel(19, bold: true).contentTransition(.numericText()) }
                CoinLabel(coins: g.coins, size: 17)
            }
            .framed(Theme.inset, padding: 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain).spot(.stats)
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(g.streak)-day streak, \(g.coins) coins").accessibilityHint("Shows your level, streak and bounties")
    }
}

/// One line when the cottage needs you. Gone when it doesn't.
struct CareRow: View {
    @Environment(Game.self) private var game
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                IconView(.heart, size: 22)
                Text("Cottage: \(Vigor.word(game.state.gloom).lowercased())").pixel(16, bold: true, Theme.accent)
                Spacer(minLength: 4)
                PixelBar(value: Double(game.state.health) / 100, fill: Theme.button, height: 12).frame(width: 90)
            }
            .framed(border: Theme.button, padding: 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel("Cottage health").accessibilityValue(Vigor.word(game.state.gloom)).accessibilityHint("Shows what helps")
    }
}

/// Type it, press return, done. It reads days, dates and times, and shows what it understood.
struct QuickAdd: View {
    @Environment(Game.self) private var game
    /// The day to add to. Nil means today.
    var day: Day?
    /// The goal whose list it goes on.
    var goal: String?
    /// On a list, something without a day stays undated instead of landing on today.
    var undated = false
    var flag = false
    @State private var text = ""
    @State private var detail: Draft?
    @FocusState private var typing: Bool
    struct Draft: Identifiable { let id = UUID(); var text: String }

    var found: Quick.Result? { Quick.read(text, today: game.today) }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                IconView(.plus, size: 20)
                TextField("Add a task", text: $text).textFieldStyle(.plain).font(Theme.font(19)).foregroundStyle(Theme.ink)
                    .focused($typing).submitLabel(.done).onSubmit { add() }.accessibilityLabel("Add a task")
                if !text.trimmingCharacters(in: .whitespaces).isEmpty { Button("Add") { add() }.buttonStyle(.pixel) }
                else { Button { detail = Draft(text: "") } label: { Text("•••").pixel(16, bold: true, Theme.soft).frame(width: 40, height: 40).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Add with more options") }
            }
            if let note {
                Button { detail = Draft(text: text) } label: { HStack(spacing: 6) { Text(note).pixel(15, Theme.soft).multilineTextAlignment(.leading); Spacer(minLength: 0); Text("Edit").pixel(15, bold: true, Theme.accent) }.contentShape(Rectangle()) }.buttonStyle(.plain)
            }
        }
        .framed(padding: 9).spot(.add, if: day == nil)
        .sheet(item: $detail, onDismiss: { text = "" }) { AddSheet(text: $0.text) }
    }
    var note: String? {
        if let b = task { return b.repeats.words(game.today) + (b.start == nil ? "" : ", \(b.timeText)") }
        switch found {
        case .quest?: return nil
        case .goal(let g)?: return "Sounds like a goal: \(g.measureText.prefix(1).lowercased() + g.measureText.dropFirst())"
        case nil: return nil
        }
    }
    /// What would be added, if it's a task and not a goal.
    var task: Block? {
        switch found {
        case .quest(let b)?: return placed(b)
        // On a goal's list, "Finish the outline by Friday" is a task with a date, not another goal.
        case .goal(let g)?:
            guard goal != nil, g.measure == .once, let d = g.date else { return nil }
            return placed(Block(id: "", title: g.title, start: g.time, end: g.time.map { $0 + 30 }, area: g.area, effort: g.effort, repeats: .once(d), icon: g.icon.rawValue))
        case nil: return nil
        }
    }
    /// Something without a day of its own goes on the day you're looking at, or stays undated on a list.
    func placed(_ b: Block) -> Block {
        var n = b
        if b.repeats == .once(game.today) {
            let said = text.lowercased()
            if let day { n.repeats = .once(day) } else if undated, b.start == nil, !said.contains("today"), !said.contains("tonight") { n.repeats = .someday }
        }
        if flag { n.flagged = true }
        if let goal {
            n.goal = goal
            // Nothing in the words says what it's about, so it takes after its goal.
            if b.icon == Icon.star.rawValue, let t = game.state.story.first(where: { $0.id == goal })?.trail { n.area = t.area; n.icon = t.face.rawValue }
        }
        return n
    }
    func add() {
        if let b = task { game.add(quest: b); text = ""; typing = true; return }
        switch found {
        case .goal?: typing = false; detail = Draft(text: text)
        default: break
        }
    }
}

struct AllDone: View {
    @Environment(Game.self) private var game
    var body: some View {
        let e = game.state.cottage.energy
        Button { game.cottageToShow = true } label: {
            HStack(spacing: 12) {
                PixelImage(Villager.draw(game.profile.coach, cheer: true).cropped(0, 0, 26, 24)).frame(width: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("That's everything for today.").pixel(19, bold: true)
                    Text(e > 0 ? "You have \(e) energy to spend at the cottage." : "Go sit by the fire.").pixel(16, Theme.soft)
                }
                Spacer(minLength: 0)
            }
            .framed().contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityHint("Opens the cottage")
    }
}

/// Everything behind the status chip: streak, level, cottage and this week's bounties.
struct StatsSheet: View {
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var you = false
    var body: some View {
        let g = game.state, s = g.todaySummary
        Page(maxWidth: 560) {
            HStack { Text("How it's going").pixel(24, bold: true); Spacer(); MusicButton(); Button("Close") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction) }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    IconView(.flame, size: 34)
                    VStack(alignment: .leading, spacing: 0) { Text(g.streak == 0 ? "Light the fire" : "\(g.streak)-day streak").pixel(20, bold: true); Text(streakNote).pixel(15, Theme.soft).fixedSize(horizontal: false, vertical: true) }
                    Spacer(minLength: 0)
                    HStack(spacing: 2) { ForEach(0..<g.restTokens, id: \.self) { _ in IconView(.token, size: 22) } }.accessibilityElement().accessibilityLabel("\(g.restTokens) rest tokens")
                }
                if s.status == .rested { Button("Undo rest day") { game.rest(game.today, false) }.buttonStyle(.pixelQuiet) }
                else if s.status == .pending, g.restTokens > 0 { Button("Take a rest day") { game.rest(game.today, true) }.buttonStyle(.pixelQuiet).accessibilityHint("Uses one rest token to keep your streak") }
            }
            .framed()
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text("Level \(g.level.number), \(g.level.title)").pixel(18, bold: true); Spacer(); Text("\(g.level.into) of \(g.level.needed) XP").pixel(15, Theme.soft) }
                PixelBar(value: g.level.fraction, fill: Theme.gold)
            }
            .framed()
            HealthStrip()
            BountyList(day: game.today)
            Button("You and \(game.profile.coachName)") { you = true }.buttonStyle(PixelButton(fill: Theme.inset, text: Theme.ink, full: true))
        }
        .frame(minWidth: 340, idealWidth: 500, minHeight: 420, idealHeight: 680)
        .sheet(isPresented: $you) { YouSheet() }
    }
    var streakNote: String {
        let g = game.state, more = 3 - g.emberDays
        if g.embers > 0 && (g.wilt == 0 || g.streak > 0) { return "\(more) more good day\(more == 1 ? " relights" : "s relight") \(g.embers) days" }
        switch g.todaySummary.status {
        case .kept: return "Safe for today"
        case .rested: return "Resting today. The streak holds."
        default:
            let m = game.engine.missingRoles(g.todaySummary)
            return m.isEmpty ? "Finish one task to keep it" : "Still to do: a little " + m.map { $0 == .training ? "movement" : "study" }.joined(separator: " and ")
        }
    }
}

struct BountyList: View {
    @Environment(Game.self) private var game
    var day: Day
    var body: some View {
        let list = game.engine.bounties(weekOf: day)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle("This week's bounties", note: "+\(Bounty.coins) coins each")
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

// MARK: - Goals beyond today

/// Goals for the coming months, or for the years. One row each; tap one for everything about it.
struct GoalList: View {
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    var long: Bool
    var open: (String) -> Void
    @State private var adding = false
    @State private var year = false
    @State private var showDone = false

    /// More than six months away, or with no end in sight.
    static func isLong(_ g: GoalState) -> Bool { g.horizon == .long || g.horizon == .open }

    var body: some View {
        let story = game.state.story, going = story.filter { $0.horizon != .finished }
        let list = going.filter { GoalList.isLong($0) == long }.sorted { ($0.end ?? Day(.max), $0.id) < ($1.end ?? Day(.max), $1.id) }
        let done = game.state.monuments.reversed().map { $0 }, target = stage.walk?.goal
        HStack {
            Text(long ? "Six months and beyond" : "The next six months").pixel(18, bold: true)
            Spacer()
            Button { adding = true } label: { HStack(spacing: 6) { IconView(.plus, size: 18); Text("Goal") } }.buttonStyle(.pixel).accessibilityLabel("New goal")
        }
        // On the heading, which is always there. An empty list can't hold a sheet.
        .sheet(isPresented: $adding) { AddSheet(goalsOnly: true) }
        .sheet(isPresented: $year) { YearSheet() }
        if list.isEmpty { Text(long ? "Nothing this far out yet. Think big: a degree, a race, a new career." : "Nothing here yet. Try something you'd like done in the next few months.").pixel(17, Theme.soft).fixedSize(horizontal: false, vertical: true) }
        ForEach(list) { g in
            HStack(spacing: 10) {
                GoalRow(goal: g) { open(g.id) }
                if let c = g.current { BumpButtons(step: c, most: 1).frame(width: 84) }
            }
            .framed().spot(.goals, if: g.id == target || !list.contains { $0.id == target } && g.id == list.first?.id)
        }
        VStack(spacing: 0) {
            if long, !going.isEmpty { link(.calendar, "The year at a glance") { year = true } }
            if long, !going.isEmpty, stage.practice == nil { link(.sun, "See how it all plays out") { stage.startPractice() } }
            if !done.isEmpty { link(.trophy, "Goals reached: \(done.count)") { withAnimation(.snappy) { showDone.toggle() } } }
        }
        if showDone { ForEach(done) { g in GoalRow(goal: g) { open(g.id) }.framed(Theme.inset) } }
    }
    func link(_ icon: Icon, _ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { HStack(spacing: 10) { IconView(icon, size: 22); Text(title).pixel(17); Spacer(); Text("›").pixel(20, bold: true, Theme.soft) }.frame(minHeight: 46).padding(.horizontal, 4).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
}

struct YearSheet: View {
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int?
    var body: some View {
        let y = year ?? game.today.year
        Page(maxWidth: 680) {
            HStack {
                Button { year = y - 1 } label: { Text("‹").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Previous year")
                Text(String(y)).pixel(24, bold: true)
                Button { year = y + 1 } label: { Text("›").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Next year")
                Spacer()
                Button("Close") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            YearPage(year: y)
        }
        .frame(minWidth: 340, idealWidth: 620, minHeight: 460, idealHeight: 720)
        .onChange(of: game.goalToShow) { if game.goalToShow != nil { dismiss() } }
    }
}

// MARK: - The picture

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
