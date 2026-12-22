import XCTest
@testable import EmbersteadCore

final class RewardTests: XCTestCase {
    /// Monday
    let t = Day(2027, 1, 4)
    /// Someone new, with goals typed as sentences.
    func start(_ s: Starter, _ texts: String...) -> Player {
        var p = Player(start: t)
        for k in s.entries(p.journal, today: t) { p.add(k) }
        for (i, x) in texts.enumerated() {
            guard case .goal(let g)? = Quick.read(x, today: t) else { XCTFail(x); continue }
            let b = g.build(id: "goal.\(i)", today: t); for q in b.quests { p.add(Plan.add(q, journal: p.journal, today: t)) }; p.add(.trail(b.goal, deleted: false))
        }
        return p
    }
    func story(_ p: Player, _ d: Day) -> [GoalState] { Engine(p.journal, today: d).story() }
    func gain(_ p: inout Player, _ d: Day, _ change: (inout Player) -> Void) -> [Gain] { let a = story(p, d); change(&p); return Rewards.gains(a, story(p, d)) }

    func testEveryKindOfGoalSaysHowFarItMoved() {
        var p = start(.empty, "Save $2,000 by June 30", "Run 100 miles by May 1", "Journal every day for 30 days", "Gym 3 times a week for 8 weeks", "Send my application by Friday", "Lose 15 pounds by May", "Read 12 books by December 31", "Stretch 20 times by March 1")
        func quest(_ p: Player, _ i: Int) -> String { Engine(p.journal, today: t).scheduled(t).first { $0.root == "goal.\(i).quest" }!.id }
        var g = gain(&p, t) { $0.add(.log(step: "goal.0.1", day: t, value: 150)) }
        XCTAssertEqual(g.map(\.amount), ["+$150"]); XCTAssertEqual(g[0].before, 0); XCTAssertEqual(g[0].after, 0.075, accuracy: 1e-9); XCTAssertEqual(g[0].detail, "$150 of $2,000")
        g = gain(&p, t) { $0.set(t, quest($0, 1)) }; XCTAssertEqual(g.count, 1); XCTAssertTrue(g[0].amount.hasSuffix(" miles") && g[0].amount.hasPrefix("+"), g[0].amount); XCTAssertGreaterThan(g[0].after, g[0].before)
        g = gain(&p, t) { $0.set(t, quest($0, 2)) }; XCTAssertEqual(g.map(\.amount), ["+1 day"])
        g = gain(&p, t) { $0.set(t, quest($0, 3)) }; XCTAssertEqual(g.map(\.amount), ["+1 this week"]); XCTAssertEqual(g[0].detail, "1 of 3 this week"); XCTAssertEqual(g[0].after, 1.0 / 3, accuracy: 1e-9)
        g = gain(&p, t) { $0.add(.chapter(id: "goal.4.1", done: true, day: t)) }; XCTAssertEqual(g.map(\.amount), ["Step done"]); XCTAssertTrue(g[0].finished); XCTAssertEqual(g[0].after, 1)
        g = gain(&p, t) { $0.add(.log(step: "goal.5.1", day: t, value: 1)) }; XCTAssertEqual(g.map(\.amount), ["+1 lb lost"])
        g = gain(&p, t) { $0.add(.log(step: "goal.6.1", day: t, value: 1)) }; XCTAssertEqual(g.map(\.amount), ["+1 book"])
        g = gain(&p, t) { $0.set(t, quest($0, 7)) }; XCTAssertEqual(g.map(\.amount), ["+1"]); XCTAssertEqual(g[0].detail, "Stretch 20 times: 1 of 20")
        // Going backwards isn't a gain, and neither is nothing.
        XCTAssertTrue(gain(&p, t) { $0.add(.log(step: "goal.0.1", day: t, value: 100)) }.isEmpty); XCTAssertTrue(gain(&p, t) { _ in }.isEmpty)
        XCTAssertEqual(Rewards.bump(-1.5, "lb"), "\u{2212}1.5 lb")
    }
    func testQuickAmountsFitTheGoal() {
        func bumps(_ a: Double, _ b: Double, _ u: String, now: Double? = nil) -> [Double] {
            var p = start(.empty); p.add(.trail(Trail(id: "g", title: "G", subtitle: "", area: .home, chapters: [Chapter(id: "g.1", title: "S", summary: "", date: nil, goal: .amount(start: a, target: b, unit: u, from: t), boss: nil)], starts: t), deleted: false))
            if let now { p.add(.log(step: "g.1", day: t, value: now)) }
            return story(p, t)[0].chapters[0].bumps
        }
        XCTAssertEqual(bumps(0, 2000, "$"), [25, 50, 100]); XCTAssertEqual(bumps(0, 12, "books"), [1]); XCTAssertEqual(bumps(200, 185, "lb"), [-0.5, -1]); XCTAssertEqual(bumps(0, 100, "%"), [1, 5, 10])
        XCTAssertEqual(bumps(3400, 0, "$"), [-50, -100, -250]); XCTAssertEqual(bumps(0, 1, ""), [1]); XCTAssertEqual(bumps(0, 50_000, "words"), [500, 1000, 2500]); XCTAssertEqual(bumps(0, 2000, "$", now: 2000), [])
        for s in [0.1, 3, 7, 40, 900, 1e6, 1e9] { let b = bumps(0, s, "$"); XCTAssertTrue((1...3).contains(b.count), "\(s): \(b)") }
    }

