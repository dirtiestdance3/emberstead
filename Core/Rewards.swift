import Foundation

/// How far something you just did moved a goal: "+3 miles", from here to there.
public struct Gain: Identifiable, Hashable, Sendable {
    /// The goal it belongs to, and the step that moved.
    public var id: String
    public var step: String
    public var title: String
    public var icon: Icon
    public var area: Area
    public var amount: String
    public var detail: String
    public var before: Double
    public var after: Double
    public var finished: Bool
}

/// A finished goal, remembered: how long it took and what went into it.
public struct GoalTale: Identifiable, Hashable, Sendable {
    public struct Line: Hashable, Sendable { public var name: String; public var value: String }
    public var id: String
    public var title: String
    public var why: String
    public var icon: Icon
    public var began: Day
    public var reached: Day
    public var days: Int { max(1, reached - began + 1) }
    public var lines: [Line]
}

public enum Rewards {
    /// The goals that moved between two moments, the ones that moved most first.
    public static func gains(_ before: [GoalState], _ after: [GoalState]) -> [Gain] {
        after.compactMap { g -> Gain? in
            guard let was = before.first(where: { $0.id == g.id }) else { return nil }
            for c in g.chapters {
                guard let old = was.chapters.first(where: { $0.id == c.id }), !old.finished else { continue }
                let more = c.have - old.have, week = c.weekHave - old.weekHave, done = c.finished
                var amount = "", from = old.progress, to = done ? 1 : c.progress, detail = c.detail
                switch c.chapter.goal {
                case .tap where done: amount = "Step done"; from = 0; detail = c.chapter.title
                case .tap, .quests:
                    // A step you tick yourself can still have a boss that quests wear down.
                    guard more > 0.000_1 else { continue }
                    if case .tap = c.chapter.goal { from = min(1, old.have / max(1, c.need)); to = min(1, c.have / max(1, c.need)) }
                    amount = "+" + plain(more); detail = "\(c.chapter.title): \(c.detail)"
                case .weeks:
                    guard week > 0 || more > 0 else { continue }
                    amount = "+1 this week"; detail = c.note
                    from = min(1, old.weekHave / max(1, c.weekNeed)); to = min(1, c.weekHave / max(1, c.weekNeed))
                case .streak:
                    guard more > 0 else { continue }
                    amount = more == 1 ? "+1 day" : "+\(plain(more)) days"
                case .total:
                    guard more > 0.000_1 else { continue }
                    amount = bump(more, c.unit)
                case .amount(let start, let target, let unit, _):
                    guard abs(more) > 0.000_1, target >= start ? more > 0 : more < 0 else { continue }
                    amount = bump(more, unit)
                }
                return Gain(id: g.id, step: c.id, title: g.trail.title, icon: g.trail.face, area: g.trail.area, amount: amount, detail: detail, before: max(0, from), after: max(0, to), finished: done)
            }
            return nil
        }
        .sorted { ($0.finished ? 1 : 0, $0.after - $0.before, $1.id) > ($1.finished ? 1 : 0, $1.after - $1.before, $0.id) }
    }

    /// "+$25", "+1 book", "−1 lb".
    public static func bump(_ v: Double, _ unit: String) -> String {
        let sign = v < 0 ? "\u{2212}" : "+", n = abs(v)
        let one = n == 1 && unit.count > 2 && unit.hasSuffix("s") && !unit.hasSuffix("ss") ? String(unit.dropLast()) : unit
        return sign + quantity(n, one)
    }
}

extension ChapterState {
    /// Handy amounts to add with one tap, in the direction of the goal. Sized to the goal, so
    /// saving $2,000 offers $25 and reading 12 books offers one.
    public var bumps: [Double] {
        guard case .amount(let start, let target, let unit, _) = chapter.goal, !finished, start != target else { return [] }
        let span = abs(target - start), fine = ["lb", "lbs", "kg", "lb lost", "miles", "hours"].contains(unit)
        let sizes: [Double] = (fine ? [0.5] : []) + [1, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10_000, 25_000, 100_000, 1_000_000]
        let least = sizes.last { $0 <= span / 60 } ?? sizes[0]
        return sizes.filter { $0 >= least && ($0 == least || $0 <= span / 5) }.prefix(3).map { target > start ? $0 : -$0 }
    }
}

