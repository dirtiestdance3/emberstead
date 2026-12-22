import XCTest
@testable import EmbersteadCore

/// A device with the app, sharing a pretend iCloud folder with others.
struct Device {
    var journal = Sample.journal(), sync = RoutineSync(), clock: Int64
    var asked: Routine.Summary?, problems: [Routine.Problem] = [], backups: [String] = []
    init(clock: Int64 = 1_000, from other: Journal? = nil, began: Day) {
        self.clock = clock
        if let other { journal = other } else { add([.began(began)]) }
    }
    mutating func add(_ kinds: [Entry.Kind]) { for k in kinds { clock += 1; journal.add(Entry(at: clock, kind: k)) } }
    /// What the app does every time it checks the folder.
    mutating func check(_ file: inout String?, _ today: Day, now: Int64 = 0, approved: Bool = false) {
        asked = nil; problems = []
        for _ in 0..<3 {
            switch sync.step(file, journal: journal, today: today, now: now, approved: approved) {
            case .nothing: return
            case .write(let t): file = t; return
            case .apply(let k, _, let b): add(k); backups.append(b)
            case .ask(let s, _): asked = s; return
            case .problems(let p): problems = p; return
            }
        }
        XCTFail("the file and the app never settle")
    }
    func item(_ id: String, _ today: Day) -> Block? { Routine(journal, today: today).items.first { $0.id == id } }
    func titles(_ d: Day, today: Day) -> [String] { Engine(journal, today: today).scheduled(d).map(\.title) }
}

final class RoutineTests: XCTestCase {
    let m = Sample.start

    func edit(_ f: inout String?, _ a: String, _ b: String, line: UInt = #line) {
        XCTAssertTrue(f!.contains(a), "\(a) is not in the file", line: line); f = f!.replacingFirst(a, with: b)
    }

    func testFileRoundTripsOnAnyDay() throws {
        var p = Player(start: Day(2026, 12, 22))
        for d in [Day(2026, 12, 22), m, m + 40, Sample.raceDay, Day(2027, 6, 1), Day(2028, 3, 3)] {
            let r = Routine(p.journal, today: d)
            let back = try Routine(standard: Routine.read(r.file, today: d), today: d)
            XCTAssertEqual(back, r, d.long)
            XCTAssertTrue(Routine.changes(to: back, journal: p.journal, today: d).entries.isEmpty)
            XCTAssertTrue(Routine.stamp(in: r.file)!.untouched)
            XCTAssertEqual(try JSONSerialization.jsonObject(with: Data(r.file.utf8)) is [String: Any], true)
            p.add(.chapter(id: "code.first", done: d.n % 2 == 0, day: d))
        }
    }
    func testFirstCheckWritesTheFileAndThenSettles() {
        var a = Device(began: m), f: String?
        a.check(&f, m); XCTAssertTrue(f!.contains("\"Up at 0645\""))
        let first = f; a.check(&f, m); XCTAssertEqual(f, first); XCTAssertTrue(a.backups.isEmpty)
    }

    // MARK: File to app

