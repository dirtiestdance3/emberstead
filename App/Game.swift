import SwiftUI
import Observation

/// The running game: owns the journal, recomputes the state, and tells the services.
@MainActor @Observable
final class Game {
    private(set) var journal: Journal
    private(set) var engine: Engine
    private(set) var state: GameState
    private(set) var now: Date
    private(set) var line: Coach.Line
    var celebrations: [Coach.Celebration] = []
    var cheering = false
    var notice: String?
    /// The cottage has gone downhill since you last looked.
    private(set) var setback = false
    @ObservationIgnored private var gloomSeen = 0
    @ObservationIgnored private var practicing = false

    @ObservationIgnored private let store: SaveStore
    @ObservationIgnored let sync: SyncFolder
    @ObservationIgnored private let reminders = ReminderService()
    @ObservationIgnored private let health = HealthService()
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var praise: (line: Coach.Line, until: Date)?
    @ObservationIgnored private var routineSync: RoutineSync
    @ObservationIgnored private var routineMark: String?
    @ObservationIgnored private var routineBusy = false
    @ObservationIgnored private var routineMissing: Date?
    @ObservationIgnored private var lastBroken: String?
    /// What's wrong with the routine file right now, and when it last matched the app.
    private(set) var routineProblems: [Routine.Problem] = []
    private(set) var routineChecked: Date?
    /// A routine waiting for a yes before it replaces most of the current one.
    var pendingRoutine: PendingRoutine?
    struct PendingRoutine: Identifiable { let id = UUID(); var name: String; var summary: Routine.Summary; var text: String; var inFolder: Bool }
    @ObservationIgnored private var clockOffset: TimeInterval
    @ObservationIgnored let isDemo: Bool

    init(demo: Demo? = Demo.fromLaunchArguments()) {
        isDemo = demo != nil
        store = SaveStore(inMemory: demo != nil)
        sync = SyncFolder(enabled: demo == nil)
        routineSync = store.loadRoutineSync()
        clockOffset = demo.map { $0.date.timeIntervalSinceNow } ?? 0
        let start = Date().addingTimeInterval(clockOffset)
        let loaded = demo?.journal ?? store.load()
        journal = loaded; now = start
        let e = Engine(loaded, today: Day(start, resetHour: loaded.profile.resetHour))
        let s = e.state()
        engine = e; state = s
        line = Coach.greeting(e, s, minute: Game.dayMinute(start, reset: loaded.profile.resetHour))
        Theme.readable = s.profile.readableText
        if let message = store.problem { notice = message }
        if !isDemo { gloomSeen = UserDefaults.standard.integer(forKey: "gloomSeen") }
        lookForSetback()
    }

    /// A copy to play forward. It lives in memory only: no saving, syncing or reminders.
    convenience init(practicing journal: Journal, at now: Date) { self.init(demo: Demo(date: now, journal: journal)); practicing = true; setback = false }

    /// Plays days the way a steady person would, then moves the clock on.
    func playForward(_ days: Int) {
        let before = engine, old = state
        for _ in 0..<days {
            var t = stamp()
            for k in Practice.play(today, journal: journal) { journal.add(Entry(at: t, kind: k)); t += 1 }
            let tomorrow = (today + 1).date(minute: 1200)
            clockOffset = tomorrow.timeIntervalSinceNow
            recompute()
        }
        // Over several days, only the moments worth stopping for.
        celebrations += remember(Coach.celebrations(before: before, old, after: engine, state)).filter { c in
            switch c.kind { case .chapter, .boss, .goal: true; default: false }
        }
    }

    /// Turns a described goal into a trail, with its quest on the board. Returns the trail's id.
    @discardableResult func add(_ g: GoalDraft) -> String {
        let id = "goal." + String(UUID().uuidString.prefix(6)).lowercased(), made = g.build(id: id, today: today)
        save(made.goal, adding: made.quests)
        return id
    }
    func add(quest q: Block) {
        var b = q
        b.id = "my." + String(UUID().uuidString.prefix(8))
        let k = Plan.add(b, journal: journal, today: today)
        quietly("Added: \(b.title), \(b.repeats.words(today).lowercased())", b.face, [k], undo: { if case .block(let made, _) = k { [.block(made, deleted: true)] } else { [] } }())
        Sounds.shared.play(.tick(1))
        askForAlerts(b)
    }