extension Engine {
    /// Looks back over a finished goal. `on` is the day it was reached, if it was noted down.
    public func tale(of g: GoalState) -> GoalTale {
        var last: Day?, quests = 0, miles = 0.0, minutes = 0.0
        for e in journal.entries.values {
            guard case .progress(let d, _, let v, let w) = e.kind, v > 0, g.chapters.contains(where: { $0.chapter.feed(on: d).tags.contains(w.tag) }) else { continue }
            quests += 1; miles += w.miles * v; minutes += Double(w.minutes) * v; last = max(last ?? d, d)
        }
        for c in g.chapters { if let d = journal.chapterDone(c.id) { last = max(last ?? d, d) } }
        let readings = journal.readings()
        for c in g.chapters { if let d = readings[c.id]?.last?.day { last = max(last ?? d, d) } }
        let day = min(today, journal.reached(g.id) ?? last ?? today), start = min(g.start, day)

        var lines: [GoalTale.Line] = []
        if g.chapters.count > 1 { lines.append(.init(name: "Steps climbed", value: "\(g.doneCount) of \(g.chapters.count)")) }
        for c in g.chapters {
            guard case .amount(let from, _, let unit, _) = c.chapter.goal, let end = c.readings.last else { continue }
            lines.append(.init(name: "Where you started", value: quantity(from, unit))); lines.append(.init(name: "Where you got to", value: quantity(end, unit)))
        }
        if quests > 0 { lines.append(.init(name: "Quests finished", value: plain(Double(quests)))) }
        if miles >= 1 { lines.append(.init(name: "Miles covered", value: plain(miles))) }
        if minutes >= 60 { lines.append(.init(name: "Hours put in", value: plain((minutes / 6).rounded() / 10))) }
        return GoalTale(id: g.id, title: g.trail.title, why: g.trail.subtitle, icon: g.trail.face, began: start, reached: day, lines: Array(lines.prefix(4)))
    }
}

/// How a new homestead starts out, instead of with somebody else's plan.
public enum Starter: String, CaseIterable, Sendable, Identifiable {
    case gentle, empty
    public var id: String { rawValue }

    /// What to record on day one. It clears the built-in plan and lays this one down.
    public func entries(_ journal: Journal, today: Day) -> [Entry.Kind] {
        // Checked by the tests, so it always loads.
        (try? RoutineSync.load(text, journal: journal, today: today).entries) ?? []
    }
    var text: String {
        let items = self == .empty ? "" : """
            { "id": "water", "title": "Glass of water first thing", "area": "rest", "icon": "drop", "days": "every day", "effort": "easy", "tag": "water" },
            { "id": "move", "title": "Move for 20 minutes", "area": "training", "days": "every day", "effort": "medium", "minutes": 20, "keepsStreak": true, "tag": "move", "notes": "Walk, stretch, lift or dance. Anything counts." },
            { "id": "learn", "title": "Read or learn for 15 minutes", "area": "study", "days": "every day", "effort": "easy", "minutes": 15, "keepsStreak": true, "tag": "learn" },
            { "id": "tidy", "title": "Ten-minute tidy", "area": "chores", "days": "every day", "effort": "easy", "minutes": 10, "tag": "tidy" },
            { "id": "tomorrow", "title": "Pick one thing for tomorrow", "area": "rest", "icon": "pen", "days": "every day", "time": "20:30", "ends": "20:40", "effort": "easy", "tag": "plan" }
            """
        return "{ \"format\": \"emberstead-routine\", \"version\": 1, \"name\": \"My routine\", \"starts\": null, \"items\": [\(items)], \"goals\": [] }"
    }
}
