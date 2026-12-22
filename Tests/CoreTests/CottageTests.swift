import XCTest
@testable import EmbersteadCore

final class CottageTests: XCTestCase {
    let m = Sample.start
    /// Does everything on the given days and nothing on the rest.
    func player(_ days: Range<Int>) -> Player {
        var p = Player(start: m)
        for i in days { finish(&p, m + i) }
        return p
    }
    func finish(_ p: inout Player, _ d: Day) { for q in Engine(p.journal, today: d).summary(d).quests { p.set(d, q.id) } }
    func act(_ p: inout Player, _ a: Cottage.Act, _ d: Day, key: String = "k") -> Bool {
        guard let k = Cottage.perform(a, p.state(d), key: key) else { return false }
        p.add(k); return true
    }
    /// The journal without goals that run late, so only days count.
    func bare(_ p: inout Player) { for t in Story.trails(p.journal) { p.add(.trail(t, deleted: true)) } }

    func testMissedDaysDrainItAndGoodOnesBringItBack() {
        var p = player(0..<6); bare(&p)
        XCTAssertEqual(p.state(m + 5).health, 100); XCTAssertEqual(p.state(m + 5).gloom, 0)
        XCTAssertEqual((6...9).map { p.state(m + $0).gloom }, [0, 1, 2, 3], "each missed day shows")
        XCTAssertEqual(p.state(m + 9).streak, 0); let before = p.state(m + 9)
        // One quest already helps, and a few good days put everything right.
        finish(&p, m + 9); XCTAssertGreaterThan(p.state(m + 9).health, before.health + 20); XCTAssertGreaterThan(p.state(m + 9).xp, before.xp)
        finish(&p, m + 10); finish(&p, m + 11); XCTAssertEqual(p.state(m + 11).gloom, 0)
        let e = Engine(p.journal, today: m + 11), s = e.state()
        var q = p; q.set(m + 11, e.summary(m + 11).quests[0].id, 0)
        XCTAssertGreaterThanOrEqual(s.health, q.state(m + 11).health)
    }
    func testRestTokensProtectIt() {
        var p = player(0..<8); bare(&p); let h = p.state(m + 8).health
        p.add(.restToken(day: m + 8, used: true)); XCTAssertEqual(p.state(m + 9).health, h); XCTAssertEqual(p.state(m + 9).gloom, 0)
    }
    func testLateGoalsHoldItBack() {
        var p = player(0..<8); bare(&p)
        for i in 0..<4 { p.add(.trail(Trail(id: "g\(i)", title: "Goal \(i)", subtitle: "", area: .home, chapters: [Chapter(id: "g\(i).1", title: "Step \(i)", summary: "", date: m + 5, goal: .tap, boss: nil)], starts: m), deleted: false)) }
        var s = p.state(m + 7); XCTAssertEqual(s.late.count, 4); XCTAssertEqual(s.health, 60); XCTAssertEqual(s.gloom, 1)
        XCTAssertTrue(Coach.setback(p.state(m + 7)).text.contains("Step 0"))
        for i in 0..<4 { p.add(.chapter(id: "g\(i).1", done: true, day: m + 7)) }
        s = p.state(m + 7); XCTAssertEqual(s.health, 100); XCTAssertEqual(s.gloom, 0)
        XCTAssertTrue(Player(start: m).state(m).late.isEmpty, "nobody arrives already behind"); XCTAssertEqual(Player(start: m).state(m).health, 100)
    }
    func testCoachSpeaksUpAndCelebratesTheReturn() {
        var p = player(0..<6); bare(&p); let d = m + 9
        for g in 1...3 { XCTAssertFalse(Coach.setback(p.state(m + 6 + g)).title.isEmpty) }
        let low = Coach.greeting(Engine(p.journal, today: d), p.state(d), minute: 600).text
        XCTAssertTrue(low.contains("quest") || low.contains("goals") || low.contains("minimum"), low)
        finish(&p, d); finish(&p, d + 1)
        let was = Engine(p.journal, today: d + 2), old = was.state(); finish(&p, d + 2)
        let now = Engine(p.journal, today: d + 2)
        XCTAssertGreaterThan(old.gloom, 0); XCTAssertTrue(Coach.celebrations(before: was, old, after: now, now.state()).contains { $0.kind == .restored })
    }