    func testReachingAGoalIsTheBiggestMoment() {
        var p = start(.empty, "Save $900 by March 15", "Clean out the garage in 3 weeks"), d = t + 20
        p.add(.log(step: "goal.0.1", day: t + 5, value: 400))
        var was = Engine(p.journal, today: d); p.add(.log(step: "goal.0.1", day: d, value: 900)); var now = Engine(p.journal, today: d)
        var kinds = Coach.celebrations(before: was, was.state(), after: now, now.state()).map(\.kind)
        XCTAssertTrue(kinds.contains(.goal("goal.0"))); XCTAssertFalse(kinds.contains(.chapter("goal.0.1")), "one moment, not two")
        XCTAssertEqual(now.state().monuments.map(\.id), ["goal.0"])
        let tale = now.tale(of: now.story().first { $0.id == "goal.0" }!)
        XCTAssertEqual(tale.days, 21); XCTAssertEqual(tale.lines.map(\.value), ["$0", "$900"])
        // It keeps its day, whatever happens later, and the earliest one wins between devices.
        p.add(.reached(goal: "goal.0", day: d)); p.add(.reached(goal: "goal.0", day: d + 30)); XCTAssertEqual(p.journal.reached("goal.0"), d)
        d = d + 10; was = Engine(p.journal, today: d); p.add(.chapter(id: "goal.1.1", done: true, day: d)); now = Engine(p.journal, today: d)
        kinds = Coach.celebrations(before: was, was.state(), after: now, now.state()).map(\.kind); XCTAssertTrue(kinds.contains(.goal("goal.1")))
        XCTAssertEqual(now.state().monuments.map(\.id), ["goal.0", "goal.1"], "in the order they were reached")
        XCTAssertEqual(HomesteadLook(now.state(), minute: 720).monuments.count, 2)
        XCTAssertEqual(try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(p.journal)), p.journal)
    }
    func testABossAtTheEndGetsBoth() {
        var p = start(.empty); var g = GoalDraft(); g.title = "New career"; g.measure = .steps(["Resume", "Interview"]); g.boss = true; g.date = t + 60
        p.add(.trail(g.build(id: "goal.b", today: t).goal, deleted: false)); p.add(.chapter(id: "goal.b.1", done: true, day: t))
        let was = Engine(p.journal, today: t); p.add(.chapter(id: "goal.b.2", done: true, day: t)); let now = Engine(p.journal, today: t)
        let c = Coach.celebrations(before: was, was.state(), after: now, now.state()).filter { switch $0.kind { case .boss, .goal: true; default: false } }
        XCTAssertEqual(c.map(\.kind), [.boss("goal.b.2"), .goal("goal.b")]); XCTAssertEqual(c.map(\.coins)[1], 0, "the coins are only counted once")
    }

    func testNewUsersStartFresh() {
        for s in Starter.allCases {
            let p = start(s), e = Engine(p.journal, today: t)
            var titles = Set<String>(); for i in 0..<400 { titles.formUnion(e.scheduled(t + i).map(\.title)) }
            XCTAssertEqual(titles.count, s == .empty ? 0 : 5, "\(titles)"); XCTAssertTrue(e.story().isEmpty); XCTAssertNil(e.routine.starts); XCTAssertTrue(e.state().late.isEmpty)
            XCTAssertFalse(Coach.greeting(e, e.state(), minute: 600).text.contains("schedule"))
        }
        // The same before the built-in plan's first day, while its prologue would be running.
        let d = Day(2026, 12, 23); var p = Player(start: d); for k in Starter.gentle.entries(p.journal, today: d) { p.add(k) }
        XCTAssertEqual(Engine(p.journal, today: d).scheduled(d).count, 5); XCTAssertEqual(Engine(p.journal, today: d + 20).scheduled(d + 20).count, 5)
        XCTAssertEqual(Set(Engine(p.journal, today: d).missingRoles(Engine(p.journal, today: d).summary(d))), [.training, .study])
    }
    /// Setting up from a file: the built-in plan goes first, then the file comes in.
    func testAFileOnDayOneIsAllThereIs() throws {
        let d = Day(2026, 12, 23); var p = Player(start: d)
        for k in Starter.empty.entries(p.journal, today: d) { p.add(k) }
        let file = #"{ "format": "emberstead-routine", "version": 1, "items": [ { "title": "Gym", "area": "training", "days": ["mon"], "tag": "gym" } ] }"#
        for k in try RoutineSync.load(file, journal: p.journal, today: d).entries { p.add(k) }
        let e = Engine(p.journal, today: d); XCTAssertNil(e.routine.starts); XCTAssertTrue(e.story().isEmpty, "a file without goals doesn't bring anyone else's")
        XCTAssertEqual(Set((0..<200).flatMap { e.scheduled(d + $0).map(\.title) }), ["Gym"])
    }
    func testAnEmptyBoardEarnsNoStreak() {
        let p = start(.empty); let s = p.state(t + 10); XCTAssertEqual(s.streak, 0); XCTAssertEqual(s.gloom, 0); XCTAssertEqual(s.coins, 0)
        var q = start(.gentle); q.finish(t); q.finish(t + 1); XCTAssertEqual(q.state(t + 1).streak, 2)
    }
    func testChecklistsAreKept() {
        var p = start(.gentle); XCTAssertEqual(p.journal.ticks(t, "tidy"), [])
        p.add(.ticks(day: t, quest: "tidy", steps: [0, 2])); XCTAssertEqual(p.journal.ticks(t, "tidy"), [0, 2]); XCTAssertEqual(p.journal.ticks(t + 1, "tidy"), [], "a new day starts clean")
        p.add(.ticks(day: t, quest: "tidy", steps: [])); XCTAssertEqual(p.journal.ticks(t, "tidy"), [])
    }

    func testSoundsAreShortCleanAndClimb() {
        for s in Chiptune.Sound.all {
            let x = Chiptune.samples(s), top = x.map(abs).max()!, secs = Double(x.count) / Double(Chiptune.rate)
            XCTAssertTrue((0.3...0.81).contains(top), "\(s) peaks at \(top)"); XCTAssertLessThan(secs, s == .goal ? 11.5 : 5.5, "\(s)"); XCTAssertLessThan(x.suffix(200).map(abs).max()!, 0.03, "\(s) ends quietly")
        }
        for n in 1...14 {
            let c = (1...n).map { Chiptune.Sound.climb($0, of: n) }; XCTAssertEqual(c.last, .dayDone); XCTAssertFalse(c.dropLast().contains(.dayDone))
            let steps = c.compactMap { s -> Int? in if case .tick(let i) = s { i } else { nil } }; XCTAssertEqual(steps, steps.sorted())
        }
    }
    func testTheFinaleTellsItsStory() {
        for theme in [nil] + TrailTheme.allCases.map({ Optional($0) }) {
            var g = Sample.trails[1]; g.theme = theme; g.layout = .switchback; g.icon = "jar"
            var l = HomesteadLook(season: .winter, light: .day); l.cabin = 3; l.monuments = ["run", "jar"]
            let f = Finale(g, look: l, season: .winter)
            for (w, h) in [(132, 288), (192, 146), (192, 288), (90, 200)] { for t in stride(from: 0.0, through: 9, by: 0.75) {
                let c = f.frame(t, width: w, height: h, player: .defaultPlayer, coach: .defaultCoach)
                XCTAssertEqual(c.w, w); XCTAssertEqual(c.h, h); XCTAssertFalse(c.px.contains(0), "\(String(describing: theme)) at \(t), \(w)×\(h)")
            } }
        }
        XCTAssertEqual(Homestead.monumentPlaces, 5); XCTAssertNotEqual(Homestead.monument("jar").px, Homestead.monument("run").px)
    }
}
