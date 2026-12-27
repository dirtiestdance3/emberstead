import XCTest
@testable import EmbersteadCore

final class QuickTests: XCTestCase {
    /// Tuesday
    let t = Day(2027, 1, 5)
    func goal(_ s: String, line: UInt = #line) -> GoalDraft {
        if case .goal(let g)? = Quick.read(s, today: t) { return g }
        XCTFail("\(s) should be a goal, got \(String(describing: Quick.read(s, today: t)))", line: line); return GoalDraft()
    }
    func quest(_ s: String, line: UInt = #line) -> Block {
        if case .quest(let b)? = Quick.read(s, today: t) { return b }
        XCTFail("\(s) should be a quest, got \(String(describing: Quick.read(s, today: t)))", line: line); return Block(id: "", title: "", area: .home, repeats: .once(t))
    }

    func testGoalsInPlainWords() {
        let cases: [(String, String, GoalDraft.Measure, Day, Icon)] = [
            ("Save $2,000 by June 30", "Save $2,000", .number(from: 0, to: 2000, unit: "$"), Day(2027, 6, 30), .jar),
            ("I want to save $5k by the end of the year", "Save $5k", .number(from: 0, to: 5000, unit: "$"), Day(2027, 12, 31), .jar),
            ("Pay off my $3,400 credit card by October", "Pay off my $3,400 credit card", .number(from: 3400, to: 0, unit: "$"), Day(2027, 10, 31), .jar),
            ("Run 100 miles by May 1st", "Run 100 miles", .miles(100), Day(2027, 5, 1), .run),
            ("Study Spanish for 50 hours by 7/31", "Study Spanish for 50 hours", .hours(50), Day(2027, 7, 31), .study),
            ("Read 12 books this year", "Read 12 books this year", .number(from: 0, to: 12, unit: "books"), t + 90, .study),
            ("Read 12 books by December 31, 2027", "Read 12 books", .number(from: 0, to: 12, unit: "books"), Day(2027, 12, 31), .study),
            ("Journal every day for 30 days", "Journal, 30 days in a row", .streak(30), t + 34, .pen),
            ("Meditate 21 days in a row", "Meditate, 21 days in a row", .streak(21), t + 25, .rest),
            ("No sugar for 30 days", "No sugar, 30 days in a row", .streak(30), t + 34, .food),
            ("Go to the gym 3 times a week for 8 weeks", "Go to the gym 3 times a week", .weekly(times: 3, weeks: 8), t + 62, .training),
            ("Practice piano twice a week", "Practice piano twice a week", .weekly(times: 2, weeks: 8), t + 62, .study),
            ("Lose 15 pounds by May", "Lose 15 pounds", .number(from: 0, to: 15, unit: "lb lost"), Day(2027, 5, 31), .training),
            ("Go from 200 to 185 lbs by June", "Go from 200 to 185 lbs", .number(from: 200, to: 185, unit: "lb"), Day(2027, 6, 30), .heart),
            ("Send my application by Friday", "Send my application", .once, Day(2027, 1, 8), .career),
            ("Clean out the garage in 3 weeks", "Clean out the garage", .once, t + 21, .home),
            ("finish my degree by 2029", "Finish my degree", .once, Day(2029, 12, 31), .study),
            ("Do 50 pushups 20 times by March 1", "Do 50 pushups 20 times", .times(20), Day(2027, 3, 1), .training),
        ]
        for (text, title, measure, date, icon) in cases {
            let g = goal(text)
            XCTAssertEqual(g.title, title, text); XCTAssertEqual(g.measure, measure, text); XCTAssertEqual(g.date, date, "\(text): \(g.date?.long ?? "none") \(g.date?.year ?? 0)")
            if title != "Practice piano twice a week", !text.contains("Lose") { XCTAssertEqual(g.icon, icon, text) }
            XCTAssertTrue(g.isReady, text)
            let b = g.build(id: "goal.x", today: t); XCTAssertEqual(b.goal.title, title); XCTAssertEqual(b.quests.isEmpty, !g.needsQuest, text)
        }
        XCTAssertEqual(goal("Save $500 by March because I want to sleep better").why, "I want to sleep better")
        let g = goal("Floss for 30 days straight"); XCTAssertEqual(g.quest, "Floss"); XCTAssertEqual(g.days, Set(1...7)); XCTAssertEqual(g.icon, .tooth)
    }
    func testQuestsInPlainWords() {
        let gym = quest("Gym mon wed fri at 5:30pm"); XCTAssertEqual(gym.title, "Gym"); XCTAssertEqual(gym.repeats, .weekly([1, 3, 5])); XCTAssertEqual(gym.start, 1050); XCTAssertEqual(gym.role, .training)
        let dentist = quest("Dentist tomorrow at 2pm"); XCTAssertEqual(dentist.title, "Dentist"); XCTAssertEqual(dentist.repeats, .once(t + 1)); XCTAssertEqual(dentist.start, 840)
        XCTAssertEqual(quest("Call mom every Sunday").repeats, .weekly([7])); XCTAssertEqual(quest("Call mom every Sunday").title, "Call mom"); XCTAssertEqual(quest("Call mom every Sunday").area, .social)
        XCTAssertEqual(quest("Take vitamins every morning").repeats, .weekly(Array(1...7))); XCTAssertEqual(quest("Take vitamins every morning").start, 420)
        XCTAssertEqual(quest("Laundry on weekends").repeats, .weekly([6, 7])); XCTAssertEqual(quest("Water the plants").repeats, .once(t)); XCTAssertEqual(quest("Water the plants").title, "Water the plants")
        XCTAssertEqual(quest("Read for 20 minutes every night").minutes, 30); XCTAssertEqual(quest("Read for 20 minutes every night").title, "Read"); XCTAssertEqual(quest("Yoga Tuesdays and Thursdays").repeats, .weekly([2, 4]))
        XCTAssertEqual(quest("Pay rent monthly").repeats, .monthly(date: 5)); XCTAssertEqual(quest("Oil change Friday").repeats, .once(Day(2027, 1, 8))); XCTAssertEqual(quest("Run 3 miles tomorrow").miles, 3)
        XCTAssertEqual(quest("Lunch with Sam at noon on Saturday").start, 720)
        for s in ["", "   ", "42", "!!!", "$"] { XCTAssertNil(Quick.read(s, today: t), s) }
    }
    /// Whatever is typed, it never crashes and always makes something the routine file accepts.
    func testAnySentenceIsSafe() throws {
        let bits = ["save", "$2,000", "by", "June 31", "every day", "for 30 days", "3 times a week", "at 25", "at 7", "feb 30", "from 200 to 185 lb", "because", "in 0 weeks", "13/45", "for 9999999999999999999 days", "\u{1F600}", "run", "100 miles", "\"quoted\"", "@|", "every", "monday"]
        var r = SystemRandomNumberGenerator()
        for _ in 0..<1500 {
            let s = (0..<Int.random(in: 1...6, using: &r)).map { _ in bits.randomElement(using: &r)! }.joined(separator: " ")
            var k: [Entry.Kind] = []
            switch Quick.read(s, today: t) {
            case .goal(let g)?: guard g.isReady else { continue }; let b = g.build(id: "goal.t", today: t); k = b.quests.map { .block($0, deleted: false) } + [.trail(b.goal, deleted: false)]
            case .quest(var b)?: b.id = "my.t"; k = [.block(b, deleted: false)]
            case nil: continue
            }
            let j = Routine.applying(k, to: Journal()), f = Routine(j, today: t).file
            XCTAssertNoThrow(try Routine(standard: Routine.read(f, today: t), today: t), "\(s)\n\((try? Routine.read(f, today: t)) == nil)")
        }
    }
    func testSmartPartsAndEconomy() {
        let g = goal("Run 100 miles by May 1 because summer is coming")
        XCTAssertEqual(g.smart(today: t).map(\.letter).joined(), "SMART"); XCTAssertTrue(g.smart(today: t).allSatisfy(\.ready)); XCTAssertEqual(g.load(today: t), "about 6.1 miles a week")
        XCTAssertEqual(Effort.allCases.map(\.rawValue), ["easy", "medium", "hard"]); XCTAssertEqual(Effort(named: "Epic"), .hard)
        XCTAssertEqual(try JSONDecoder().decode([Effort].self, from: Data("[\"epic\",\"easy\"]".utf8)), [.hard, .easy], "old saves still open")
        XCTAssertEqual([200, 350, 500, 900, 2000, 9000].map { Treat(cost: $0) }, [.small, .small, .medium, .medium, .big, .big])
        XCTAssertEqual(Set(Shop.rewards(Journal()).map(\.cost)), Set(Treat.allCases.map(\.cost)))
    }

