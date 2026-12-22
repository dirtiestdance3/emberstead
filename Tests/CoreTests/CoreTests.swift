import XCTest
@testable import EmbersteadCore

/// Plays the game without a screen.
struct Player {
    var journal = Sample.journal()
    var clock: Int64 = 1_000
    init(start: Day) { add(.began(start)) }
    mutating func add(_ k: Entry.Kind) { clock += 1; journal.add(Entry(at: clock, kind: k)) }
    mutating func set(_ day: Day, _ id: String, _ v: Double = 1) {
        let e = Engine(journal, today: day)
        guard let b = e.scheduled(day).first(where: { $0.id == id }) else { return XCTFail("\(id) is not scheduled on \(day.long)") }
        add(.progress(day: day, quest: id, value: v, earned: e.worth(b)))
    }
    mutating func finish(_ day: Day) {
        for q in Engine(journal, today: day).summary(day).quests { set(day, q.id) }
    }
    mutating func minimum(_ day: Day) {
        for role in [Role.training, .study] {
            if let q = Engine(journal, today: day).summary(day).quests.first(where: { $0.block.role == role }) { set(day, q.id, 0.5) }
        }
    }
    func state(_ day: Day) -> GameState { Engine(journal, today: day).state() }
}

final class DayTests: XCTestCase {
    func testCalendarMath() {
        XCTAssertEqual(Day(1970, 1, 1).n, 0)
        XCTAssertEqual(Day(1970, 1, 1).weekdayName, "Thursday")
        XCTAssertEqual(Day(2027, 1, 4).long, "Monday, Jan 4")
        XCTAssertEqual(Day(2027, 4, 10).weekdayName, "Saturday")
        XCTAssertEqual(Day(2028, 2, 29).short, "Feb 29")
        for n in stride(from: -40_000, to: 60_000, by: 37) {
            let c = Day(n).ymd
            XCTAssertEqual(Day(c.year, c.month, c.day).n, n)
        }
    }
    func testDayResetsAtFour() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/Chicago")!
        let late = cal.date(from: DateComponents(year: 2027, month: 1, day: 5, hour: 3, minute: 59))!
        XCTAssertEqual(Day(late, resetHour: 4, calendar: cal), Day(2027, 1, 4))
        XCTAssertEqual(Day(late.addingTimeInterval(120), resetHour: 4, calendar: cal), Day(2027, 1, 5))
    }
}

final class PlanTests: XCTestCase {
    let e = Engine(Sample.journal(), today: Sample.start)
    func titles(_ d: Day) -> [String] { e.scheduled(d).map(\.title) }

    /// Nobody's schedule ships with the app.
    func testThereIsNoBuiltInPlan() {
        let e = Engine(Journal(), today: Sample.start)
        XCTAssertTrue(e.blocks.isEmpty); XCTAssertTrue(e.trails.isEmpty); XCTAssertNil(e.routine.starts)
    }
    func testIDsAreUnique() { XCTAssertEqual(Set(Sample.blocks.map(\.id)).count, Sample.blocks.count) }
    func testEveryDayHasAReasonableBoard() {
        for i in 0..<400 { let d = Sample.start + i, q = e.summary(d).quests.count; XCTAssertTrue((3...12).contains(q), "\(d.long) \(d.year): \(q) quests") }
    }
    func testWeekIsLaidOut() {
        let m = Sample.start
        XCTAssertTrue(titles(m).contains("Gym: legs")); XCTAssertTrue(titles(m + 1).contains("Quick run: 1 mi")); XCTAssertTrue(titles(m + 3).contains("Class night")); XCTAssertTrue(titles(m + 5).contains("Long run: 2 mi"))
        XCTAssertFalse(titles(Sample.raceDay).contains("Saturday chores")); XCTAssertTrue(titles(Sample.raceDay).contains("Race day: 10K"))
        XCTAssertTrue(titles(m + 5).contains("Change the sheets")); XCTAssertFalse(titles(m + 12).contains("Change the sheets")); XCTAssertTrue(titles(m + 19).contains("Change the sheets"))
        let sundays = (0..<8).map { w in e.scheduled(m + 6 + w * 7).filter { $0.id.hasPrefix("shop.") }.map(\.id) }
        XCTAssertTrue(sundays.allSatisfy { $0.count == 1 }); XCTAssertEqual(sundays[0], sundays[4]); XCTAssertEqual(Set(sundays.prefix(4)).count, 4)
    }
}