    static func minute(of date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
    /// Minutes since midnight of the game day. Past midnight it keeps counting up from 1440.
    var minute: Int { Game.dayMinute(now, reset: journal.profile.resetHour) }
    static func dayMinute(_ date: Date, reset: Int) -> Int { let m = minute(of: date); return m < reset * 60 ? m + 1440 : m }
    var today: Day { state.today }
    var profile: Profile { state.profile }

    // MARK: Changing things

    private func stamp() -> Int64 {
        // Always later than anything already saved, even if a synced device's clock runs fast.
        max(Int64(Date().timeIntervalSince1970 * 1000), (journal.entries.values.map(\.at).max() ?? 0) + 1)
    }
    func add(_ kinds: [Entry.Kind], celebrate: Bool = true) {
        let before = engine, old = state
        record(kinds)
        if celebrate { celebrations += remember(Coach.celebrations(before: before, old, after: engine, state)) }
        changed()
    }
    private func record(_ kinds: [Entry.Kind]) {
        var t = stamp()
        for k in kinds { journal.add(Entry(at: t, kind: k)); t += 1 }
        recompute()
    }
    /// Notes the day a goal was reached, so its story stays right however long ago it was.
    private func remember(_ list: [Coach.Celebration]) -> [Coach.Celebration] {
        let goals = list.compactMap { c -> String? in if case .goal(let id) = c.kind, journal.reached(id) == nil { id } else { nil } }
        if !goals.isEmpty { record(goals.map { .reached(goal: $0, day: today) }) }
        // The finale comes last. Nothing should follow it.
        func isGoal(_ c: Coach.Celebration) -> Bool { if case .goal = c.kind { true } else { false } }
        return list.filter { !isGoal($0) } + list.filter(isGoal)
    }

    // MARK: The moment something gets done

    /// What was just done, on show for a few seconds.
    private(set) var moment: Moment?
    private(set) var pulse = Pulse()
    /// Bigger celebrations wait until the small one has landed.
    private(set) var hold = false
    /// Set to see a goal's finale again.
    var finaleAgain: String?

    private func feel(_ k: Pulse.Kind) { pulse = Pulse(n: pulse.n + 1, kind: k) }

    /// Records something worth feeling good about, and everything that comes with it.
    private func reward(_ m: Moment, _ kinds: [Entry.Kind], sound: (GameState) -> Chiptune.Sound) {
        let before = engine, old = state
        record(kinds)
        let list = remember(Coach.celebrations(before: before, old, after: engine, state))
        var m = m; m.gains = Rewards.gains(old.story, state.story)
        moment = m; feel(.tick)
        // A bigger moment has its own sound coming.
        let big = list.contains { switch $0.kind { case .goal, .boss, .chapter: true; default: false } }
        Sounds.shared.play(big ? .tick(8) : sound(state))
        if !list.isEmpty {
            hold = true; celebrations += list
            Task { try? await Task.sleep(for: .seconds(1.1)); hold = false }
        }
        changed()
    }
    /// A change that can be taken back but earns nothing.
    private func quietly(_ title: String, _ icon: Icon, _ kinds: [Entry.Kind], undo: [Entry.Kind]) {
        change(kinds); moment = Moment(title: title, icon: icon, undo: undo); feel(.light)
    }
    func undo() {
        guard let m = moment, !m.undo.isEmpty else { return }
        moment = nil; celebrations = []; hold = false; praise = nil; cheering = false
        add(m.undo, celebrate: false); Sounds.shared.play(.undo); feel(.undo)
    }
    func clear(_ id: UUID) { if moment?.id == id { moment = nil } }
    func add(_ kind: Entry.Kind, celebrate: Bool = true) { add([kind], celebrate: celebrate) }

    private func recompute() {
        now = Date().addingTimeInterval(clockOffset)
        engine = Engine(journal, today: Day(now, resetHour: journal.profile.resetHour))
        state = engine.state()
        Theme.readable = state.profile.readableText
        if let p = praise, p.until > Date() { line = p.line } else { line = Coach.greeting(engine, state, minute: minute) }
    }
    /// Called when time passes or the app comes back to the front.
    func tick() { recompute(); lookForSetback() }

    // MARK: The cottage

    private func lookForSetback() {
        guard profile.onboarded, !practicing else { return }
        if state.gloom > gloomSeen { setback = true } else if state.gloom < gloomSeen { seeGloom() }
    }
    private func seeGloom() { gloomSeen = state.gloom; if !isDemo { UserDefaults.standard.set(gloomSeen, forKey: "gloomSeen") } }
    func faceSetback() { setback = false; seeGloom() }

    /// Does something around the cottage. Nil means it can't be done now.
    @discardableResult func tend(_ act: Cottage.Act) -> (find: Find?, coins: Int)? {
        guard let k = Cottage.perform(act, state) else { return nil }
        add(k); seeGloom()
        if case .tend(_, _, let f, let c) = k, f != nil || c > 0 { Sounds.shared.play(.coin); feel(.tick) } else { Sounds.shared.play(.tick(1)); feel(.light) }
        if case .tend(_, _, let f, let c) = k { return (f.flatMap(Cottage.find), c) }
        return (nil, 0)
    }
    /// The tour is over. Going the whole way round earns a little something.
    func finishTour(_ whole: Bool) {
        if whole { add(.award(id: "tour", title: "Shown around", xp: Tour.gift.xp, coins: Tour.gift.coins), celebrate: false) }
        update { $0.toured = true }
    }

    private func changed() {
        store.save(journal)
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await self?.settle()
        }
    }
    private func settle() async {
        guard !isDemo else { return }
        await exchange()
        scheduleReminders()
        WidgetBridge.publish(engine, state, minute: minute)
    }
    private func exchange() async {
        guard let theirs = await sync.exchange(journal) else { return }
        // Merged into the current journal, not a copy, so nothing checked off meanwhile is lost.
        if journal.merge(theirs) { store.save(journal); recompute() }
        await exchangeRoutine()
    }