    // MARK: WOOP

    func testWoopIsOptionalAndCarriesIntoTheGoal() {
        var g = goal("Run 100 miles by May 1")
        XCTAssertEqual(g.woopParts.map(\.letter).joined(), "WOOP"); XCTAssertEqual(g.woopParts.map(\.ready), [true, false, false, false])
        XCTAssertTrue(g.isReady); XCTAssertNil(g.build(id: "goal.t", today: t).goal.woop, "nothing written, nothing saved")
        g.woop = Woop(outcome: "  ", obstacle: " It's cold out ", plan: "Go for ten minutes\n")
        XCTAssertEqual(g.build(id: "goal.t", today: t).goal.woop, Woop(obstacle: "It's cold out", plan: "Go for ten minutes"))
    }
    func testWoopSurvivesTheRoutineFileAndOldSaves() throws {
        var g = goal("Run 100 miles by May 1"); g.woop = Woop(outcome: "I feel strong", obstacle: "It's \"too\" cold", plan: "Go for ten minutes")
        let b = g.build(id: "goal.t", today: t), k: [Entry.Kind] = b.quests.map { .block($0, deleted: false) } + [.trail(b.goal, deleted: false)], j = Routine.applying(k, to: Journal())
        let r = Routine(j, today: t), back = try Routine(standard: Routine.read(r.file, today: t), today: t)
        XCTAssertEqual(back.goals.first { $0.id == "goal.t" }?.woop, g.woop); XCTAssertTrue(Routine.changes(to: back, journal: j, today: t).entries.isEmpty)
        // A goal saved before there was a WOOP has no such field, and still opens.
        var plain = b.goal; plain.woop = nil
        let old = try JSONEncoder().encode(plain)
        XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("woop")); XCTAssertEqual(try JSONDecoder().decode(Trail.self, from: old), plain)
    }

    // MARK: A whole run

    /// Nine goals written as sentences, played day by day and edited along the way. Every
    /// one of them is finished, nothing earned is ever lost, and the routine file keeps up.
    func testGoalsReachTheEndWhileBeingEdited() throws {
        var d = Device(began: t), f: String?, xp = 0
        d.check(&f, t)
        let texts = ["Send my application by next Friday", "Save $900 by March 15", "Go from 200 to 190 lbs by April 1", "Journal every day for 21 days", "Go to the gym 3 times a week for 5 weeks",
                     "Run 60 miles by April 1", "Practice guitar for 20 hours by April 15", "Read 4 books by April 10", "Stretch 25 times by March 30"]
        for (i, s) in texts.enumerated() { let b = goal(s).build(id: "goal.\(i)", today: t); d.add(b.quests.map { Plan.add($0, journal: d.journal, today: t) } + [.trail(b.goal, deleted: false)]) }
        var journey = GoalDraft(); journey.title = "New career"; journey.measure = .steps(["Update resume", "Ten applications", "First interview"]); journey.date = Day(2027, 4, 1); journey.boss = true; journey.theme = .night; journey.layout = .staircase
        d.add([.trail(journey.build(id: "goal.j", today: t).goal, deleted: false)])
        d.check(&f, t)

        func goalState(_ id: String, _ day: Day) -> GoalState { Engine(d.journal, today: day).story().first { $0.id == id }! }
        func change(_ day: Day, _ k: [Entry.Kind]) { d.add(k + Routine.keepsakes(k, journal: d.journal, today: day)) }
        var finished: [String: Int] = [:]
        for i in 0..<125 {
            let day = t + i
            d.add(Practice.play(day, journal: d.journal, care: 0.97))
            let before = Engine(d.journal, today: day).state()
            XCTAssertGreaterThanOrEqual(before.xp, xp, "day \(i)")
            switch i {
            case 6: // the target goes up, and gets harder
                var g = goalState("goal.1", day).trail; g.chapters[0].goal = .amount(start: 0, target: 1200, unit: "$", from: t); g.chapters[0].effort = .hard; change(day, [.trail(g, deleted: false)])
            case 9: // the date moves out and the look changes
                var g = goalState("goal.5", day).trail; g.chapters[0].date = Day(2027, 4, 20); g.theme = .desert; g.layout = .switchback; g.icon = "trophy"; change(day, [.trail(g, deleted: false)])
            case 12: // the quest behind a goal moves to other days
                let b = Engine(d.journal, today: day).blocks.first { $0.root == "goal.4.quest" && $0.isLive(day) }!; var n = b; n.repeats = .weekly([1, 2, 4, 6]); n.effort = .hard; n.start = 420; n.end = 480; change(day, Plan.edit(b, to: n, journal: d.journal, today: day))
            case 15: f = f!.replacingFirst("\"title\": \"Read 4 books\"", with: "\"title\": \"Read 5 books\"").replacingFirst("\"start\": 0, \"target\": 4", with: "\"start\": 0, \"target\": 5") // from the file
            case 20: // another step in the middle of the journey
                var g = goalState("goal.j", day).trail; g.chapters.insert(Chapter(id: "goal.j.x", title: "Mock interview", summary: "", date: day + 30, goal: .tap, boss: nil), at: 1); change(day, [.trail(g, deleted: false)])
            default: break
            }
            d.check(&f, day); XCTAssertTrue(d.problems.isEmpty, "\(d.problems)")
            let after = Engine(d.journal, today: day).state(); XCTAssertGreaterThanOrEqual(after.xp, before.xp, "editing on day \(i) cost XP"); xp = after.xp
            for g in after.story where g.horizon == .finished && finished[g.id] == nil { finished[g.id] = i }
        }
        for i in 0..<texts.count { XCTAssertNotNil(finished["goal.\(i)"], "\(texts[i]) never finished: \(goalState("goal.\(i)", t + 124).chapters.map(\.detail))") }
        XCTAssertNotNil(finished["goal.j"]); XCTAssertEqual(goalState("goal.j", t + 124).chapters.count, 4)
        XCTAssertEqual(goalState("goal.1", t + 124).chapters[0].need, 1200); XCTAssertEqual(goalState("goal.7", t + 124).trail.title, "Read 5 books"); XCTAssertEqual(goalState("goal.5", t + 124).trail.theme, .desert)
        XCTAssertTrue(f!.contains("\"theme\": \"desert\"") && f!.contains("\"icon\": \"trophy\""))
        print("FINISHED on day:", finished.filter { $0.key.hasPrefix("goal.") }.sorted { $0.value < $1.value }.map { "\($0.key.dropFirst(5)):\($0.value)" }.joined(separator: " "), "| level", Engine(d.journal, today: t + 124).state().level.number)
    }

    func testWhenItHappensInWords() {
        XCTAssertEqual(Repeat.weekly([1, 3, 5]).words(t), "Mon, Wed and Fri"); XCTAssertEqual(Repeat.weekly([7]).words(t), "Sundays"); XCTAssertEqual(Repeat.weekly([1, 2, 3, 4, 5]).words(t), "Weekdays")
        XCTAssertEqual(Repeat.once(t + 1).words(t), "Tomorrow"); XCTAssertEqual(Repeat.weekly([2, 4]).words(t), "Tue and Thu"); XCTAssertEqual(Repeat.monthly(date: 31).words(t), "The last day of the month")
    }
}