    func testEditingTheFileChangesTheApp() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        edit(&f, "\"title\": \"Up at 0645\"", "\"title\": \"Up at 0600\"")
        edit(&f, "\"time\": \"06:45\"", "\"time\": \"6:00 am\"")
        edit(&f, "\"ends\": \"06:50\"", "\"ends\": \"0605\"")
        a.check(&f, m + 2)
        let b = a.item("day.rise", m + 2)!
        XCTAssertEqual(b.title, "Up at 0600"); XCTAssertEqual(b.start, 360); XCTAssertEqual(b.end, 365)
        XCTAssertTrue(a.titles(m + 1, today: m + 2).contains("Up at 0645"), "the past changed")
        XCTAssertTrue(a.titles(m + 2, today: m + 2).contains("Up at 0600")); XCTAssertFalse(a.titles(m + 2, today: m + 2).contains("Up at 0645"))
        XCTAssertTrue(f!.contains("\"time\": \"06:00\""), "tidied up"); XCTAssertTrue(Routine.stamp(in: f!)!.untouched)
        XCTAssertEqual(a.backups.count, 1); XCTAssertTrue(a.backups[0].contains("Up at 0645"))
    }
    func testAddingAndDeletingInTheFile() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        edit(&f, "\"items\": [", "\"items\": [\n { \"title\": \"Stretch\", \"area\": \"training\", \"days\": [\"Monday\", \"fri\"], \"time\": \"9pm\", },  // new")
        let start = f!.range(of: "    {\n      \"id\": \"day.call\"")!, end = f!.range(of: "    },\n", range: start.upperBound..<f!.endIndex)!
        f!.removeSubrange(start.lowerBound..<end.upperBound)
        a.check(&f, m + 1)
        let s = a.item("stretch", m + 1)!
        XCTAssertEqual(s.repeats, .weekly([1, 5])); XCTAssertEqual(s.start, 1260); XCTAssertEqual(s.from, m + 1)
        XCTAssertNil(a.item("day.call", m + 1)); XCTAssertTrue(a.titles(m, today: m + 1).contains("Call a friend"))
        XCTAssertFalse(a.titles(m + 1, today: m + 1).contains("Call a friend"))
        XCTAssertEqual(Routine(a.journal, today: m + 1).items.first?.id, "stretch", "keeps its place in the file")
    }
    func testAlmostEveryKindOfRepeat() throws {
        let text = """
        { "items": [
          { "title": "A", "area": "chores", "days": "every day" }, { "title": "B", "area": "chores", "days": "weekends" },
          { "title": "C", "area": "chores", "date": "2027-02-03" }, { "title": "D", "area": "chores", "everyDays": 3, "startingOn": "2027-01-05" },
          { "title": "E", "area": "chores", "everyDays": 14, "startingOn": "2027-01-06" }, { "title": "F", "area": "chores", "monthlyOn": 31 },
          { "title": "G", "area": "chores", "firstOfMonth": "tue" }, { "title": "Shift", "area": "work", "quest": false, "days": "weekdays", "time": "23:30", "ends": "07:30" },
          { "title": "Sleep", "area": "rest", "days": "every day", "time": "00:30", "health": { "bedtime": "00:45" }, "tag": "bed" }
        ] }
        """
        let r = try Routine(standard: Routine.read(text, today: m), today: m)
        func on(_ t: String, _ d: Day) -> Bool { r.items.first { $0.title == t }!.occurs(on: d) }
        XCTAssertTrue(on("A", m + 3)); XCTAssertTrue(on("B", m + 5)); XCTAssertFalse(on("B", m)); XCTAssertTrue(on("C", Day(2027, 2, 3)))
        XCTAssertTrue(on("D", Day(2027, 1, 8))); XCTAssertFalse(on("D", Day(2027, 1, 9))); XCTAssertTrue(on("E", Day(2027, 1, 20))); XCTAssertFalse(on("E", Day(2027, 1, 13)))
        XCTAssertTrue(on("F", Day(2027, 2, 28))); XCTAssertFalse(on("F", Day(2027, 3, 30))); XCTAssertTrue(on("G", Day(2027, 1, 5))); XCTAssertFalse(on("G", Day(2027, 1, 12)))
        let shift = r.items[7]; XCTAssertEqual(shift.start, 1410); XCTAssertEqual(shift.end, 1890); XCTAssertEqual(shift.timeText, "2330–0730")
        XCTAssertEqual(r.items[8].start, 1470); XCTAssertEqual(r.items[8].health, .bedtime(by: 1485))
    }

    // MARK: App to file

    func testEditingTheAppChangesTheFile() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        let e = Engine(a.journal, today: m + 1)
        var b = e.blocks.first { $0.id == "class" }!; b.title = "Library night"; b.start = 1110
        a.add(Plan.edit(e.blocks.first { $0.id == "class" }!, to: b, journal: a.journal, today: m + 1))
        a.add(Plan.remove(e.blocks.first { $0.id == "day.call" }!, journal: a.journal, today: m + 1))
        a.add([Plan.add(Block(id: "my.1", title: "Guitar", area: .play, repeats: .weekly([7])), journal: a.journal, today: m + 1)])
        a.check(&f, m + 1)
        for t in ["Library night", "18:30", "Guitar"] { XCTAssertTrue(f!.contains(t), t) }
        XCTAssertFalse(f!.contains("Call a friend")); XCTAssertFalse(f!.contains("@")); XCTAssertFalse(f!.contains("\"title\": \"Class night\""))
    }
    func testBothSidesCanEditAtOnce() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        // In the file: a new title, and a quest removed. In the app: a new time for the same quest, and another one added.
        edit(&f, "\"title\": \"Dinner and dishes\"", "\"title\": \"Dinner, then dishes\"")
        let e = Engine(a.journal, today: m + 1), dinner = e.blocks.first { $0.id == "day.dinner" }!
        var b = dinner; b.start = 1080; b.end = 1120
        a.add(Plan.edit(dinner, to: b, journal: a.journal, today: m + 1))
        a.add([Plan.add(Block(id: "my.1", title: "Guitar", area: .play, repeats: .weekly([7])), journal: a.journal, today: m + 1)])
        a.check(&f, m + 1)
        let d = a.item("day.dinner", m + 1)!
        XCTAssertEqual(d.title, "Dinner, then dishes"); XCTAssertEqual(d.start, 1080); XCTAssertNotNil(a.item("my.1", m + 1))
        XCTAssertTrue(f!.contains("Guitar") && f!.contains("18:00") && f!.contains("Dinner, then dishes"))
    }

    // MARK: Progress is safe

    func testTodaysCheckOffSurvivesEditsAndRemoval() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        for i in 0...2 { for q in Engine(a.journal, today: m + i).summary(m + i).quests { a.add([.progress(day: m + i, quest: q.id, value: 1, earned: Engine(a.journal, today: m + i).worth(q.block))]) } }
        let was = Engine(a.journal, today: m + 2).state()
        edit(&f, "\"title\": \"Gym: arms and chest\"", "\"title\": \"Push day\"")
        let start = f!.range(of: "    {\n      \"id\": \"day.learn\"")!, end = f!.range(of: "    },\n", range: start.upperBound..<f!.endIndex)!
        f!.removeSubrange(start.lowerBound..<end.upperBound)
        a.check(&f, m + 2)
        let now = Engine(a.journal, today: m + 2).state()
        XCTAssertEqual(now.xp, was.xp); XCTAssertEqual(now.coins, was.coins); XCTAssertEqual(now.streak, was.streak); XCTAssertTrue(now.todaySummary.allDone)
        XCTAssertTrue(now.todaySummary.quests.contains { $0.block.title == "Push day" && $0.done })
        XCTAssertFalse(a.titles(m + 3, today: m + 2).contains("Learn something new"))
    }
    func testMovingAQuestDoneTodayToAnotherDay() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        let q = Engine(a.journal, today: m).blocks.first { $0.id == "gym.mon" }!
        a.add([.progress(day: m, quest: q.id, value: 1, earned: Engine(a.journal, today: m).worth(q))])
        let xp = Engine(a.journal, today: m).state().xp
        let at = f!.range(of: "\"id\": \"gym.mon\"")!.lowerBound, d = f!.range(of: "\"days\": [\"mon\"]", range: at..<f!.endIndex)!
        f!.replaceSubrange(d, with: "\"days\": [\"tue\"]")
        a.check(&f, m); a.check(&f, m)
        XCTAssertEqual(Engine(a.journal, today: m).state().xp, xp)
        XCTAssertTrue(a.titles(m, today: m).contains("Gym: legs")); XCTAssertTrue(a.titles(m + 1, today: m).contains("Gym: legs")); XCTAssertFalse(a.titles(m + 7, today: m).contains("Gym: legs"))
        XCTAssertEqual(Routine(a.journal, today: m).items.filter { $0.id == "gym.mon" }.count, 1)
    }
    func testFinishedGoalsKeepTheirXPWhenRemoved() {
        var a = Device(began: m), f: String?
        a.add([.chapter(id: "code.first", done: true, day: m)]); a.check(&f, m)
        let was = Engine(a.journal, today: m).state()
        XCTAssertTrue(f!.contains("\"done\": true"))
        let text = "{ \"goals\": [] }"
        a.add(try! RoutineSync.load(text, journal: a.journal, today: m).entries)
        XCTAssertTrue(Engine(a.journal, today: m).trails.isEmpty); XCTAssertEqual(Engine(a.journal, today: m).state().xp, was.xp); XCTAssertEqual(Engine(a.journal, today: m).state().coins, was.coins)
        XCTAssertNotNil(a.item("class", m), "sections left out of the file stay")
    }

    // MARK: Any routine

    static let nurse = """
    {
      "format": "emberstead-routine", "version": 1, "name": "Night nurse", "starts": null,
      "settings": { "bonusAreas": ["rest"], "dayStartsAt": "09:00", "reminders": true },
      "items": [
        { "title": "Sleep", "area": "rest", "days": "every day", "time": "09:30", "ends": "16:30", "tag": "bed" },
        { "title": "Night shift", "area": "work", "quest": false, "days": ["thu", "fri", "sat"], "time": "19:00", "ends": "07:30" },
        { "title": "Swim", "area": "training", "days": ["mon", "wed"], "time": "17:00", "ends": "18:00", "effort": "hard", "keepsStreak": true, "tag": "swim" },
        { "title": "Call Mom", "area": "people", "monthlyOn": 1 }
      ],
      "goals": [ { "title": "The Channel", "area": "training", "steps": [
        { "title": "Ten swims", "summary": "Get in the water.", "finish": { "tags": ["swim"], "times": 10 } },
        { "title": "Open water", "date": "2027-08-01", "boss": { "name": "The Kraken", "tags": ["swim"], "times": 40, "unit": "swims" } } ] } ],
      "rewards": [ { "title": "Massage", "size": "medium" } ]
    }
    """
    func testLoadingACompletelyDifferentRoutine() throws {
        var a = Device(began: m), f: String?; a.check(&f, m)
        for i in 0..<5 { for q in Engine(a.journal, today: m + i).summary(m + i).quests { a.add([.progress(day: m + i, quest: q.id, value: 1, earned: Engine(a.journal, today: m + i).worth(q.block))]) } }
        let was = Engine(a.journal, today: m + 5).state(), old = f, friday = a.titles(m + 4, today: m + 5)
        f = RoutineTests.nurse
        a.check(&f, m + 5); XCTAssertNotNil(a.asked, "asks before replacing everything"); XCTAssertEqual(f, RoutineTests.nurse, "leaves the file alone meanwhile")
        a.check(&f, m + 5, approved: true)
        let r = Routine(a.journal, today: m + 5), e = Engine(a.journal, today: m + 5)
        XCTAssertEqual(r.name, "Night nurse"); XCTAssertEqual(r.items.map(\.title), ["Sleep", "Night shift", "Swim", "Call Mom"]); XCTAssertEqual(r.goals.map(\.title), ["The Channel"])
        XCTAssertEqual(r.resetHour, 9); XCTAssertEqual(r.rewards.map(\.title), ["Massage"]); XCTAssertNil(r.starts)
        XCTAssertEqual(e.scheduled(m + 7).map(\.title), ["Sleep", "Swim"]); XCTAssertEqual(e.scheduled(m + 4).map(\.title), friday)
        XCTAssertGreaterThanOrEqual(e.state().xp, was.xp); XCTAssertEqual(e.state().bestStreak, was.bestStreak); XCTAssertEqual(e.story().count, 1)
        for x in Reminders.plan(e, minute: 0) where [4, 5, 6].contains(x.day.weekday) { XCTAssertFalse((1140..<1890).contains(x.minute), "\(x)") }
        // Copying the backup back restores the old one.
        XCTAssertNotEqual(f, old); f = a.backups.last; a.check(&f, m + 5, approved: true)
        XCTAssertEqual(Set(Routine(a.journal, today: m + 5).items.map(\.title)), Set(try Routine(standard: Routine.read(old!, today: m + 5), today: m + 5).items.filter { $0.isLive(m + 5) }.map(\.title)))
        XCTAssertGreaterThanOrEqual(Engine(a.journal, today: m + 5).state().xp, was.xp)
    }
    func testAFinishedBountyStaysFinished() {
        var a = Device(began: m), f: String?; a.check(&f, m)
        for i in 0..<6 { for q in Engine(a.journal, today: m + i).summary(m + i).quests { a.add([.progress(day: m + i, quest: q.id, value: 1, earned: Engine(a.journal, today: m + i).worth(q.block))]) } }
        XCTAssertTrue(Engine(a.journal, today: m + 5).bounties(weekOf: m).allSatisfy(\.done))
        let was = Engine(a.journal, today: m + 5).state()
        for i in 0..<30 { edit(&f, "\"items\": [", "\"items\": [ { \"title\": \"Chore \(i)\", \"area\": \"chores\", \"days\": \"weekends\" },") }
        a.check(&f, m + 5)
        XCTAssertFalse(Engine(a.journal, today: m + 5).bounties(weekOf: m).allSatisfy(\.done))
        XCTAssertEqual(Engine(a.journal, today: m + 5).state().xp, was.xp)
    }

    // MARK: Mistakes

    func testMistakesAreExplainedAndChangeNothing() {
        let cases: [(String, String, String)] = [
            ("\"title\": \"Up at 0645\",", "\"titel\": \"Up at 0645\",", "Did you mean \"title\"?"),
            ("\"time\": \"06:45\"", "\"time\": \"25:30\"", "isn't a time"),
            ("\"area\": \"rest\"", "\"area\": \"sleeping\"", "isn't an area"),
            ("\"days\": \"weekdays\"", "\"days\": [\"mon\", \"funday\"]", "isn't a day"),
            ("\"date\": \"2027-01-05\"", "\"date\": \"2027-02-30\"", "isn't a date"),
            ("\"effort\": \"easy\"", "\"effort\": \"breezy\"", "isn't an effort"),
            ("\"id\": \"day.rise\"", "\"id\": \"day.bed\"", "used twice"),
            ("\"title\": \"Up at 0645\",", "\"title\": \"Up at 0645\"", "comma is missing"),
            ("\"title\": \"Up at 0645\"", "\"title\": \"Up at 0645", "closing quote"),
            ("\"days\": \"weekdays\",", "\"days\": \"weekdays\", \"date\": \"2027-01-05\",", "only one of"),
            ("\"steps\": [", "\"steps\": ", "Expected a :"),
        ]
        for (x, y, want) in cases {
            var a = Device(began: m), f: String?; a.check(&f, m); let j = a.journal
            edit(&f, x, y); let line = f![..<f!.range(of: y)!.lowerBound].filter { $0 == "\n" }.count + 1, broken = f
            a.check(&f, m)
            XCTAssertFalse(a.problems.isEmpty, y); XCTAssertTrue(a.problems.contains { $0.message.contains(want) }, "\(a.problems)"); XCTAssertEqual(a.journal, j); XCTAssertEqual(f, broken, "a broken file is never overwritten")
            if !want.isEmpty { XCTAssertTrue(a.problems.contains { abs(($0.line ?? 0) - line) <= 2 || want == "used twice" }, "\(want): \(a.problems) near \(line)") }
        }
        for t in ["", "{}", "[]", "hello", "{ \"format\": \"other\" }", "{ \"items\": [ {} ] }", "{ \"version\": 9, \"items\": [] }", String(repeating: "[", count: 500)] {
            XCTAssertThrowsError(try Routine.read(t, today: m), t)
        }
    }
    func testForgivesWhatEditorsDo() throws {
        let t = "\u{FEFF}{ // my routine\n \u{201C}items\u{201D}: [ { \u{201C}title\u{201D}: \u{201C}Tea \u{1F375}\u{201D}, 'x': 1 } ] }"
        XCTAssertThrowsError(try Routine.read(t, today: m))
        let ok = t.replacingOccurrences(of: "'x': 1", with: "/* hi */ \"area\": \"Rest\", \"days\": \"Daily\", \"notes\": \"a\\u00e9\\n\\\"b\\\"\",")
        let r = try Routine(standard: Routine.read(ok, today: m), today: m)
        XCTAssertEqual(r.items[0].title, "Tea \u{1F375}"); XCTAssertEqual(r.items[0].detail, "a\u{e9}\n\"b\"")
    }

    func testGuideExamplesLoad() throws {
        let parts = RoutineGuide.text.components(separatedBy: "```json\n").dropFirst().map { $0.components(separatedBy: "```")[0] }
        XCTAssertEqual(parts.count, 4)
        for t in parts { XCTAssertNoThrow(try Routine.read(t, today: m), "\(t)"); XCTAssertFalse(try RoutineSync.load(t, journal: Sample.journal(), today: m).entries.isEmpty) }
    }

    func testExampleRoutineLoads() throws {
        let text = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Docs/Example Routine.json"), encoding: .utf8)
        let c = try RoutineSync.load(text, journal: Sample.journal(), today: m)
        XCTAssertEqual(c.name, "A simple student week"); XCTAssertTrue(c.summary.isBig)
        if let out = ProcessInfo.processInfo.environment["ROUTINE_OUT"] { try Routine(Sample.journal(), today: m).file.write(toFile: out, atomically: true, encoding: .utf8) }
    }

    // MARK: Two devices

    func testTwoDevicesAgree() {
        var phone = Device(began: m), f: String?; phone.check(&f, m)
        var mac = Device(clock: 500_000, from: phone.journal, began: m); mac.check(&f, m)
        // The phone changes something. The Mac sees the new file before the phone's save arrives, and leaves it be.
        let e = Engine(phone.journal, today: m), b = e.blocks.first { $0.id == "day.call" }!; var n = b; n.title = "Call home"
        phone.add(Plan.edit(b, to: n, journal: phone.journal, today: m)); phone.check(&f, m, now: 1000)
        let sent = f; mac.check(&f, m, now: 2000); XCTAssertEqual(f, sent)
        mac.journal.merge(phone.journal); mac.check(&f, m, now: 3000); XCTAssertEqual(f, sent); XCTAssertEqual(mac.item("day.call", m)?.title, "Call home")
        // An edit to the file reaches both, whoever sees it first.
        edit(&f, "\"title\": \"Call home\"", "\"title\": \"Phone call\""); var g = f
        mac.check(&f, m, now: 4000); phone.check(&g, m, now: 4000)
        phone.journal.merge(mac.journal); mac.journal.merge(phone.journal)
        XCTAssertEqual(mac.item("day.call", m)?.title, "Phone call"); XCTAssertEqual(phone.item("day.call", m)?.title, "Phone call")
        XCTAssertEqual(f, g); phone.check(&f, m, now: 5000); mac.check(&f, m, now: 5000); XCTAssertEqual(f, g)
    }

    /// Random edits in the app on two devices and in the file, with syncing in between.
    func testRandomEditsAlwaysSettle() {
        var r = SystemRandomNumberGenerator()
        for seed in 0..<12 {
            var today = m + seed * 11, f: String?
            var dev = [Device(clock: 1_000_000, began: today)]; dev[0].check(&f, today)
            dev.append(Device(clock: 1_000_000, from: dev[0].journal, began: today)); dev[1].check(&f, today)
            var now: Int64 = 0
            for round in 0..<14 {
                now += 60_000
                let i = Int.random(in: 0..<2, using: &r), e = Engine(dev[i].journal, today: today)
                dev[i].clock = max(dev[i].clock, 1_000_000 + now)
                switch Int.random(in: 0..<6, using: &r) {
                case 0: if let q = e.summary(today).quests.randomElement(using: &r) { dev[i].add([.progress(day: today, quest: q.id, value: 1, earned: e.worth(q.block))]) }
                case 1: if let b = Routine.live(dev[i].journal, today: today).randomElement(using: &r) { var n = b; n.title = "App \(round)"; n.start = 600; n.end = 630; dev[i].add(Plan.edit(b, to: n, journal: dev[i].journal, today: today)) }
                case 2: if let b = Routine.live(dev[i].journal, today: today).randomElement(using: &r) { dev[i].add(Plan.remove(b, journal: dev[i].journal, today: today)) }
                case 3: today = today + 1
                case 4: f = f!.replacingFirst("\"title\": \"", with: "\"title\": \"File \(round) ")
                default: f = f!.replacingFirst("\"items\": [", with: "\"items\": [ { \"title\": \"New \(round)\", \"area\": \"chores\", \"days\": \"every day\" },")
                }
                let xp = dev.map { d in d.journal.entries.values.reduce(0.0) { if case .progress(_, _, let v, let w) = $1.kind { $0 + Double(w.xp) * v } else { $0 } } }
                for k in [i, 1 - i, i] {
                    dev[k].journal.merge(dev[1 - k].journal); dev[k].clock = max(dev[k].clock, dev[1 - k].clock)
                    dev[k].check(&f, today, now: now); XCTAssertTrue(dev[k].problems.isEmpty, "\(dev[k].problems)")
                }
                dev[1 - i].journal.merge(dev[i].journal); dev[1 - i].check(&f, today, now: now)
                let a = Routine(dev[0].journal, today: today), b = Routine(dev[1].journal, today: today)
                XCTAssertEqual(a, b); XCTAssertEqual(f, a.file)
                XCTAssertGreaterThanOrEqual(dev[0].journal.entries.values.reduce(0.0) { if case .progress(_, _, let v, let w) = $1.kind { $0 + Double(w.xp) * v } else { $0 } }, xp.max()!, "progress was lost")
                XCTAssertEqual(Set(a.items.map(\.id)).count, a.items.count)
            }
        }
    }
}