    // MARK: The routine file

    /// Brings the app and the routine file into agreement, whichever one changed.
    func exchangeRoutine(approved: Bool = false) async {
        guard !isDemo, profile.onboarded, !routineBusy else { return }
        routineBusy = true; defer { routineBusy = false }
        for text in await sync.takeConflicts() { _ = await take(text) }
        for _ in 0..<4 {
            guard let found = await sync.readRoutine() else { return }
            var text: String?
            switch found {
            case .text(let t): text = t; routineMissing = nil
            case .notReady: return
            case .missing(let others):
                // On a device that just joined, give iCloud time to deliver the file.
                if others {
                    if routineMissing == nil { routineMissing = Date() }
                    if Date().timeIntervalSince(routineMissing!) < 90 { return }
                }
            }
            let step = routineSync.step(text, journal: journal, today: today, now: Int64(Date().timeIntervalSince1970 * 1000), approved: approved)
            store.save(routineSync)
            switch step {
            case .nothing: return await settled()
            case .write(let new):
                if await sync.writeRoutine(new, replacing: text) { return await settled() }
            case .apply(let kinds, let summary, let backup):
                await sync.keepCopy(backup)
                add(kinds, celebrate: false)
                notice = "Routine file loaded: \(summary.text)."
            case .ask(let summary, let name):
                if pendingRoutine?.text != text { pendingRoutine = PendingRoutine(name: name, summary: summary, text: text ?? "", inFolder: true) }
                routineProblems = []
                return
            case .problems(let list):
                routineProblems = list
                await sync.writeNotes(problems: list)
                if lastBroken != text { lastBroken = text; notice = "Your routine file has a problem. \(list[0]) Your last good routine is still active." }
                routineMark = await sync.routineMark()
                return
            }
        }
    }
    private func take(_ text: String) async -> Bool {
        guard case .apply(let kinds, _, let backup) = routineSync.step(text, journal: journal, today: today, now: Int64(Date().timeIntervalSince1970 * 1000)) else { return false }
        await sync.keepCopy(backup); add(kinds, celebrate: false); return true
    }
    private func settled() async {
        if pendingRoutine?.inFolder == true { pendingRoutine = nil }
        routineProblems = []; lastBroken = nil; routineChecked = Date()
        await sync.writeNotes(problems: [])
        routineMark = await sync.routineMark()
    }
    /// Called every few seconds while the app is open, so edits to the file show up right away.
    func glanceAtRoutine() async {
        guard !isDemo, profile.onboarded, !routineBusy, let mark = await sync.routineMark(), mark != routineMark else { return }
        routineMark = mark
        await exchangeRoutine()
    }
    /// Loads a routine from any file. It asks first, and shows what would change.
    func openRoutine(_ url: URL) {
        let open = url.startAccessingSecurityScopedResource(); defer { if open { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url), let text = String(data: d, encoding: .utf8) else { notice = "That file couldn't be opened."; return }
        do {
            let c = try RoutineSync.load(text, journal: journal, today: today)
            if c.entries.isEmpty { notice = "That routine is already loaded." }
            else { pendingRoutine = PendingRoutine(name: c.name, summary: c.summary, text: text, inFolder: false) }
        } catch let p as Routine.Problems { notice = "That routine can't be loaded. \(p.list[0])" + (p.list.count > 1 ? " And \(p.list.count - 1) more." : "") }
        catch { notice = "That routine can't be loaded." }
    }
    func acceptRoutine() async {
        guard let p = pendingRoutine else { return }
        pendingRoutine = nil
        if p.inFolder { await exchangeRoutine(approved: true); return }
        guard let c = try? RoutineSync.load(p.text, journal: journal, today: today) else { return }
        await sync.keepCopy(Routine(journal, today: today).copy)
        add(c.entries, celebrate: false)
        notice = "\(p.name) is loaded: \(c.summary.text)."
    }
    /// Keeps the app's routine. If the file in the folder was the other one, it's set aside, not lost.
    func declineRoutine() async {
        guard let p = pendingRoutine else { return }
        pendingRoutine = nil
        if p.inFolder { await sync.keepCopy(p.text, note: " not loaded"); await replaceRoutineFile() }
    }
    /// Writes the app's version over the file, for when the file is broken or unwanted.
    func replaceRoutineFile() async {
        guard case .text(let old)? = await sync.readRoutine() else { return }
        if !routineProblems.isEmpty { await sync.keepCopy(old, note: " with problems") }
        if await sync.writeRoutine(Routine(journal, today: today).file, replacing: old) { await exchangeRoutine() }
    }
    var routineCopy: Data { Data(Routine(journal, today: today).copy.utf8) }
    /// Everything that happens on launch and on return to the app.
    func wake() async {
        tick()
        guard !isDemo else { return }
        await exchange()
        await readHealth()
        await settle()
    }

    // MARK: Quests

    func set(_ q: QuestState, on day: Day, to value: Double, minimum: Bool = false, from: CGPoint? = nil) {
        guard day <= today else { notice = "That quest unlocks on \(day.long)."; return }
        let v = min(1, max(0, value)), worth = engine.worth(q.block)
        let entry = Entry.Kind.progress(day: day, quest: q.block.id, value: v, earned: worth)
        if v <= q.value { add(entry, celebrate: false); moment = nil; Sounds.shared.play(.undo); feel(.undo) }
        else {
            let part = v - q.value
            let m = Moment(title: q.block.title, icon: q.block.face, xp: Int((Double(worth.xp) * part).rounded()), coins: Int((Double(worth.coins) * part).rounded()), from: from,
                           undo: [.progress(day: day, quest: q.block.id, value: q.value, earned: worth)])
            reward(m, [entry]) { s in day == s.today ? .climb(max(1, s.todaySummary.doneCount), of: s.todaySummary.quests.count) : .tick(4) }
            cheer(q.block, minimum: minimum)
        }
    }
    private func cheer(_ b: Block, minimum: Bool = false) {
        let line = Coach.praise(b, minimum: minimum, streak: state.streak, seed: abs(b.id.hashValue % 97))
        praise = (line, Date().addingTimeInterval(20)); self.line = line
        cheering = true
        Task { try? await Task.sleep(for: .seconds(3)); cheering = false }
    }
    /// Tapping the box: counters go up one, everything else flips.
    func tap(_ q: QuestState, on day: Day, from: CGPoint? = nil) {
        if q.done { set(q, on: day, to: 0) }
        else if q.block.target > 1 { set(q, on: day, to: Double(q.count + 1) / Double(q.block.target), from: from) }
        else { set(q, on: day, to: 1, from: from) }
    }
    /// Ticks one line of a quest's checklist. The last one finishes the quest.
    /// Returns whether that finished it.
    @discardableResult func tick(_ step: Int, of q: QuestState, on day: Day) -> Bool {
        let b = q.block, at = b.tickDay(day)
        var s = journal.ticks(at, b.id)
        if s.contains(step) { s.remove(step) } else { s.insert(step) }
        add(.ticks(day: at, quest: b.id, steps: s.sorted()), celebrate: false); feel(.light)
        guard s.count == b.steps.count, !q.done, b.isQuest, b.target == 1 else { return false }
        // Something done once can be done before its day, or without one.
        if b.isSingle, b.isUndated || day > today { finish(TaskItem(quest: q, day: b.isUndated ? nil : day, late: false)); return true }
        if day <= today { set(q, on: day, to: 1); return true }
        return false
    }
    // MARK: Lists

    /// Every open task, sorted into lists.
    var board: TaskBoard { engine.board(state.story) }

    /// Finishes a task from a list. A one-time task without a date, or with one still to come, is done today.
    func finish(_ t: TaskItem, from: CGPoint? = nil) {
        let b = t.block
        if let d = t.day, d <= today || !b.isSingle { tap(t.quest, on: d, from: from); return }
        let moved = Plan.doToday(b, journal: journal, today: today), worth = engine.worth(b)
        let m = Moment(title: b.title, icon: b.face, xp: worth.xp, coins: worth.coins, from: from,
                       undo: [.progress(day: today, quest: b.id, value: 0, earned: worth), .block(b, deleted: false)])
        reward(m, moved.entries + [.progress(day: today, quest: b.id, value: 1, earned: worth)]) { s in .climb(max(1, s.todaySummary.doneCount), of: s.todaySummary.quests.count) }
        cheer(b)
    }
    func flag(_ b: Block) {
        var n = b; n.flagged = b.flagged == true ? nil : true
        quietly(n.flagged == true ? "Flagged: \(b.title)" : "Unflagged: \(b.title)", .flag, [.block(n, deleted: false)], undo: [.block(b, deleted: false)])
    }
    /// Puts a one-time task on today's list.
    func bringToToday(_ b: Block) {
        var n = b; n.repeats = .once(today); n.from = nil; n.until = nil; n.skip = []
        let k = Plan.edit(b, to: n, journal: journal, today: today)
        quietly("Today: \(b.title)", b.face, k, undo: restore(b, k))
    }
    func discard(_ b: Block) {
        let k = Plan.remove(b, journal: journal, today: today)
        quietly("Removed: \(b.title)", b.face, k, undo: restore(b, k))
    }
    /// Puts a task back as it was, and takes away any new version of it.
    private func restore(_ b: Block, _ kinds: [Entry.Kind]) -> [Entry.Kind] {
        var out: [Entry.Kind] = []
        for case .block(let made, _) in kinds where made.id != b.id { out.append(.block(made, deleted: true)) }
        return out + [.block(b, deleted: false)]
    }
    /// Asks to send notifications the first time a task needs one.
    private func askForAlerts(_ b: Block) {
        guard !isDemo, b.alert != nil || b.place != nil else { return }
        Task {
            if await reminders.requestPermission() { scheduleReminders() }
            else { notice = "Your reminder is saved, but notifications are off. You can allow them for Emberstead in system Settings." }
        }
    }
    private func scheduleReminders() { reminders.schedule(Reminders.yours(engine, minute: minute), Reminders.plan(engine, minute: minute), places: Reminders.places(engine)) }

    func rest(_ day: Day, _ used: Bool) { add(.restToken(day: day, used: used)) }

    func save(_ new: Block, replacing old: Block?) {
        change(old.map { Plan.edit($0, to: new, journal: journal, today: today) } ?? [Plan.add(new, journal: journal, today: today)])
        if new.alert != old?.alert || new.place != old?.place { askForAlerts(new) }
    }
    func remove(_ b: Block) { change(Plan.remove(b, journal: journal, today: today)) }
    func skip(_ b: Block, on day: Day) {
        var n = b; n.skip.append(day)
        quietly("Skipped: \(b.title)", b.face, [.block(n, deleted: false)], undo: [.block(b, deleted: false)])
    }
    /// Whether moving it to the next day makes sense: not if it's already on then.
    func canPostpone(_ b: Block, from day: Day) -> Bool { !b.occurs(on: day + 1) }
    func postpone(_ b: Block, from day: Day) {
        if case .once = b.repeats {
            var n = b; n.repeats = .once(day + 1)
            quietly("Tomorrow: \(b.title)", b.face, [.block(n, deleted: false)], undo: [.block(b, deleted: false)]); return
        }
        var n = b, copy = b
        n.skip.append(day)
        copy.id = "my." + String(UUID().uuidString.prefix(8)); copy.repeats = .once(day + 1); copy.from = nil; copy.until = nil; copy.skip = []
        quietly("Tomorrow: \(b.title)", b.face, [.block(n, deleted: false), .block(copy, deleted: false)], undo: [.block(b, deleted: false), .block(copy, deleted: true)])
    }
    /// Changes to the routine itself. Nothing already earned is lost.
    private func change(_ kinds: [Entry.Kind]) { add(kinds + Routine.keepsakes(kinds, journal: journal, today: today), celebrate: false) }

    // MARK: Story, shop, settings

    func finish(_ c: ChapterState, _ done: Bool, from: CGPoint? = nil) {
        guard done else { add(.chapter(id: c.id, done: false, day: today), celebrate: false); moment = nil; Sounds.shared.play(.undo); feel(.undo); return }
        reward(Moment(title: c.chapter.title, icon: .flag, xp: c.chapter.xp, coins: c.chapter.coins, from: from, undo: [.chapter(id: c.id, done: false, day: today)]), [.chapter(id: c.id, done: true, day: today)]) { _ in .step }
    }
    func move(_ c: ChapterState, to day: Day) {
        guard var t = engine.trails.first(where: { $0.chapters.contains { $0.id == c.id } }), let i = t.chapters.firstIndex(where: { $0.id == c.id }) else { return }
        t.chapters[i].date = day; change([.trail(t, deleted: false)])
    }

    /// Where a number goal stands today.
    func log(_ step: String, _ value: Double) {
        guard let c = self.step(step)?.step, case .amount(_, _, let unit, _) = c.chapter.goal else { return }
        let xp = 0, title = "\(c.chapter.title): \(quantity(value, unit))"
        reward(Moment(title: title, icon: self.step(step)?.goal.trail.face ?? .star, xp: xp, step: step, undo: [.log(step: step, day: today, value: c.have)]), [.log(step: step, day: today, value: value)]) { _ in .log }
    }
    /// Adds to a number without having to work out the new total.
    func bump(_ c: ChapterState, by v: Double) { log(c.id, ((c.have + v) * 100).rounded() / 100) }
    func goals(for b: Block, on day: Day) -> [GoalState] { engine.goals(for: b, on: day, in: state.story) }
    func step(_ id: String) -> (goal: GoalState, step: ChapterState)? {
        for g in state.story { if let c = g.chapters.first(where: { $0.id == id }) { return (g, c) } }
        return nil
    }
    /// Saves a goal, any quests made for it, and quests that need a tag so it can count them.
    func save(_ goal: Trail, adding quests: [Block] = [], tagging: [(Block, String)] = []) {
        var kinds = quests.map { Plan.add($0, journal: journal, today: today) }
        for (b, tag) in tagging { var n = b; n.tag = tag; kinds += Plan.edit(b, to: n, journal: journal, today: today) }
        change(kinds + [.trail(goal, deleted: false)])
    }
    func remove(_ goal: Trail) { change([.trail(goal, deleted: true)]) }
    /// Set to open a goal's page.
    var goalToShow: String?
    /// Set to go to the cottage.
    var cottageToShow = false

    func owns(_ i: ShopItem) -> Bool { i.cost == 0 || journal.owns(i.id) }
    func buy(_ i: ShopItem) {
        guard !owns(i) else { return }
        guard state.coins >= i.cost else { notice = "\(i.cost - state.coins) more coins to go for the \(i.name.lowercased())."; return }
        add(.buy(item: i.id, cost: i.cost), celebrate: false); Sounds.shared.play(.coin); feel(.light)
        if i.slot == .decoration { update { $0.decorations.append(i.value) } }
    }
    func toggleDecoration(_ i: ShopItem) {
        update { p in if p.decorations.contains(i.value) { p.decorations.removeAll { $0 == i.value } } else { p.decorations.append(i.value) } }
    }
    func redeem(_ r: RealReward) {
        guard state.coins >= r.cost else { notice = "\(r.cost - state.coins) more coins to go."; return }
        add(.redeem(title: r.title, cost: r.cost, day: today), celebrate: false)
        notice = "Enjoy it. You earned this one: \(r.title)."
    }
    func update(_ change: (inout Profile) -> Void) {
        var p = profile; change(&p)
        if p != profile { add(.profile(p), celebrate: false) }
    }
    /// How a new homestead starts: with a few gentle habits, with nothing, or from a routine file.
    enum Beginning: Equatable { case starter(Starter), file(name: String, text: String) }
    func begin(_ start: Beginning, _ change: (inout Profile) -> Void) {
        add([.began(today)], celebrate: false)
        // The built-in plan belongs to somebody. A new homestead never keeps it.
        switch start {
        case .starter(let s): add(s.entries(journal, today: today), celebrate: false)
        case .file(_, let text):
            add(Starter.empty.entries(journal, today: today), celebrate: false)
            add((try? RoutineSync.load(text, journal: journal, today: today).entries) ?? [], celebrate: false)
        }
        // Settings from the file stay, unless they were changed here.
        var p = profile; change(&p); p.onboarded = true
        add([.profile(p)], celebrate: false)
        if p.reminders { Task { await askForReminders() } }
    }

    // MARK: Services

    func askForReminders() async {
        guard !isDemo else { return }
        if await reminders.requestPermission() { scheduleReminders() }
        else { update { $0.reminders = false }; notice = "Reminders are off. You can allow notifications for Emberstead in system Settings." }
    }
    var healthAvailable: Bool { health.isAvailable }
    func connectHealth() async {
        guard await health.requestPermission() else { notice = "Apple Health didn't connect. Check Settings, Health, Data Access."; return }
        update { $0.health = true }
        await readHealth()
    }
    private func readHealth() async {
        guard profile.health, health.isAvailable else { return }
        let samples = await health.samples(resetHour: profile.resetHour)
        let found = HealthMatch.completions(engine, samples)
        guard !found.isEmpty else { return }
        add(found.map { .progress(day: $0.day, quest: $0.block.id, value: 1, earned: engine.worth($0.block)) })
        notice = "Apple Health filled in \(found.count) quest\(found.count == 1 ? "" : "s")."
    }
    func useSyncFolder(_ url: URL) async {
        if sync.choose(url) { await exchange(); notice = await sync.isInCloud() == false ? "\(url.lastPathComponent) isn't in iCloud Drive, so your other devices can't see it." : "Syncing with \(url.lastPathComponent)." } else { notice = "Emberstead couldn't open that folder." }
    }
    /// A second device picks up the existing homestead instead of starting its own.
    /// Setting up again here would replace the character and settings everywhere.
    func join(_ url: URL) async {
        guard sync.choose(url) else { notice = "Emberstead couldn't open that folder."; return }
        await exchange()
        guard profile.onboarded else {
            sync.forget()
            notice = "No homestead in \(url.lastPathComponent) yet. Pick the iCloud Drive folder you chose on your other device, in Settings. If it's the right one, give iCloud a minute."
            return
        }
        notice = "Welcome back, \(profile.playerName.isEmpty ? "neighbor" : profile.playerName)."
        #if os(iOS)
        if profile.reminders { _ = await reminders.requestPermission() }
        #endif
        await settle()
    }
    func exportData() -> Data { (try? SaveStore.encoder.encode(journal)) ?? Data() }
    func importBackup(_ data: Data) {
        guard let j = try? JSONDecoder().decode(Journal.self, from: data) else { notice = "That file isn't an Emberstead save."; return }
        journal.merge(j); recompute(); changed(); notice = "Backup merged in."
    }
}

/// Launch arguments that open the app on sample progress, for screenshots and testing:
/// `-demo 24 -demoTime 1105 -tab calendar`
struct Demo {
    var date: Date
    var journal: Journal