final class EngineTests: XCTestCase {
    let m = Sample.start

    func testMinimumDayKeepsStreak() {
        var p = Player(start: m)
        for i in 0..<5 { p.minimum(m + i) }
        XCTAssertEqual(p.state(m + 4).streak, 5)
    }
    func testOnlyTrainingIsNotEnoughOnAStudyDay() {
        var p = Player(start: m); p.minimum(m); p.set(m + 1, "run.1.a")
        XCTAssertEqual(p.state(m + 1).todaySummary.status, .pending)
        XCTAssertEqual(p.state(m + 2).streak, 0)
        p.set(m + 1, "day.learn", 1.0 / 3)
        XCTAssertEqual(p.state(m + 1).streak, 2)
    }
    func testTodayNeverBreaksStreakEarly() {
        var p = Player(start: m); for i in 0..<3 { p.minimum(m + i) }
        XCTAssertEqual(p.state(m + 3).streak, 3)
        XCTAssertEqual(p.state(m + 3).wilt, 0)
    }
    func testRekindleRestoresHalf() {
        var p = Player(start: m); for i in 0..<10 { p.minimum(m + i) }
        XCTAssertEqual(p.state(m + 11).streak, 0); XCTAssertEqual(p.state(m + 11).embers, 5); XCTAssertEqual(p.state(m + 11).wilt, 1)
        for i in 11..<14 { p.minimum(m + i) }
        let g = p.state(m + 13)
        XCTAssertEqual(g.streak, 3 + 5); XCTAssertEqual(g.embers, 0); XCTAssertEqual(g.wilt, 0)
    }
    func testRestTokenBridgesAStreak() {
        var p = Player(start: m); for i in 0..<4 { p.minimum(m + i) }
        XCTAssertEqual(p.state(m + 3).restTokens, 1)
        p.add(.restToken(day: m + 4, used: true)); p.minimum(m + 5)
        let g = p.state(m + 5)
        XCTAssertEqual(g.streak, 5); XCTAssertEqual(g.restTokens, 0); XCTAssertEqual(g.status[m + 4], .rested)
    }
    func testFirstDayIsForgiven() {
        XCTAssertEqual(Player(start: m).state(m + 1).wilt, 0)
        XCTAssertEqual(Player(start: m).state(m + 3).wilt, 2)
    }
    func testUndoTakesBackXPAndMissingNeverDoes() {
        var p = Player(start: m); p.set(m, "gym.mon")
        let xp = p.state(m).xp
        XCTAssertEqual(xp, 60 + 0)
        XCTAssertGreaterThanOrEqual(p.state(m + 30).xp, xp)
        p.set(m, "gym.mon", 0)
        XCTAssertEqual(p.state(m).xp, 0)
    }
    func testPerfectWeekEarnsEveryBounty() {
        var p = Player(start: m); for i in 0..<7 { p.finish(m + i) }
        let e = Engine(p.journal, today: m + 6)
        XCTAssertTrue(e.bounties(weekOf: m).allSatisfy(\.done), "\(e.bounties(weekOf: m))")
        XCTAssertEqual(e.bounties(weekOf: m).count, 4)
        let g = e.state()
        XCTAssertEqual(g.streak, 7); XCTAssertGreaterThan(g.level.number, 5); XCTAssertEqual(g.totalMiles, 4.5, accuracy: 0.01)
    }
    func testBountiesStartEmpty() {
        XCTAssertTrue(Engine(Player(start: m).journal, today: m).bounties(weekOf: m).allSatisfy { !$0.done && $0.have == 0 })
    }
    func testRaceBossFallsOnRaceDay() {
        var p = Player(start: m)
        for i in 0...(Sample.raceDay - m) - 1 { p.finish(m + i) }
        func race(_ d: Day) -> ChapterState { Engine(p.journal, today: d).story()[0].chapters.first { $0.id == "road.race" }! }
        XCTAssertEqual(race(Sample.raceDay).status, .current)
        XCTAssertEqual(race(Sample.raceDay).bossHealth, 0.1, accuracy: 0.001)
        let before = Engine(p.journal, today: Sample.raceDay), b = before.state()
        p.set(Sample.raceDay, "race")
        let after = Engine(p.journal, today: Sample.raceDay)
        XCTAssertEqual(race(Sample.raceDay).status, .done)
        XCTAssertTrue(Coach.celebrations(before: before, b, after: after, after.state()).contains { $0.title.contains("Giant") })
    }
    func testCoinsSpendAndStayPositive() {
        var p = Player(start: m); for i in 0..<7 { p.finish(m + i) }
        let c = p.state(m + 6).coins
        p.add(.buy(item: "hat.straw", cost: 50)); p.add(.redeem(title: "Takeout", cost: 30, day: m)); p.add(.redeem(title: "Takeout", cost: 30, day: m))
        XCTAssertEqual(p.state(m + 6).coins, c - 110)
        XCTAssertTrue(p.journal.owns("hat.straw"))
        p.add(.redeem(title: "Yacht", cost: 999_999, day: m)); XCTAssertEqual(p.state(m + 6).coins, 0)
    }
    func testEditingLeavesHistoryAlone() {
        var p = Player(start: m); for i in 0..<3 { p.finish(m + i) }
        let old = p.state(m + 2), rise = Sample.blocks.first { $0.id == "day.rise" }!
        var new = rise; new.title = "Up at 0600"; new.start = 360
        for k in Plan.edit(rise, to: new, journal: p.journal, today: m + 3) { p.add(k) }
        XCTAssertEqual(p.state(m + 2).xp, old.xp); XCTAssertEqual(p.state(m + 2).streak, 3)
        let e = Engine(p.journal, today: m + 3)
        XCTAssertTrue(e.scheduled(m + 2).contains { $0.title == "Up at 0645" })
        XCTAssertEqual(e.scheduled(m + 3).filter { $0.title.hasPrefix("Up at") }.map(\.title), ["Up at 0600"])
        // Editing the edited one again the same day replaces it.
        let cur = e.scheduled(m + 3).first { $0.title == "Up at 0600" }!; var again = cur; again.title = "Up at 0545"
        for k in Plan.edit(cur, to: again, journal: p.journal, today: m + 3) { p.add(k) }
        XCTAssertEqual(Engine(p.journal, today: m + 3).scheduled(m + 3).filter { $0.title.hasPrefix("Up at") }.map(\.title), ["Up at 0545"])
        for k in Plan.remove(again, journal: p.journal, today: m + 4) { p.add(k) }
        let f = Engine(p.journal, today: m + 4)
        XCTAssertTrue(f.scheduled(m + 3).contains { $0.title == "Up at 0545" }); XCTAssertFalse(f.scheduled(m + 4).contains { $0.title.hasPrefix("Up at") })
    }
    /// Finishing about 4 of 5 quests a day should show something early and still leave
    /// something to build months later.
    func testHomesteadGrowsAllYear() {
        var j = Sample.journal(), t: Int64 = 1_000, states: [Int: GameState] = [:]
        let start = Sample.start
        j.add(Entry(at: t, kind: .began(start)))
        for i in 0...260 {
            let d = start + i, e = Engine(j, today: d)
            if [7, 30, 150, 260].contains(i) { states[i] = e.state() }
            for (k, q) in e.summary(d).quests.enumerated() where q.block.role != nil || (i * 7 + k * 5) % 5 != 0 {
                t += 1; j.add(Entry(at: t, kind: .progress(day: d, quest: q.block.id, value: 1, earned: e.worth(q.block))))
            }
        }
        let stages = { (i: Int) in Area.earning.map { states[i]!.growth($0) } }
        XCTAssertGreaterThanOrEqual(stages(7).min()!, 1)
        XCTAssertEqual(states[7]!.cabin, 1)
        XCTAssertLessThan(states[30]!.cabin, 3)
        XCTAssertLessThanOrEqual(stages(150).max()!, 4)
        XCTAssertEqual(stages(260).filter { $0 == 5 }.count, 7, "\(stages(260))")
        XCTAssertEqual(states[260]!.cabin, 3)
    }
    func testAYearIsFast() {
        var p = Player(start: m); for i in 0..<365 { p.finish(m + i) }
        let t = Date(); let g = p.state(m + 364)
        XCTAssertEqual(g.streak, 365)
        XCTAssertLessThan(Date().timeIntervalSince(t), 3)
        print("a year of play: level \(g.level.number), \(g.coins) coins, \(Date().timeIntervalSince(t)) s in debug")
    }
}