    func testEnergyComesFromQuests() {
        var p = Player(start: m); XCTAssertEqual(p.state(m).cottage.energy, 2)
        let quests = Engine(p.journal, today: m).summary(m).quests
        p.set(m, quests[0].id); XCTAssertEqual(p.state(m).cottage.energy, 3)
        XCTAssertTrue(act(&p, .feed, m)); XCTAssertFalse(act(&p, .feed, m), "once a day"); XCTAssertTrue(act(&p, .stoke, m)); XCTAssertTrue(act(&p, .cast(quality: 1), m))
        XCTAssertEqual(p.state(m).cottage.energy, 0); XCTAssertFalse(act(&p, .cast(quality: 2), m), "no energy left")
        XCTAssertEqual(p.state(m + 1).cottage.energy, 2, "a new morning")
    }
    func testGrowingSomething() {
        var p = Player(start: m)
        XCTAssertFalse(act(&p, .plant(plot: 0, crop: "crop.starfruit"), m), "not unlocked yet"); XCTAssertFalse(act(&p, .plant(plot: 9, crop: "crop.carrot"), m))
        XCTAssertTrue(act(&p, .plant(plot: 0, crop: "crop.carrot"), m)); XCTAssertFalse(act(&p, .plant(plot: 0, crop: "crop.radish"), m, key: "z"), "already taken")
        for i in 0..<3 { finish(&p, m + i); XCTAssertTrue(act(&p, .water(plot: 0), m + i)); XCTAssertFalse(act(&p, .water(plot: 0), m + i), "once a day") }
        let grown = p.state(m + 2); XCTAssertTrue(grown.cottage.plots[0]!.ready); XCTAssertEqual(grown.cottage.plots[0]!.stage, 3)
        XCTAssertTrue(act(&p, .harvest(plot: 0), m + 2)); let after = p.state(m + 2)
        XCTAssertEqual(after.coins, grown.coins + 10); XCTAssertNil(after.cottage.plots[0]); XCTAssertEqual(after.cottage.book["crop.carrot"], 1)
        XCTAssertTrue(act(&p, .plant(plot: 0, crop: "crop.radish"), m + 2, key: "k2")); XCTAssertEqual(p.state(m + 2).cottage.plots[0]?.waters, 0)
    }
    func testNothingIsPickedFromAFadingCottage() {
        var p = Player(start: m); bare(&p); _ = act(&p, .plant(plot: 1, crop: "crop.radish"), m)
        for i in 0..<2 { finish(&p, m + i); _ = act(&p, .water(plot: 1), m + i) }
        XCTAssertFalse(act(&p, .harvest(plot: 1), m + 5)); finish(&p, m + 5); finish(&p, m + 6); XCTAssertTrue(act(&p, .harvest(plot: 1), m + 6), "it waits for you")
    }
    func testWeedsFishAndWishes() {
        var p = player(0..<3); bare(&p); let d = m + 6
        let g = p.state(d); XCTAssertEqual(g.gloom, 3); XCTAssertEqual(g.cottage.weeds, 6)
        XCTAssertTrue(act(&p, .weed, d)); XCTAssertEqual(p.state(d).cottage.weeds, 5); XCTAssertGreaterThan(p.state(d).health, g.health)
        var seen = Set<String>()
        for i in 0..<200 { var q = Player(start: m + i); finish(&q, m + i); for k in 0..<3 { XCTAssertTrue(act(&q, .cast(quality: k), m + i)) }; seen.formUnion(q.state(m + i).cottage.book.keys); XCTAssertFalse(act(&q, .cast(quality: 2), m + i)) }
        XCTAssertGreaterThanOrEqual(seen.count, 8, "\(seen)")
        for i in 0..<60 {
            let day = m + i * 7; var q = Player(start: day); let w = q.state(day).cottage.wish!
            XCTAssertFalse(act(&q, .wish, day)); for k in 0..<w.need { q.add(.tend(day: day, act: "cast|\(k)", find: w.find.id, coins: 0)) }
            let c = q.state(day).coins; XCTAssertTrue(act(&q, .wish, day)); XCTAssertEqual(q.state(day).coins, c + Cottage.wishCoins); XCTAssertFalse(act(&q, .wish, day + 1))
        }
    }
    /// The same plant picked on two devices pays once, whichever order they sync in.
    func testTwoDevicesAgree() throws {
        var a = Player(start: m); _ = act(&a, .plant(plot: 0, crop: "crop.radish"), m); for i in 0..<2 { finish(&a, m + i); _ = act(&a, .water(plot: 0), m + i) }
        var b = a; XCTAssertTrue(act(&a, .harvest(plot: 0), m + 1)); XCTAssertTrue(act(&b, .harvest(plot: 0), m + 2))
        var x = a.journal, y = b.journal; x.merge(b.journal); y.merge(a.journal); XCTAssertEqual(x, y)
        XCTAssertEqual(Engine(x, today: m + 2).state().cottage.book["crop.radish"], 1)
        XCTAssertEqual(try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(x)), x)
    }
    /// The cottage is a treat on top. Quests and goals stay the way to earn.
    func testCottageCoinsStaySmall() {
        var p = Player(start: m), spent = 0
        for i in 0..<28 {
            let d = m + i; finish(&p, d)
            for k in 0..<4 { if p.state(d).cottage.plots[k] == nil { _ = act(&p, .plant(plot: k, crop: "crop.radish"), d, key: "\(i)-\(k)") }; _ = act(&p, .water(plot: k), d); _ = act(&p, .harvest(plot: k), d) }
            _ = act(&p, .feed, d); _ = act(&p, .stoke, d); for _ in 0..<3 { _ = act(&p, .cast(quality: 2), d) }; _ = act(&p, .wish, d)
        }
        for e in p.journal.entries.values { if case .tend(_, _, _, let c) = e.kind { spent += c } }
        XCTAssertGreaterThan(spent, 100); XCTAssertLessThan(Double(spent), Double(p.state(m + 27).coins) * 0.5, "\(spent) of \(p.state(m + 27).coins)")
    }

    func testTourCoversEverythingBriefly() {
        let s = Tour.stops(player: "", goal: "Save $900")
        XCTAssertEqual(Set(s.compactMap(\.spot)), Set(Tour.Spot.allCases)); XCTAssertEqual(s.compactMap(\.spot).count, Tour.Spot.allCases.count)
        for x in s { XCTAssertLessThan(x.text.count, 165, x.title); XCTAssertTrue(["tasks", "calendar", "cottage"].contains(x.tab)) }
        XCTAssertTrue(s[0].text.contains("Save $900"))
        var p = Profile(); XCTAssertFalse(p.toured); p.onboarded = true
        let old = Data(#"{"onboarded":true,"playerName":"Robin"}"#.utf8); XCTAssertTrue(try JSONDecoder().decode(Profile.self, from: old).toured, "someone already settled in isn't walked round")
        XCTAssertFalse(try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(p)).toured)
    }
    func testEveryStageLooksDifferent() {
        for season in Season.allCases { for light in Light.allCases {
            var seen: [[UInt32]] = [], color: [Double] = []
            for w in 0...3 {
                var l = HomesteadLook(season: season, light: light); l.cabin = 2; l.wilt = w; for a in Area.earning { l.growth[a] = 3 }
                let px = Homestead(l).base.px; seen.append(px)
                color.append(px.reduce(0.0) { let (r, g, b) = PixelCanvas.unpack($1); return $0 + Double(max(r, g, b) - min(r, g, b)) } / Double(px.count))
            }
            XCTAssertEqual(Set(seen).count, 4); XCTAssertEqual(color, color.sorted(by: >), "\(season) \(light) loses color step by step: \(color)"); XCTAssertLessThan(color[3], color[0] * 0.6)
        } }
        for f in Cottage.finds { XCTAssertGreaterThan(FindArt.draw(f.id).px.filter { $0 != 0 }.count, 50, f.id) }
        XCTAssertEqual(Set(Cottage.finds.map { FindArt.draw($0.id).px }).count, Cottage.finds.count)
    }
}
