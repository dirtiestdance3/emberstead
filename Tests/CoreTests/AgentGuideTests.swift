import XCTest
@testable import EmbersteadCore

/// AGENT.md tells an assistant how to write a new user's file, so its example has to work.
final class AgentGuideTests: XCTestCase {
    let today = Day(2027, 1, 4)
    func guide() throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("AGENT.md"), encoding: .utf8)
    }
    func testExampleSetsUpANewUser() throws {
        let text = try guide(), example = text.components(separatedBy: "```json\n")[1].components(separatedBy: "```")[0]
        var journal = Journal(); journal.add(Entry(at: 1, kind: .began(today)))
        let load = try RoutineSync.load(example, journal: journal, today: today)
        for (i, k) in load.entries.enumerated() { journal.add(Entry(at: Int64(i + 2), kind: k)) }
        let e = Engine(journal, today: today), s = e.state()
        // Nothing of the built-in plan is left on any day.
        var titles = Set<String>(); for i in 0..<120 { titles.formUnion(e.summary(today + i).timeline.map(\.title)) }
        XCTAssertEqual(titles, ["Work", "Easy run", "Journal", "Laundry"])
        XCTAssertEqual(s.story.map(\.id).sorted(), ["goal.journal", "goal.run", "goal.save"])
        XCTAssertEqual(s.story.first { $0.id == "goal.save" }?.chapters[0].have, 150)
        XCTAssertEqual(Set(Shop.rewards(journal).map(\.title)), ["Movie night", "New running shoes"])
        XCTAssertTrue(s.late.isEmpty); XCTAssertEqual(s.gloom, 0)
        // The example's own goals can be reached: played forward, they all finish.
        var at: Int64 = 1_000
        for i in 0..<180 { for k in Practice.play(today + i, journal: journal, care: 1) { journal.add(Entry(at: at, kind: k)); at += 1 } }
        for g in Engine(journal, today: today + 180).story() { XCTAssertEqual(g.horizon, .finished, "\(g.trail.title): \(g.chapters.map(\.detail))") }
    }
    /// The choices it lists are the ones the app knows.
    func testListsAreCurrent() throws {
        let text = try guide()
        for name in Icon.choices.map(\.rawValue) + TrailTheme.allCases.map(\.rawValue) + TrailLayout.allCases.map(\.rawValue) + Treat.allCases.map(\.rawValue) + Effort.allCases.map(\.rawValue) + BossArt.all {
            XCTAssertTrue(text.contains("`\(name)`"), "AGENT.md doesn't mention \(name)")
        }
    }
}