final class SyncTests: XCTestCase {
    let m = Sample.start
    func testMergeIsOrderIndependent() {
        var phone = Player(start: m); phone.set(m, "gym.mon"); phone.add(.buy(item: "hat.straw", cost: 50))
        var mac = Player(start: m + 1); mac.clock = 5_000; mac.set(m + 1, "run.1.a"); mac.add(.buy(item: "hat.straw", cost: 50))
        var a = phone.journal, b = mac.journal
        XCTAssertTrue(a.merge(mac.journal)); b.merge(phone.journal)
        XCTAssertEqual(a, b); XCTAssertEqual(a.began, m); XCTAssertFalse(a.merge(b))
        XCTAssertEqual(a.entries.values.filter { if case .buy = $0.kind { true } else { false } }.count, 1)
    }
    func testNewestCheckOffWins() {
        var phone = Player(start: m); phone.set(m, "gym.mon")
        var mac = phone; mac.clock = 9_000; mac.set(m, "gym.mon", 0)
        phone.journal.merge(mac.journal)
        XCTAssertEqual(phone.journal.progress(m, "gym.mon")?.value, 0)
    }
    func testSaveRoundTripAndUnknownEntries() throws {
        var p = Player(start: m); p.finish(m); p.add(.profile(Profile())); p.add(.block(Sample.blocks[0], deleted: false)); p.add(.chapterDate(id: "x", day: m))
        let data = try JSONEncoder().encode(p.journal)
        XCTAssertEqual(try JSONDecoder().decode(Journal.self, from: data), p.journal)
        var json = String(decoding: data, as: UTF8.self)
        json = json.replacingOccurrences(of: "\"entries\":[", with: "\"entries\":[{\"id\":\"z\",\"at\":1,\"kind\":{\"future\":{}}},")
        XCTAssertEqual(try JSONDecoder().decode(Journal.self, from: Data(json.utf8)), p.journal)
        XCTAssertEqual(try JSONDecoder().decode(Profile.self, from: Data("{}".utf8)), Profile())
    }
}

