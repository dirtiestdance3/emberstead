import XCTest
@testable import EmbersteadCore

/// Lists, flags, undated tasks and the reminders you set yourself.
final class TaskTests: XCTestCase {
    let m = Day(2027, 1, 4)

    /// An empty board with two goals: one that counts "run", and one ticked off by hand.
    func player() -> Player {
        var p = Player(start: m)
        for b in Plan.blocks(p.journal) { p.add(.block(b, deleted: true)) }
        for t in Story.trails(p.journal) { p.add(.trail(t, deleted: true)) }
        func goal(_ id: String, _ g: Chapter.Goal) -> Trail { Trail(id: id, title: id, subtitle: "", area: .study, chapters: [Chapter(id: id + ".1", title: id, summary: "", date: m + 60, goal: g, boss: nil)], starts: m) }
        p.add(.trail(goal("goal.miles", .total(.miles, tags: ["run"], amount: 100, from: m, to: Story.far)), deleted: false))
        p.add(.trail(goal("goal.degree", .tap), deleted: false))
        return p
    }
    func task(_ id: String, _ r: Repeat, _ change: (inout Block) -> Void = { _ in }) -> Entry.Kind {
        var b = Block(id: id, title: id, area: .home, repeats: r); change(&b)
        return .block(b, deleted: false)
    }
    func board(_ p: Player, _ d: Day) -> TaskBoard { let e = Engine(p.journal, today: d); return e.board(e.story()) }