final class ArtTests: XCTestCase {
    func testEveryIconAndTrailIsDrawn() {
        for i in Icon.allCases { XCTAssertGreaterThan(i.draw().px.filter { $0 != 0 }.count, 40, "\(i)") }
        XCTAssertEqual(Set(Icon.choices).count, Icon.choices.count)
        for t in [nil] + TrailTheme.allCases.map({ Optional($0) }) { for l in TrailLayout.allCases { for n in [1, 4, 12] {
            let c = TrailArt.draw(.study, theme: t, layout: l, count: n, reached: n / 2, bosses: [n - 1], season: .spring)
            XCTAssertEqual(c.h, TrailArt.height(n)); XCTAssertFalse(c.px.contains(0), "\(String(describing: t)) \(l) has holes")
            for i in 0..<n { XCTAssertTrue((40...152).contains(TrailArt.stop(i, of: n, l).x)) }
        } } }
    }
    /// The fall starts in the sky, ends exactly on the homestead and never jumps.
    func testDescentLandsOnTheHomestead() {
        for light in Light.allCases {
            let look = HomesteadLook(season: .winter, light: light), d = Descent(look), home = Homestead(look).frame(0)
            let end = d.frame(fall: 1, tick: 3, width: 132, height: 288, home: home)
            XCTAssertEqual(end.px, home.cropped(30, 0, 132, 288).px, "\(light) ends on the real thing")
            XCTAssertFalse(d.frame(fall: 0, tick: 0, width: 192, height: 146, home: home).px.contains(0))
            for (w, h) in [(1, 1), (192, 288), (500, 500), (60, 288)] { XCTAssertFalse(d.frame(fall: 0.5, tick: 99, width: w, height: h, home: home).px.isEmpty) }
        }
        var last = 0.0
        for i in 1...200 { let e = Descent.ease(Double(i) / 200); XCTAssertGreaterThanOrEqual(e, last); XCTAssertLessThan(e - last, 0.02); last = e }
        XCTAssertEqual(last, 1, accuracy: 1e-9); XCTAssertEqual(Descent.ease(0), 0)
    }
}
