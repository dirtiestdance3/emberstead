import XCTest
@testable import EmbersteadCore

/// Goals from a one-evening errand to a degree, loaded from the example file.
final class GoalTests: XCTestCase {
    let m = Day(2027, 1, 4)

    static let example = try! String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Docs/Example Goals.json"), encoding: .utf8)
    func player(_ text: String = GoalTests.example) -> Device {
        var d = Device(began: m); d.add(try! RoutineSync.load(text, journal: d.journal, today: m).entries); return d
    }
    func story(_ d: Device, _ day: Day) -> [String: GoalState] { Dictionary(uniqueKeysWithValues: Engine(d.journal, today: day).story().map { ($0.id, $0) }) }
    func finish(_ d: inout Device, _ day: Day, _ ids: String...) {
        let e = Engine(d.journal, today: day)
        for q in e.summary(day).quests where ids.contains(q.block.root) { d.add([.progress(day: day, quest: q.id, value: 1, earned: e.worth(q.block))]) }
    }

    func testHorizons() {
        let s = story(player(), m)
        XCTAssertEqual(s["apply"]!.horizon, .soon); XCTAssertEqual(s["journal30"]!.horizon, .soon); XCTAssertEqual(s["save"]!.horizon, .season); XCTAssertEqual(s["miles"]!.horizon, .long)
        XCTAssertEqual(s["degree"]!.horizon, .long); XCTAssertEqual(s["books"]!.horizon, .open); XCTAssertEqual(s["degree"]!.end, Day(2029, 5, 15))
        XCTAssertEqual(s.count, 9)
    }
    func testNumbersGoUpAndDown() {
        var d = player()
        d.add([.log(step: "save.all", day: m + 10, value: 450), .log(step: "weight.all", day: m + 10, value: 192.5)])
        var s = story(d, m + 10)
        XCTAssertEqual(s["save"]!.chapters[0].detail, "$450 of $2,000"); XCTAssertEqual(s["save"]!.progress, 0.225, accuracy: 0.001); XCTAssertEqual(s["save"]!.chapters[0].bossHealth, 1 - 0.9 * 0.225, accuracy: 0.001)
        XCTAssertEqual(s["weight"]!.chapters[0].detail, "192.5 lb, aiming for 185 lb"); XCTAssertEqual(s["weight"]!.progress, 0.5, accuracy: 0.001); XCTAssertEqual(s["weight"]!.chapters[0].pace, .ahead)
        d.add([.log(step: "books.12", day: m + 10, value: 2)]); XCTAssertEqual(story(d, m + 10)["books"]!.chapters[0].detail, "2 of 12 books")
        let before = Engine(d.journal, today: m + 60), b = before.state()
        d.add([.log(step: "save.all", day: m + 60, value: 2000), .log(step: "weight.all", day: m + 60, value: 184)])
        let after = Engine(d.journal, today: m + 60), a = after.state()
        XCTAssertTrue(Coach.celebrations(before: before, b, after: after, a).contains { $0.title == "The Rainy Day falls!" })
        // Reaching it counts, even if the number moves back later.
        d.add([.log(step: "save.all", day: m + 70, value: 1500), .log(step: "weight.all", day: m + 70, value: 188)]); s = story(d, m + 70)
        XCTAssertEqual(s["save"]!.horizon, .finished); XCTAssertEqual(s["weight"]!.horizon, .finished)
        XCTAssertGreaterThanOrEqual(Engine(d.journal, today: m + 70).state().xp, a.xp)
    }
    func testStreakGoal() {
        var d = player()
        for i in 0..<9 { finish(&d, m + i, "journal") }
        XCTAssertEqual(story(d, m + 9)["journal30"]!.chapters[0].detail, "9 of 30 days in a row", "today isn't over yet")
        d.add([.restToken(day: m + 9, used: true)]); for i in 10..<13 { finish(&d, m + i, "journal") }
        XCTAssertEqual(story(d, m + 13)["journal30"]!.chapters[0].have, 12, "a rest day doesn't break it")
        XCTAssertEqual(story(d, m + 14)["journal30"]!.chapters[0].have, 0); XCTAssertEqual(story(d, m + 14)["journal30"]!.chapters[0].pace, .behind)
        for i in 14..<44 { finish(&d, m + i, "journal") }
        XCTAssertTrue(story(d, m + 60)["journal30"]!.chapters[0].finished)
    }
    func testStreakSkipsDaysItIsNotScheduled() {
        var d = player("""
        { "items": [ { "id": "s", "title": "Scales", "area": "play", "days": "weekdays", "tag": "scales" } ],
          "goals": [ { "id": "g", "title": "Piano", "area": "play", "steps": [ { "id": "g.1", "title": "Ten in a row", "finish": { "tags": ["scales"], "daysInARow": 10 } } ] } ] }
        """)
        for i in [0, 1, 2, 3, 4, 7, 8, 9, 10, 11] { finish(&d, m + i, "s") }
        XCTAssertTrue(story(d, m + 11)["g"]!.chapters[0].finished)
    }
    func testGoodWeeksAndTotals() {
        var d = player()
        for w in 0..<3 { for i in w == 1 ? [0, 2] : [0, 2, 4] { finish(&d, m + w * 7 + i, "gym") }; finish(&d, m + w * 7 + 1, "run", "spanish"); finish(&d, m + w * 7 + 5, "run") }
        let s = story(d, m + 20)
        XCTAssertEqual(s["gym8"]!.chapters[0].detail, "2 of 8 good weeks"); XCTAssertEqual(s["gym8"]!.chapters[0].note, "3 of 3 this week")
        XCTAssertEqual(s["miles"]!.chapters[0].detail, "18 of 500 miles"); XCTAssertEqual(s["miles"]!.chapters[0].advice, "About 9.9 miles a week gets you there")
        XCTAssertEqual(s["spanish"]!.chapters[1].detail, "1.5 of 50 hours"); XCTAssertEqual(s["spanish"]!.chapters[0].pace, .behind)
        let e = Engine(d.journal, today: m + 20)
        XCTAssertEqual(e.week(of: m, for: s["miles"]!).planned, 2); XCTAssertEqual(e.week(of: m, for: s["miles"]!).done, 2); XCTAssertEqual(e.week(of: m, for: s["gym8"]!).planned, 3)
    }
    func testTodayShowsWhatMatters() {
        var d = player(); let due = Day(2027, 1, 15)
        XCTAssertEqual(Engine(d.journal, today: due).state().due(on: due).map(\.step.id), ["apply.send"])
        XCTAssertEqual(Engine(d.journal, today: due + 2).state().due(on: due + 2).map(\.step.id), ["apply.send"], "late things stay in sight")
        XCTAssertEqual(Engine(d.journal, today: due + 2).state().goalsInPlay(3).first?.id, "apply")
        XCTAssertEqual(Engine(d.journal, today: due + 2).story().first { $0.id == "apply" }!.current!.when(due + 2), "2 days late")
        let was = Engine(d.journal, today: due + 2)
        d.add([.chapter(id: "apply.send", done: true, day: due + 2)])
        let now = Engine(d.journal, today: due + 2)
        XCTAssertTrue(Coach.celebrations(before: was, was.state(), after: now, now.state()).contains { $0.title == "Goal reached!" })
        XCTAssertTrue(Engine(d.journal, today: due + 3).state().due(on: due + 3).isEmpty); XCTAssertFalse(Engine(d.journal, today: due + 3).state().goalsInPlay().contains { $0.id == "apply" })
        let e = Engine(d.journal, today: m), run = e.blocks.first { $0.root == "run" }!, dinner = e.blocks.first { $0.root == "dinner" }!
        XCTAssertEqual(e.goals(for: run, on: m + 1, in: e.story()).map(\.id), ["miles"]); XCTAssertTrue(e.goals(for: dinner, on: m, in: e.story()).isEmpty)
        let r = Reminders.plan(Engine(d.journal, today: m), minute: 0)
        XCTAssertFalse(r.contains { ($0.title + $0.body).contains("application") })
    }
    /// Missing one week's long run doesn't leave the whole trail stuck behind it.
    func testMissedStepsPassBy() {
        var p = Player(start: Sample.start); let m = Sample.start
        for i in 0..<21 { for q in Engine(p.journal, today: m + i).summary(m + i).quests where !(i == 12 && q.block.tag == "longrun") { p.set(m + i, q.id) } }
        let g = Engine(p.journal, today: m + 21).story()[0]
        XCTAssertEqual(g.chapters.prefix(4).map(\.status), [.done, .passed, .done, .current]); XCTAssertEqual(g.chapters[1].when(m + 21), "missed"); XCTAssertFalse(g.chapters[1].overdue); XCTAssertEqual(g.doneCount, 2)
        let xp = p.state(m + 21).xp; p.add(.chapter(id: "road.2", done: true, day: m + 21))
        XCTAssertEqual(p.state(m + 21).xp, xp + 150); XCTAssertEqual(Engine(p.journal, today: m + 21).story()[0].chapters[1].status, .done)
    }
    func testGoalFileRoundTripAndLogging() throws {
        var d = player(), f: String?; d.check(&f, m)
        XCTAssertEqual(try Routine(standard: Routine.read(f!, today: m), today: m), Routine(d.journal, today: m))
        f = f!.replacingFirst("\"target\": 2000, \"unit\": \"$\", \"now\": 0", with: "\"target\": 2500, \"unit\": \"$\", \"now\": 300")
        d.check(&f, m + 3); XCTAssertEqual(story(d, m + 3)["save"]!.chapters[0].detail, "$300 of $2,500")
        d.add([.log(step: "weight.all", day: m + 4, value: 197)]); d.check(&f, m + 4)
        XCTAssertTrue(f!.contains("\"now\": 197")); XCTAssertTrue(f!.contains("\"now\": 300"))
    }
    func testGoalMistakes() {
        func problem(_ step: String) -> String {
            do { _ = try Routine.read("{ \"goals\": [ { \"title\": \"G\", \"area\": \"play\", \"steps\": [ { \"title\": \"S\", \(step) } ] } ] }", today: m); return "" }
            catch { return (error as! Routine.Problems).list.map(\.message).joined(separator: " ") }
        }
        XCTAssertTrue(problem("\"finish\": { \"tags\": [\"a\"], \"times\": 3, \"miles\": 4 }").contains("only one of"))
        XCTAssertTrue(problem("\"finish\": { \"tags\": [\"a\"], \"timesPerWeek\": 3 }").contains("also needs \"weeks\""))
        XCTAssertTrue(problem("\"finish\": { \"daysInARow\": 3 }").contains("needs \"tags\""))
        XCTAssertTrue(problem("\"amount\": { \"start\": 5 }").contains("needs a \"target\""))
        XCTAssertTrue(problem("\"amount\": { \"start\": 5, \"target\": 5 }").contains("same as"))
        XCTAssertTrue(problem("\"amount\": { \"target\": 5 }, \"done\": true").contains("take out"))
        XCTAssertEqual(problem("\"amount\": { \"target\": 5 }"), "")
    }
    func testWords() {
        XCTAssertEqual(quantity(1234567.5, "$"), "$1,234,567.5"); XCTAssertEqual(quantity(40, "%"), "40%"); XCTAssertEqual(quantity(-20, "$"), "-$20"); XCTAssertEqual(quantity(3, "books"), "3 books"); XCTAssertEqual(plain(0.96), "1"); XCTAssertEqual(plain(1000), "1,000")
        XCTAssertEqual([-3, -1, 0, 1, 9, 21, 90, 800].map(away), ["3 days late", "1 day late", "due today", "due tomorrow", "in 9 days", "in 3 weeks", "in 3 months", "in 2 years"])
    }
    func testStartingPlanGoalsStillWork() {
        let e = Engine(Player(start: Sample.start).journal, today: Sample.start), s = e.story()
        XCTAssertEqual(s.map(\.horizon), [.season, .long, .open]); XCTAssertEqual(s[0].start, Sample.start); XCTAssertEqual(s[0].end, Sample.rideDay)
        XCTAssertEqual(s[0].chapters[0].detail, "")
        var p = Player(start: Sample.start); for i in 0..<20 { p.finish(Sample.start + i) }
        let net = Engine(p.journal, today: Sample.start + 20).story()[1].chapters[0]
        XCTAssertTrue(net.overdue); XCTAssertNotEqual(net.pace, .behind, "the hours are in; only the exam is late")
        XCTAssertTrue(e.goals(for: Sample.blocks.first { $0.id == "day.learn" }!, on: Sample.start, in: s).contains { $0.id == "tower" })
    }
}