    static func argument(_ name: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    static func fromLaunchArguments() -> Demo? {
        let minute = argument("-demoTime").flatMap { Int($0) } ?? 1100
        // `-demo new` is a first launch that saves nothing.
        if argument("-demo") == "new" { return Demo(date: Sample.start.date(minute: minute), journal: Journal()) }
        guard let days = argument("-demo").flatMap({ Int($0) }) else { return nil }
        return make(days: days, minute: minute)
    }
    /// Plays `days` days of the sample routine, missing a quest here and there.
    static func make(days: Int, minute: Int) -> Demo {
        var j = Sample.journal(); var t: Int64 = 1_000
        func add(_ k: Entry.Kind) { j.add(Entry(id: "demo\(t)", at: t, kind: k)); t += 1 }
        let start = Sample.start
        var p = Profile(); p.onboarded = true; p.toured = true; p.decorations = ["lanterns"]
        add(.began(start)); add(.profile(p)); add(.buy(item: "decoration.lanterns", cost: 80))
        // `-routine <path>` plays a different routine instead.
        if let path = argument("-routine"), let text = try? String(contentsOfFile: path, encoding: .utf8), let r = try? RoutineSync.load(text, journal: j, today: start) { r.entries.forEach(add) }
        for c in Story.trails(j).flatMap(\.chapters) {
            guard case .amount(let a, let b, _, _) = c.goal else { continue }
            for w in 1...max(1, days / 7 + 1) where w * 7 <= days { add(.log(step: c.id, day: start + w * 7, value: (a + (b - a) * min(1, Double(w) * (w % 3 == 2 ? 0.035 : 0.045))).rounded())) }
        }
        // `-demoMissed 3` leaves the last three days, and today, undone.
        let missed = argument("-demoMissed").flatMap { Int($0) }
        for i in 0...max(0, days) {
            if let missed, i >= days - missed { continue }
            let d = start + i, e = Engine(j, today: d)
            for (k, q) in e.summary(d).quests.enumerated() {
                if i == days, let s = q.block.start, s > minute || (q.block.end ?? s) > minute { continue }
                if (i * 7 + k * 5) % 11 == 0 && q.block.role == nil { continue }
                add(.progress(day: d, quest: q.block.id, value: 1, earned: e.worth(q.block)))
            }
        }
        return Demo(date: (start + days).date(minute: minute), journal: j)
    }
}
