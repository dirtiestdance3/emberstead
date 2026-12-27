import Foundation

/// How much something matters, shown the way Reminders does it: one to three marks.
public enum Priority: String, Codable, CaseIterable, Sendable, Identifiable {
    case low, medium, high
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    public var marks: String { String(repeating: "!", count: rank) }
    public var rank: Int { switch self { case .low: 1; case .medium: 2; case .high: 3 } }
}

/// Somewhere that sets off a reminder when you get there, or when you leave.
public struct Place: Codable, Hashable, Sendable {
    public var name: String
    public var latitude: Double
    public var longitude: Double
    /// How close counts, in meters.
    public var radius: Double
    public var leaving: Bool
    public init(name: String, latitude: Double, longitude: Double, radius: Double = 150, leaving: Bool = false) {
        // About a meter. Finer than that says nothing useful.
        func near(_ v: Double) -> Double { (v * 100_000).rounded() / 100_000 }
        self.name = name; self.latitude = near(latitude); self.longitude = near(longitude); self.radius = radius; self.leaving = leaving
    }
    public var words: String { (leaving ? "Leaving " : "Arriving at ") + name }
}

/// When a reminder goes off, in minutes before the task's time. Without a time, before 0900 that day.
public enum Alert {
    public static let choices = [0, 5, 10, 15, 30, 60, 120, 1440, 2880, 10080]
    public static let longest = 10080
    /// The time a task without one is reminded at.
    public static let morning = 540
    public static func words(_ minutes: Int, timed: Bool) -> String {
        switch minutes {
        case 0: return timed ? "At the time" : "That morning"
        case 1440: return "The day before"
        case 10080: return "A week before"
        case let m where m % 1440 == 0: return "\(m / 1440) days before"
        case 60: return "1 hour before"
        case let m where m % 60 == 0: return "\(m / 60) hours before"
        default: return "\(minutes) minutes before"
        }
    }
}

extension Block {
    /// Something to do once, whether or not it has a date.
    public var isSingle: Bool { switch repeats { case .once, .someday: true; default: false } }
    public var isUndated: Bool { repeats == .someday }
    /// The day its checklist is kept under. Without a date it has one checklist, which waits with it.
    public func tickDay(_ day: Day) -> Day { isUndated ? Day(0) : day }
    /// The same task on a goal's list. When its words don't say what it's about, it takes after the goal.
    public func joining(_ goal: Trail) -> Block {
        var b = self
        b.goal = goal.id
        if icon == nil || icon == Icon.star.rawValue { b.area = goal.area; b.icon = goal.face.rawValue }
        return b
    }
    /// The link, if it's a web address.
    public var url: URL? {
        guard let l = link, let u = URL(string: l.contains("://") ? l : "https://" + l), let s = u.scheme?.lowercased(), s == "https" || s == "http" else { return nil }
        return u
    }
}

/// A task as it stands in a list: what it is, and the next day it's due.
public struct TaskItem: Identifiable, Hashable, Sendable {
    public var quest: QuestState
    /// Nil for something without a date.
    public var day: Day?
    /// Its one day went by without it.
    public var late: Bool
    public var block: Block { quest.block }
    public var id: String { quest.block.id }
}

/// Which tasks a list shows.
public enum TaskFilter: Hashable, Sendable { case scheduled, all, flagged, goal(String), other, done }

/// Something finished, for looking back.
public struct DoneTask: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var area: Area
    public var day: Day
}

/// Every open task, sorted into lists. Each goal under way has one of its own.
public struct TaskBoard: Sendable {
    public var today: Day
    public var items: [TaskItem]
    /// The goal whose list each task is on, by the task's id.
    public var goalOf: [String: String]

    public func list(_ f: TaskFilter) -> [TaskItem] {
        switch f {
        case .all: items
        case .scheduled: items.filter { $0.day != nil }
        case .flagged: items.filter { $0.block.flagged == true }
        case .goal(let id): items.filter { goalOf[$0.id] == id }
        case .other: items.filter { goalOf[$0.id] == nil }
        case .done: []
        }
    }
    /// The same tasks under headings, by when they're due.
    public func sections(_ f: TaskFilter) -> [(title: String, items: [TaskItem])] {
        let names = ["Late", "Today", "Tomorrow", "Next 7 days", "Later", "No date"]
        func place(_ t: TaskItem) -> Int {
            guard let d = t.day else { return 5 }
            return t.late ? 0 : d <= today ? 1 : d == today + 1 ? 2 : d <= today + 7 ? 3 : 4
        }
        let by = Dictionary(grouping: list(f), by: place)
        return names.indices.compactMap { i in by[i].map { (names[i], $0) } }
    }
}

extension Engine {
    /// How long a missed one-time task stays in sight.
    static let lateDays = 30