final class CoachTests: XCTestCase {
    let m = Sample.start
    func line(_ p: Player, _ d: Day, _ minute: Int) -> Coach.Line { let e = Engine(p.journal, today: d); return Coach.greeting(e, e.state(), minute: minute) }

    func testToneAdapts() {
        var p = Player(start: m); for i in 0..<5 { p.minimum(m + i) }
        XCTAssertEqual(line(p, m + 5, 600).mood, .playful)
        XCTAssertEqual(line(p, m + 6, 600).mood, .warm)
        XCTAssertEqual(line(p, m + 9, 600).mood, .warm)
        var q = Player(start: m); for i in 0..<(Sample.raceDay - m - 2) { q.minimum(m + i) }
        XCTAssertEqual(line(q, Sample.raceDay - 2, 600).mood, .firm)
        XCTAssertTrue(line(q, Sample.raceDay - 2, 600).text.contains("Race Day"))
    }
    func testRemindersAreQuietAtWorkAndAsleep() {
        let r = Reminders.plan(Engine(Player(start: m).journal, today: m), minute: 0)
        XCTAssertLessThanOrEqual(r.count, 64)
        for i in 0..<7 { XCTAssertLessThanOrEqual(r.filter { $0.day == m + i }.count, 4) }
        for x in r {
            if x.day.weekday <= 5 { XCTAssertFalse((540..<1020).contains(x.minute), "\(x)") }
            XCTAssertTrue((330...1400).contains(x.minute))
            for w in ["Class", "friend"] { XCTAssertFalse((x.title + x.body).contains(w)) }
        }
    }
    func testNudgeGoesAwayOnceMinimumIsMet() {
        var p = Player(start: m)
        XCTAssertTrue(Reminders.plan(Engine(p.journal, today: m), minute: 600).contains { $0.id == "nudge.\(m.n)" })
        p.minimum(m)
        XCTAssertFalse(Reminders.plan(Engine(p.journal, today: m), minute: 600).contains { $0.id == "nudge.\(m.n)" })
    }
    func testHealthCompletesRunsAndRespectsUndo() {
        var p = Player(start: m)
        let s: [HealthMatch.Sample] = [.run(day: m + 1, miles: 1.2), .run(day: m + 1, miles: 0.8), .strength(day: m, minutes: 62), .asleep(day: m, minute: 1328), .asleep(day: m + 1, minute: 1400)]
        XCTAssertEqual(Set(HealthMatch.completions(Engine(p.journal, today: m + 1), s).map(\.block.id)), ["run.1.a", "gym.mon", "day.bed"])
        p.set(m, "gym.mon", 0)
        XCTAssertFalse(HealthMatch.completions(Engine(p.journal, today: m + 1), s).contains { $0.block.id == "gym.mon" })
    }
}
