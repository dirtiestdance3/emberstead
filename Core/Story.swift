import Foundation

public struct Boss: Codable, Hashable, Sendable {
    public var name: String
    public var taunt: String
    /// Which sprite to draw.
    public var sprite: String
    /// Completed quests that wear the boss down, by tag, or all study minutes when empty.
    /// With nothing `needed`, the step's own progress wears it down.
    public var tags: [String]
    public var from: Day
    public var needed: Double
    public var unit: String
}

public struct Chapter: Codable, Identifiable, Hashable, Sendable {
    public enum Goal: Codable, Hashable, Sendable {
        /// You mark it done yourself.
        case tap
        /// Finishes by itself after `count` quests with one of these tags inside the dates.
        case quests(tags: [String], count: Int, from: Day, to: Day)
        /// Adds up the miles or hours of quests with these tags.
        case total(Measure, tags: [String], amount: Double, from: Day, to: Day)
        /// So many scheduled days in a row. Days it isn't scheduled, and rest days, don't break it.
        case streak(tags: [String], days: Int, from: Day)
        /// So many weeks with at least `perWeek` of these quests. They don't have to be in a row.
        case weeks(tags: [String], perWeek: Int, weeks: Int, from: Day)
        /// A number you log yourself, going up (savings) or down (weight, debt).
        case amount(start: Double, target: Double, unit: String, from: Day)
    }
    public enum Measure: String, Codable, Sendable { case miles, hours }
    public var id: String
    public var title: String
    public var summary: String
    public var date: Day?
    public var goal: Goal
    public var boss: Boss?
    /// How hard the step is. Beating a boss pays extra on top.
    public var effort: Effort?
    public var size: Effort { effort ?? (boss == nil ? .medium : .hard) }
    public var xp: Int { size.stepXP + (boss == nil ? 0 : Effort.boss.xp) }
    public var coins: Int { size.stepCoins + (boss == nil ? 0 : Effort.boss.coins) }

    /// The quest tags that move this step forward on `day`, and whether all study does.
    func feed(on day: Day) -> (tags: Set<String>, study: Bool) {
        var tags = Set<String>(), study = false
        switch goal {
        case .quests(let t, _, let from, let to), .total(_, let t, _, let from, let to): if day >= from && day <= to { tags.formUnion(t) }
        case .streak(let t, _, let from), .weeks(let t, _, _, let from): if day >= from { tags.formUnion(t) }
        case .tap, .amount: break
        }
        if let boss, day >= boss.from { if boss.tags.isEmpty { study = boss.needed > 0 } else { tags.formUnion(boss.tags) } }
        return (tags, study)
    }
    /// The first day that counts, when the step has one.
    public var start: Day? {
        let g: Day? = switch goal {
        case .tap: nil
        case .quests(_, _, let f, _), .total(_, _, _, let f, _), .streak(_, _, let f), .weeks(_, _, _, let f), .amount(_, _, _, let f): f
        }
        return [g, boss?.from].compactMap { $0 }.min()
    }
}

/// What it'll feel like to get there, what's likely to get in the way, and what you'll do when it does.
/// With the goal itself as the wish, that spells WOOP. Every part is optional.
public struct Woop: Codable, Hashable, Sendable {
    public var outcome: String
    public var obstacle: String
    public var plan: String
    public init(outcome: String = "", obstacle: String = "", plan: String = "") { self.outcome = outcome; self.obstacle = obstacle; self.plan = plan }
    /// Without stray spaces, or nil when nothing is written.
    public var tidy: Woop? {
        func t(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let w = Woop(outcome: t(outcome), obstacle: t(obstacle), plan: t(plan))
        return w == Woop() ? nil : w
    }
}

public struct Trail: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var area: Area
    public var chapters: [Chapter]
    /// When you set out, for the calendar. Worked out from the steps if it isn't given.
    public var starts: Day?
    /// How it looks: an icon, the land it crosses and the shape of the path. Nil follows the area and season.
    public var icon: String?
    public var theme: TrailTheme?
    public var layout: TrailLayout?
    /// The plan for when it gets hard. Nil in older saves and when nothing is written.
    public var woop: Woop?
    public var face: Icon { icon.flatMap(Icon.init(rawValue:)) ?? Icon(area) }
}

public enum Story {
    /// Stands for "no end". Early versions used 2030, which is too close for a long goal.
    static let far = Day(2200, 1, 1), oldFar = Day(2030, 1, 1)

    /// Every goal in the journal, in the routine's order.
    public static func trails(_ journal: Journal) -> [Trail] {
        var map: [String: Trail] = [:], order: [String] = [], edited: [String: Int64] = [:]
        for (id, at, t, deleted) in journal.entries.values.compactMap({ e -> (String, Int64, Trail, Bool)? in
            if case .trail(let t, let deleted) = e.kind { return (t.id, e.at, t, deleted) } else { return nil }
        }).sorted(by: { $0.0 < $1.0 }) {
            if map[id] == nil { order.append(id) }
            map[id] = deleted ? nil : t; edited[id] = at
        }
        let first = journal.routine.goalOrder
        order = first.filter { map[$0] != nil } + order.filter { !first.contains($0) }
        return order.compactMap { map[$0] }.map { t in
            var t = t
            for i in t.chapters.indices {
                let id = t.chapters[i].id
                if case .quests(let tags, let n, let from, oldFar) = t.chapters[i].goal { t.chapters[i].goal = .quests(tags: tags, count: n, from: from, to: far) }
                if let moved = journal.chapterDateMoved(id), moved > edited[t.id] ?? 0 { t.chapters[i].date = journal.chapterDate(id) }
            }
            return t
        }
    }
}