    func testListsSortThemselves() {
        var p = player()
        p.add(task("run", .weekly([1, 3])) { $0.tag = "run" })
        p.add(task("essay", .someday) { $0.goal = "goal.degree"; $0.priority = .high })
        p.add(task("notes", .someday) { $0.goal = "goal.degree" })
        p.add(task("bins", .once(m + 1)) { $0.flagged = true })
        p.add(task("lost", .someday) { $0.goal = "goal.gone" })
        let b = board(p, m)
        XCTAssertEqual(b.list(.goal("goal.miles")).map(\.id), ["run"], "a goal's own quests are on its list")
        XCTAssertEqual(b.list(.goal("goal.degree")).map(\.id), ["essay", "notes"], "the important one comes first")
        XCTAssertEqual(b.list(.other).map(\.id), ["bins", "lost"], "a list that's gone doesn't take its tasks along")
        XCTAssertEqual(b.list(.flagged).map(\.id), ["bins"]); XCTAssertEqual(b.list(.scheduled).map(\.id), ["run", "bins"]); XCTAssertEqual(b.list(.all).count, 5)
        XCTAssertEqual(b.sections(.all).map(\.title), ["Today", "Tomorrow", "No date"])
        // Done today, a repeating task moves on to its next day.
        p.set(m, "run"); XCTAssertEqual(board(p, m).list(.goal("goal.miles")).first?.day, m + 2)
    }
    func testUndatedTasksWaitAndNeverCountAgainstYou() {
        var p = player(); p.add(task("essay", .someday))
        for i in 0..<5 { XCTAssertTrue(Engine(p.journal, today: m + i).scheduled(m + i).isEmpty) }
        XCTAssertEqual(p.state(m + 5).health, 100); XCTAssertEqual(board(p, m + 200).items.map(\.id), ["essay"])
        // Finished, it belongs to the day it was done.
        p.add(task("essay", .once(m + 5))); p.set(m + 5, "essay")
        XCTAssertTrue(board(p, m + 5).items.isEmpty); XCTAssertEqual(Engine(p.journal, today: m + 5).finishedTasks().map(\.title), ["essay"])
        XCTAssertTrue(board(p, m + 6).items.isEmpty)
    }
    func testAChecklistWaitsWithItsTaskAndMovesAlong() {
        var p = player(), b = Block(id: "essay", title: "essay", area: .study, repeats: .someday, steps: ["a", "b", "c"])
        p.add(.block(b, deleted: false)); p.add(.ticks(day: b.tickDay(m), quest: "essay", steps: [0, 2]))
        XCTAssertEqual(b.tickDay(m), b.tickDay(m + 9), "without a date, tomorrow's checklist is today's")
        // Given a date, then done before it, what was ticked is still ticked.
        var dated = b; dated.repeats = .once(m + 5)
        for k in Plan.edit(b, to: dated, journal: p.journal, today: m) { p.add(k) }
        XCTAssertEqual(p.journal.ticks(m + 5, "essay"), [0, 2])
        let early = Plan.doToday(dated, journal: p.journal, today: m + 1); early.entries.forEach { p.add($0) }
        XCTAssertEqual(p.journal.ticks(m + 1, "essay"), [0, 2]); XCTAssertEqual(Engine(p.journal, today: m + 1).scheduled(m + 1).map(\.id), ["essay"])
        // Another checklist has nothing to do with the old ticks.
        b = early.block; var other = b; other.steps = ["x"]; other.repeats = .once(m + 8)
        XCTAssertEqual(Plan.edit(b, to: other, journal: p.journal, today: m + 1).count, 1)
    }
    func testATaskTakesAfterItsGoal() {
        let g = Trail(id: "goal.run", title: "Run", subtitle: "", area: .training, chapters: [], starts: m, icon: "run")
        guard case .quest(let plain)? = Quick.read("Buy blister plasters", today: m), case .quest(let gym)? = Quick.read("Call the bank", today: m) else { return XCTFail("those are tasks") }
        let bare = Block(id: "", title: "Look into it", area: .home, repeats: .someday).joining(g)
        XCTAssertEqual(bare.goal, "goal.run"); XCTAssertEqual(bare.area, .training); XCTAssertEqual(bare.face, .run)
        for b in [plain, gym] { let j = b.joining(g); XCTAssertEqual(j.goal, "goal.run"); XCTAssertEqual(j.face, b.icon == nil ? .run : b.face) }
    }
    func testMissedTasksStayInSightWithoutRewritingThePast() {
        var p = player(); p.add(task("bins", .once(m + 1)))
        let day = m + 3, late = Engine(p.journal, today: day).lateTasks()
        XCTAssertEqual(late.map(\.id), ["bins"]); XCTAssertEqual(board(p, day).sections(.all).first?.title, "Late")
        XCTAssertTrue(Engine(p.journal, today: m + 40).lateTasks().isEmpty)
        XCTAssertEqual(p.state(day).status[m + 1], .missed)
        // Moved to today, the day it was missed is still a missed day.
        var moved = p, n = late[0].block; n.repeats = .once(day)
        for k in Plan.edit(late[0].block, to: n, journal: p.journal, today: day) { moved.add(k) }
        XCTAssertTrue(Engine(moved.journal, today: day).lateTasks().isEmpty); XCTAssertEqual(Engine(moved.journal, today: day).scheduled(day).map(\.title), ["bins"])
        XCTAssertEqual(moved.state(day).status[m + 1], .missed)
        for k in Plan.remove(late[0].block, journal: p.journal, today: day) { p.add(k) }
        XCTAssertTrue(board(p, day).items.isEmpty); XCTAssertEqual(p.state(day).status[m + 1], .missed)
    }
    func testRemindersYouSet() {
        var p = player(), off = Profile(); off.reminders = false; p.add(.profile(off))
        p.add(task("call", .once(m)) { $0.start = 600; $0.alert = 15 })
        p.add(task("exam", .once(m + 1)) { $0.start = 480; $0.alert = 1440 })
        p.add(task("rent", .once(m + 90)) { $0.alert = 0 })
        p.add(task("someday", .someday) { $0.alert = 0 })
        let r = Reminders.yours(Engine(p.journal, today: m), minute: 0)
        XCTAssertEqual(r.map(\.title), ["exam", "call", "rent"], "these come even with the coach's reminders off")
        XCTAssertEqual(r.map(\.day), [m, m, m + 90]); XCTAssertEqual(r.map(\.minute), [480, 585, 540])
        XCTAssertEqual(r[0].body, "0800, Tuesday, Jan 5"); XCTAssertEqual(r[1].body, "At 1000")
        XCTAssertFalse(Reminders.yours(Engine(p.journal, today: m), minute: 590).contains { $0.title == "call" }, "its moment has passed")
        p.set(m, "call"); XCTAssertFalse(Reminders.yours(Engine(p.journal, today: m), minute: 0).contains { $0.title == "call" })
        XCTAssertEqual([0, 30, 60, 120, 1440, 2880, 10080].map { Alert.words($0, timed: true) }, ["At the time", "30 minutes before", "1 hour before", "2 hours before", "The day before", "2 days before", "A week before"])
    }
    func testPlaces() {
        var p = player(); let store = Place(name: "Store", latitude: 51.123456789, longitude: 0, leaving: true)
        XCTAssertEqual(store.latitude, 51.12346); XCTAssertEqual(store.words, "Leaving Store")
        p.add(task("milk", .someday) { $0.place = store }); p.add(task("drill", .once(m + 9)) { $0.place = store }); p.add(task("lift", .weekly([2])) { $0.place = store })
        func ids(_ d: Day) -> Set<String> { Set(Reminders.places(Engine(p.journal, today: d)).map(\.title)) }
        XCTAssertEqual(ids(m), ["milk", "drill"]); XCTAssertEqual(ids(m + 1), ["milk", "drill", "lift"])
    }
    func testEverythingSurvivesTheRoutineFileAndOldSaves() throws {
        var d = Device(began: m), f: String?
        var b = Block(id: "my.1", title: "Essay", area: .study, repeats: .someday)
        b.flagged = true; b.priority = .high; b.goal = "goal.degree"; b.link = "example.com"; b.place = Place(name: "Library", latitude: 51.2, longitude: 0.1)
        var c = Block(id: "my.2", title: "Exam", start: 600, end: 660, area: .study, repeats: .once(m + 20)); c.alert = 1440
        d.add([.block(b, deleted: false), .block(c, deleted: false)]); d.check(&f, m)
        for t in ["\"someday\": true", "\"flag\": true", "\"priority\": \"high\"", "\"remind\": 1440", "\"when\": \"arriving\""] { XCTAssertTrue(f!.contains(t), t) }
        XCTAssertEqual(try Routine(standard: Routine.read(f!, today: m), today: m), Routine(d.journal, today: m))
        // An edit to something else in the file leaves all of it alone.
        f = f!.replacingFirst("\"title\": \"Exam\"", with: "\"title\": \"Final exam\""); d.check(&f, m); XCTAssertTrue(d.problems.isEmpty, "\(d.problems)")
        XCTAssertEqual(d.item("my.1", m), b); XCTAssertEqual(d.item("my.2", m)?.title, "Final exam"); XCTAssertEqual(d.item("my.2", m)?.alert, 1440)
        XCTAssertEqual(b.url?.absoluteString, "https://example.com"); b.link = "file:///etc/hosts"; XCTAssertNil(b.url)
        // A quest saved before any of this has none of these fields, and still opens.
        let old = try JSONEncoder().encode(Block(id: "a", title: "A", area: .home, repeats: .weekly([1])))
        for k in ["flagged", "priority", "goal", "alert", "place", "link"] { XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("\"\(k)\""), k) }
        XCTAssertEqual(try JSONDecoder().decode(Block.self, from: old).title, "A")
    }
    func testMistakesInTheFileAreExplained() {
        func problem(_ more: String) -> String {
            do { _ = try Routine.read("{ \"items\": [ { \"title\": \"T\", \"area\": \"play\", \(more) } ] }", today: m); return "" }
            catch { return (error as! Routine.Problems).list.map(\.message).joined(separator: " ") }
        }
        XCTAssertEqual(problem("\"someday\": true, \"flag\": true, \"priority\": \"Low\", \"remind\": 30"), "")
        XCTAssertTrue(problem("\"someday\": false").contains("can only be true")); XCTAssertTrue(problem("\"someday\": true, \"date\": \"2027-02-01\"").contains("only one of"))
        XCTAssertTrue(problem("\"someday\": true, \"priority\": \"urgent\"").contains("isn't a priority")); XCTAssertTrue(problem("\"someday\": true, \"remind\": 99999").contains("between"))
        XCTAssertTrue(problem("\"someday\": true, \"place\": { \"name\": \"Store\" }").contains("latitude"))
    }
}
