import Foundation

/// What a finished quest was worth at the moment it was checked off. Kept with the
/// entry so editing or deleting a quest later never rewrites history.
public struct Earned: Codable, Hashable, Sendable {
    public var title: String
    public var area: Area
    public var xp: Int
    public var coins: Int
    public var minutes: Int
    public var miles: Double
    public var role: Role?
    public var tag: String
}

/// One thing that happened. The save file is a list of these, and the whole game state
/// is worked out from them, so two devices sync by simply combining their lists.
public struct Entry: Codable, Hashable, Identifiable, Sendable {
    public enum Kind: Codable, Hashable, Sendable {
        /// `value` runs from 0 (not done) to 1 (done).
        case progress(day: Day, quest: String, value: Double, earned: Earned)
        case restToken(day: Day, used: Bool)
        case chapter(id: String, done: Bool, day: Day)
        case chapterDate(id: String, day: Day)
        case buy(item: String, cost: Int)
        case redeem(title: String, cost: Int, day: Day)
        case block(Block, deleted: Bool)
        case reward(RealReward, deleted: Bool)
        case profile(Profile)
        case began(Day)
        case routine(RoutineInfo)
        case trail(Trail, deleted: Bool)
        /// Where a number goal stands: the reading for that day.
        case log(step: String, day: Day, value: Double)
        /// XP kept from a finished chapter that has since left the routine.
        case award(id: String, title: String, xp: Int, coins: Int)
        /// Something planted in one of your plots. `key` names this planting.
        case plant(plot: Int, crop: String, day: Day, key: String)
        /// Something done around the cottage, and what came of it.
        case tend(day: Day, act: String, find: String?, coins: Int)
        /// Which lines of a quest's checklist are ticked that day.
        case ticks(day: Day, quest: String, steps: [Int])
        /// The day a goal was first reached.
        case reached(goal: String, day: Day)
    }
    public var id: String
    /// Milliseconds since 1970.
    public var at: Int64
    public var kind: Kind

    public init(id: String = UUID().uuidString, at: Int64, kind: Kind) {
        self.id = id; self.at = at; self.kind = kind
    }

    /// Entries with the same slot replace each other; the newest wins.
    /// Purchases of real rewards have no slot: every one counts.
    var slot: String {
        switch kind {
        case .progress(let d, let q, _, _): "p|\(d.n)|\(q)"
        case .restToken(let d, _): "r|\(d.n)"
        case .chapter(let id, _, _): "c|\(id)"
        case .chapterDate(let id, _): "cd|\(id)"
        case .buy(let item, _): "b|\(item)"
        case .redeem: "x|\(id)"
        case .block(let b, _): "k|\(b.id)"
        case .reward(let r, _): "w|\(r.id)"
        case .profile: "profile"
        case .began: "began"
        case .routine: "routine"
        case .trail(let t, _): "t|\(t.id)"
        case .log(let step, let d, _): "l|\(step)|\(d.n)"
        case .award(let id, _, _, _): "a|\(id)"
        case .plant(let plot, _, _, _): "g|\(plot)"
        case .ticks(let d, let q, _): "s|\(d.n)|\(q)"
        case .reached(let g, _): "f|\(g)"
        // A plant is picked once and a wish granted once, whichever day and device it was.
        case .tend(let d, let act, _, _): act.hasPrefix("harvest") || act.hasPrefix("wish") ? "h|\(act)" : "h|\(d.n)|\(act)"
        }
    }
    /// True if `self` should replace `other` in the same slot. The start date keeps the
    /// earliest day; everything else keeps the latest entry. Ties break on id so that
    /// every device picks the same winner.
    func beats(_ other: Entry) -> Bool {
        if case .began(let a) = kind, case .began(let b) = other.kind, a != b { return a < b }
        if case .reached(_, let a) = kind, case .reached(_, let b) = other.kind, a != b { return a < b }
        return (at, id) > (other.at, other.id)
    }
}

public struct Journal: Codable, Hashable, Sendable {
    public private(set) var entries: [String: Entry] = [:]
    public init() {}

    @discardableResult
    public mutating func add(_ e: Entry) -> Bool {
        if let old = entries[e.slot], !e.beats(old) { return false }
        entries[e.slot] = e
        return true
    }
    /// Combine with another device's journal. The order of merging never matters.
    @discardableResult
    public mutating func merge(_ other: Journal) -> Bool {
        var changed = false
        for e in other.entries.values where entries[e.slot] != e { if add(e) { changed = true } }
        return changed
    }

    struct File: Codable { var version: Int; var entries: [Entry] }
    /// Reads past entries it doesn't understand, so a save from a newer version still opens.
    struct Tolerant: Decodable {
        var entry: Entry?
        init(from decoder: Decoder) throws { entry = try? Entry(from: decoder) }
    }
    struct TolerantFile: Decodable { var entries: [Tolerant] }
    public init(from decoder: Decoder) throws {
        for e in try TolerantFile(from: decoder).entries { if let e = e.entry { add(e) } }
    }
    public func encode(to encoder: Encoder) throws {
        try File(version: 1, entries: entries.values.sorted { ($0.at, $0.id) < ($1.at, $1.id) }).encode(to: encoder)
    }

    // MARK: Reading

    public struct Progress: Sendable { public var value: Double; public var earned: Earned; public var at: Int64 }

    public func progress(_ day: Day, _ quest: String) -> Progress? {
        guard let e = entries["p|\(day.n)|\(quest)"], case .progress(_, _, let v, let earned) = e.kind else { return nil }
        return Progress(value: v, earned: earned, at: e.at)
    }
    public var profile: Profile {
        if let e = entries["profile"], case .profile(let p) = e.kind { return p }
        return Profile()
    }
    public var began: Day? {
        if let e = entries["began"], case .began(let d) = e.kind { return d }
        return nil
    }
    public func ticks(_ day: Day, _ quest: String) -> Set<Int> {
        if let e = entries["s|\(day.n)|\(quest)"], case .ticks(_, _, let s) = e.kind { return Set(s) }
        return []
    }
    public func reached(_ goal: String) -> Day? {
        if let e = entries["f|\(goal)"], case .reached(_, let d) = e.kind { return d }
        return nil
    }
    public func usedRest(_ day: Day) -> Bool {
        if let e = entries["r|\(day.n)"], case .restToken(_, let used) = e.kind { return used }
        return false
    }
    public func chapterDone(_ id: String) -> Day? {
        if let e = entries["c|\(id)"], case .chapter(_, true, let day) = e.kind { return day }
        return nil
    }
    public func chapterDate(_ id: String) -> Day? {
        if let e = entries["cd|\(id)"], case .chapterDate(_, let day) = e.kind { return day }
        return nil
    }
    /// When the chapter's date was last moved on its own.
    func chapterDateMoved(_ id: String) -> Int64? { entries["cd|\(id)"]?.at }
    /// Every logged number by step, oldest first.
    public func readings() -> [String: [(day: Day, value: Double)]] {
        var out: [String: [(day: Day, value: Double)]] = [:]
        for e in entries.values { if case .log(let s, let d, let v) = e.kind { out[s, default: []].append((d, v)) } }
        return out.mapValues { $0.sorted { $0.day < $1.day } }
    }
    public var routine: RoutineInfo {
        if let e = entries["routine"], case .routine(let r) = e.kind { return r }
        return RoutineInfo()
    }
    public func owns(_ item: String) -> Bool { entries["b|\(item)"] != nil }
}