    /// One-time tasks whose day went by. They stay in sight for a while instead of disappearing.
    public func lateTasks() -> [TaskItem] {
        blocks.compactMap { b -> TaskItem? in
            guard case .once(let d) = b.repeats, b.isQuest, b.ended != true, d < today, today - d <= Engine.lateDays, d >= began, b.occurs(on: d) else { return nil }
            let q = quest(b, on: d)
            return q.done ? nil : TaskItem(quest: q, day: d, late: true)
        }.sorted { ($0.day!, $0.id) < ($1.day!, $1.id) }
    }
    private func quest(_ b: Block, on day: Day) -> QuestState {
        let p = journal.progress(day, b.id), e = p?.earned ?? worth(b)
        return QuestState(block: b, value: p?.value ?? 0, xp: e.xp, coins: e.coins)
    }
    /// The first day from today on that still needs doing. Nil when there isn't one within about a year.
    private func nextDay(_ b: Block) -> Day? {
        func open(_ d: Day) -> Bool { b.occurs(on: d) && !quest(b, on: d).done }
        if case .once(let d) = b.repeats { return d >= today && open(d) ? d : nil }
        var d = max(today, b.from ?? today)
        for _ in 0..<370 { if open(d) { return d }; d = d + 1 }
        return nil
    }
    /// Everything still to do, soonest first, then what has no date with the most important on top.
    public func board(_ story: [GoalState]) -> TaskBoard {
        let live = blocks.filter { $0.isQuest && $0.isLive(today) }.compactMap { b -> TaskItem? in
            if b.isUndated { return TaskItem(quest: QuestState(block: b, value: 0, xp: worth(b).xp, coins: worth(b).coins), day: nil, late: false) }
            return nextDay(b).map { TaskItem(quest: quest(b, on: $0), day: $0, late: false) }
        }
        let items = (lateTasks() + live).sorted { a, b in
            if a.day != b.day { return (a.day ?? Day(.max)) < (b.day ?? Day(.max)) }
            return (a.block.start ?? -1, -(a.block.priority?.rank ?? 0), a.block.title, a.id) < (b.block.start ?? -1, -(b.block.priority?.rank ?? 0), b.block.title, b.id)
        }
        let open = story.filter { $0.horizon != .finished }
        var goalOf: [String: String] = [:]
        for t in items { goalOf[t.id] = goal(of: t.block, in: open) }
        return TaskBoard(today: today, items: items, goalOf: goalOf)
    }
    /// The goal it was put with, or else the first one that counts it.
    private func goal(of b: Block, in open: [GoalState]) -> String? {
        if let g = b.goal, open.contains(where: { $0.id == g }) { return g }
        guard !b.tag.isEmpty else { return nil }
        return open.first { g in
            g.chapters.contains { c in !c.finished && c.status != .passed && c.chapter.feed(on: max(today, c.chapter.start ?? today)).tags.contains(b.tag) }
        }?.id
    }
    /// What got finished lately, newest first.
    public func finishedTasks(days: Int = 30) -> [DoneTask] {
        journal.entries.values.compactMap { e -> (Int64, DoneTask)? in
            guard case .progress(let d, let q, let v, let w) = e.kind, v >= 1, today - d < days else { return nil }
            return (e.at, DoneTask(id: "\(d.n)|\(q)", title: w.title, area: w.area, day: d))
        }.sorted { ($0.1.day, $0.0, $0.1.id) > ($1.1.day, $1.0, $1.1.id) }.map(\.1)
    }
}

extension Reminders {
    /// The ones you set on a task yourself. These come even when the coach's key moments are off.
    public static func yours(_ engine: Engine, minute now: Int, days: Int = 30) -> [Reminder] {
        let today = engine.today
        var out: [(at: Int, Reminder)] = []
        for b in engine.blocks {
            guard let before = b.alert, !b.isUndated else { continue }
            var on: [Day] = []
            if case .once(let d) = b.repeats { on = d >= today ? [d] : [] } else { on = (0..<days).map { today + $0 } }
            for d in on where b.occurs(on: d) && engine.journal.progress(d, b.id)?.value ?? 0 < 1 {
                // Minutes from the start of today, which may land on an earlier day than the task.
                let at = (d - today) * 1440 + (b.start ?? Alert.morning) - before
                if at <= now { continue }
                let sameDay = today + at / 1440 == d, body: String
                if let s = b.start { body = sameDay ? "At \(clock(s))" : "\(clock(s)), \(d.long)" } else { body = sameDay ? "Due today" : "Due \(d.long)" }
                out.append((at, Reminder(id: "task.\(b.id).\(d.n)", day: today + at / 1440, minute: at % 1440, title: b.title, body: body)))
            }
        }
        return out.sorted { ($0.at, $0.1.id) < ($1.at, $1.1.id) }.map(\.1)
    }
    /// Tasks to be reminded of somewhere. One-time ones wait however long it takes; repeating ones only on their day.
    public static func places(_ engine: Engine) -> [(id: String, title: String, place: Place)] {
        let late = Set(engine.lateTasks().map(\.id))
        return engine.blocks.compactMap { b -> (id: String, title: String, place: Place)? in
            guard let p = b.place, b.isQuest, b.ended != true else { return nil }
            let on: Bool = switch b.repeats {
            case .someday: b.isLive(engine.today)
            case .once(let d): late.contains(b.id) || d >= engine.today && b.occurs(on: d) && engine.journal.progress(d, b.id)?.value ?? 0 < 1
            default: b.occurs(on: engine.today) && engine.journal.progress(engine.today, b.id)?.value ?? 0 < 1
            }
            return on ? (id: "place.\(b.id)", title: b.title, place: p) : nil
        }
    }
}
