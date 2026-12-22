import Foundation

public struct QuestState: Identifiable, Hashable, Sendable {
    public var block: Block
    public var value: Double
    public var xp: Int
    public var coins: Int
    public var id: String { block.id }
    public var done: Bool { value >= 1 }
    public var started: Bool { value > 0 }
    /// How many of a counter quest are finished.
    public var count: Int { Int((value * Double(block.target)).rounded()) }
}

public enum DayStatus: String, Sendable { case before, future, pending, kept, rested, missed }

public struct DaySummary: Sendable {
    public var day: Day
    public var quests: [QuestState]
    public var timeline: [Block]
    public var status: DayStatus
    public var doneCount: Int { quests.filter(\.done).count }
    public var fraction: Double { quests.isEmpty ? 0 : quests.map { min(1, $0.value) }.reduce(0, +) / Double(quests.count) }
    public var allDone: Bool { !quests.isEmpty && quests.allSatisfy(\.done) }
    /// Areas with something scheduled, with how far along each is.
    public var areas: [(area: Area, value: Double)] {
        Area.earning.compactMap { a in
            let q = quests.filter { $0.block.area == a }
            return q.isEmpty ? nil : (a, q.map(\.value).reduce(0, +) / Double(q.count))
        }
    }
}

public struct Bounty: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var area: Area
    public var have: Double
    public var need: Double
    public var unit: String
    public var done: Bool { need > 0 && have >= need }
    public var fraction: Double { need <= 0 ? 0 : min(1, have / need) }
    public static let xp = 60, coins = 30
}

public struct ChapterState: Identifiable, Hashable, Sendable {
    public enum Status: Sendable { case done, current, ahead
        /// Its time ran out. The trail goes on without it, and it earns nothing.
        case passed }
    public var chapter: Chapter
    public var date: Day?
    public var status: Status
    public var progress: Double
    public var detail: String
    /// 1 is untouched, 0 is beaten.
    public var bossHealth: Double
    public var overdue: Bool
    public var finished = false
    /// The numbers behind `detail`. For a logged number, `have` is the latest reading.
    public var have = 0.0
    public var need = 0.0
    public var unit = ""
    public var readings: [Double] = []
    public var start: Day?
    public var pace: Pace?
    /// What it takes from here, such as "About $62 a week gets you there".
    public var advice = ""
    /// A second line for the current week, and the numbers behind it.
    public var note = ""
    public var weekHave = 0.0
    public var weekNeed = 0.0
    public enum Pace: Sendable { case ahead, onTrack, behind }
    public var id: String { chapter.id }

    /// You finish it yourself, by marking it done or logging a number.
    public var isByHand: Bool { switch chapter.goal { case .tap, .amount: true; default: false } }
    /// "due today", "in 3 weeks", "2 days late".
    public func when(_ today: Day) -> String {
        guard let date else { return "" }
        if finished { return "done" }
        if status == .passed { return "missed" }
        return away(date - today)
    }
}

/// How far off a day is, in words.
public func away(_ n: Int) -> String {
    switch n {
    case ..<(-1): "\(-n) days late"
    case -1: "1 day late"
    case 0: "due today"
    case 1: "due tomorrow"
    case ..<14: "in \(n) days"
    case ..<60: "in \((n + 3) / 7) weeks"
    case ..<700: "in \((n + 15) / 30) months"
    default: "in \((n + 180) / 365) years"
    }
}
/// "1,250", "3.5"
public func plain(_ v: Double) -> String {
    let r = (abs(v) * 10).rounded() / 10, whole = Int(r)
    var s = String(whole), out = ""
    while s.count > 3 { out = "," + s.suffix(3) + out; s = String(s.dropLast(3)) }
    let tenth = Int(((r - Double(whole)) * 10).rounded())
    return (v < 0 && r > 0 ? "-" : "") + s + out + (tenth > 0 ? ".\(tenth)" : "")
}
public func isMoney(_ unit: String) -> Bool { unit.first.map { "$€£¥".contains($0) } ?? false }
/// "$1,250", "185 lb", "40%"
public func quantity(_ v: Double, _ unit: String) -> String {
    if isMoney(unit) { return (v < 0 ? "-" : "") + unit + plain(abs(v)) }
    return unit.isEmpty ? plain(v) : unit == "%" ? plain(v) + "%" : plain(v) + " " + unit
}

/// A goal with all its steps, and where it stands as a whole.
public struct GoalState: Identifiable, Sendable {
    public enum Horizon: String, CaseIterable, Sendable {
        case soon, season, long, open, finished
        public var title: String {
            switch self { case .soon: "Coming up"; case .season: "This season"; case .long: "The long haul"; case .open: "No end date"; case .finished: "Finished" }
        }
        public var note: String {
            switch self { case .soon: "within 6 weeks"; case .season: "within 6 months"; case .long: "6 months or more"; case .open: "at your own pace"; case .finished: "" }
        }
    }
    public var trail: Trail
    public var chapters: [ChapterState]
    public var start: Day
    public var end: Day?
    public var horizon: Horizon
    /// Steps done plus the part of the current one that's behind you.
    public var progress: Double
    public var id: String { trail.id }
    public var current: ChapterState? { chapters.first { $0.status == .current } }
    public var doneCount: Int { chapters.filter(\.finished).count }

    init(_ trail: Trail, _ chapters: [ChapterState], today: Day, began: Day) {
        self.trail = trail; self.chapters = chapters
        let dates = chapters.compactMap(\.date)
        end = chapters.last?.date.map { max($0, dates.max()!) }
        let known = trail.starts ?? chapters.compactMap(\.chapter.start).min() ?? began
        start = dates.min().map { min(known, $0) } ?? known
        let done = chapters.contains(where: \.finished) && chapters.allSatisfy { $0.finished || $0.status == .passed }
        horizon = done ? .finished : end.map { $0 - today <= 42 ? .soon : $0 - today <= 183 ? .season : .long } ?? .open
        let part = chapters.reduce(0) { $0 + ($1.finished || $1.status == .passed ? 1 : $1.status == .current ? $1.progress : 0) }
        progress = chapters.isEmpty ? 0 : part / Double(chapters.count)
    }
    public func isFed(by b: Block, on day: Day) -> Bool {
        chapters.contains { c in
            if c.finished && (c.date.map { day > $0 } ?? true) { return false }
            let f = c.chapter.feed(on: day)
            return f.tags.contains(b.tag) || f.study && b.area == .study
        }
    }
    /// How soon it needs attention. Lower comes first.
    func urgency(_ today: Day) -> Int {
        guard let c = current else { return .max }
        let days = c.date.map { $0 - today } ?? 400
        return days <= 1 ? days - 1000 : days - (c.pace == .behind ? 30 : 0)
    }
}

public struct Level: Hashable, Sendable {
    public var number: Int
    public var into: Int
    public var needed: Int
    public var fraction: Double { Double(into) / Double(needed) }
    public init(xp: Int) {
        var n = 1, left = max(0, xp)
        while left >= 150 + 35 * (n - 1) { left -= 150 + 35 * (n - 1); n += 1 }
        number = n; into = left; needed = 150 + 35 * (n - 1)
    }
    public var title: String {
        switch number {
        case ..<3: "Newcomer"
        case ..<6: "Homesteader"
        case ..<10: "Trail Hand"
        case ..<15: "Pathfinder"
        case ..<20: "Lamplighter"
        case ..<30: "Warden"
        default: "Legend of the Valley"
        }
    }
}

/// Everything the screens need, worked out from the journal.
public struct GameState: Sendable {
    public var today: Day
    public var began: Day
    public var profile: Profile
    public var xp = 0
    public var level = Level(xp: 0)
    public var coins = 0
    public var streak = 0
    public var bestStreak = 0
    /// A broken streak that three good days in a row will half restore.
    public var embers = 0
    public var emberDays = 0
    public var restTokens = 0
    /// 0 fresh, 3 badly wilted: how many days in a row were missed just before today.
    public var wilt = 0
    /// How the homestead is doing, 0 to 100, and what that looks like: 0 bright to 3 cold.
    public var health = 100
    public var gloom: Int { Vigor.gloom(health) }
    /// Goal steps past their date. They hold the homestead back until they're done or moved.
    public var late: [ChapterState] = []
    public var cottage = Cottage.State()
    public var areaXP: [Area: Int] = [:]
    public var areaStreak: [Area: Int] = [:]
    public var status: [Day: DayStatus] = [:]
    public var todaySummary: DaySummary
    public var totalMiles = 0.0
    public var totalStudyMinutes = 0
    public var questsDone = 0
    public var story: [GoalState] = []
    /// Goals that have been reached, in the order they were. Each one has a statue.
    public var monuments: [GoalState] = []

    /// Goals worth showing today: a step within 6 weeks, one with a pace to keep, or one that today's quests feed.
    public func goalsInPlay(_ limit: Int = .max) -> [GoalState] {
        story.filter { g in
            guard let c = g.current else { return false }
            return c.date.map { $0 - today <= 42 } ?? false || c.pace != nil || todaySummary.quests.contains { g.isFed(by: $0.block, on: today) }
        }
        .sorted { ($0.urgency(today), $0.id) < ($1.urgency(today), $1.id) }.prefix(limit).map { $0 }
    }
    /// Steps to finish by hand that are due on `day`. Today also shows the ones that are late.
    public func due(on day: Day) -> [(goal: GoalState, step: ChapterState)] {
        story.flatMap { g in
            g.chapters.filter { c in
                guard let d = c.date, c.isByHand else { return false }
                return d == day || day == today && !c.finished && d < today && today - d <= 30
            }.map { (g, $0) }
        }
    }

    /// 0 to 5: how far each part of the homestead has grown.
    public func growth(_ area: Area) -> Int {
        let xp = areaXP[area] ?? 0
        return GameState.stages(area).filter { xp >= $0 }.count
    }
    /// XP for each stage, set against what the plan earns in a steady year. The first
    /// stage shows up within days and the last one takes about seven months.
    public static func stages(_ area: Area) -> [Int] {
        let year = switch area { case .training: 27000; case .study: 18000; case .home: 11000; case .rest: 5000; case .food: 3600; case .career: 2400; default: 2000 }
        return [4, 30, 100, 280, 600].map { year * $0 / 1000 }
    }
    /// Levels where the tent becomes a cabin, the cabin grows, and it turns to stone.
    public static let cabinLevels = [4, 20, 41]
    public var cabin: Int { GameState.cabinLevels.filter { level.number >= $0 }.count }
}

public struct Engine: Sendable {
    public let journal: Journal
    public let blocks: [Block]
    public let today: Day
    public let profile: Profile
    public let trails: [Trail]
    public let routine: RoutineInfo

    public init(_ journal: Journal, today: Day) {
        self.journal = journal
        self.today = today
        blocks = Plan.blocks(journal)
        profile = journal.profile
        trails = Story.trails(journal)
        routine = journal.routine
    }

    public var began: Day { min(journal.began ?? today, today) }

    // MARK: Quests

    public func worth(_ b: Block) -> Earned {
        let boost = profile.focus.contains(b.area) ? 1.5 : 1
        return Earned(title: b.title, area: b.area, xp: Int((Double(b.effort.xp) * boost).rounded()),
                      coins: b.effort.coins, minutes: b.minutes, miles: b.miles, role: b.role, tag: b.tag)
    }

    public func scheduled(_ day: Day) -> [Block] {
        blocks.filter { $0.occurs(on: day) }.sorted {
            ($0.start ?? -1, $0.end ?? 9999, $0.id) < ($1.start ?? -1, $1.end ?? 9999, $1.id)
        }
    }

    public func summary(_ day: Day) -> DaySummary {
        let list = scheduled(day)
        let quests = list.filter(\.isQuest).map { b -> QuestState in
            let p = journal.progress(day, b.id)
            let e = p?.earned ?? worth(b)
            return QuestState(block: b, value: p?.value ?? 0, xp: e.xp, coins: e.coins)
        }
        return DaySummary(day: day, quests: quests, timeline: list, status: status(day, quests: quests))
    }

    /// The minimum day: at least a short version of each thing the day asks for, out of
    /// training and study. Days that ask for neither need any one quest.
    func keepsStreak(_ day: Day, quests: [QuestState]) -> Bool {
        let asked = Set(quests.compactMap(\.block.role))
        if asked.isEmpty { return quests.isEmpty || quests.contains(where: \.started) }
        return asked.allSatisfy { role in quests.contains { $0.block.role == role && $0.started } }
    }

    func status(_ day: Day, quests: [QuestState]) -> DayStatus {
        if day > today { return .future }
        if day < began { return .before }
        if keepsStreak(day, quests: quests) { return .kept }
        if journal.usedRest(day) { return .rested }
        // The first day is never held against you.
        return day == today || day == began ? .pending : .missed
    }

    /// What still has to happen today for the streak to hold.
    public func missingRoles(_ s: DaySummary) -> [Role] {
        let asked = Set(s.quests.compactMap(\.block.role))
        return [Role.training, .study].filter { r in
            asked.contains(r) && !s.quests.contains { $0.block.role == r && $0.started }
        }
    }

    // MARK: Weekly bounties

    public func bounties(weekOf day: Day) -> [Bounty] {
        var training = (0, 0), study = (0.0, 0.0), home = (0, 0), bed = (0, 0)
        for i in 0..<7 {
            let d = day.weekStart + i
            if d < began { continue }
            for b in scheduled(d) where b.isQuest {
                let v = journal.progress(d, b.id)?.value ?? 0
                if b.role == .training { training.1 += 1; if v > 0 { training.0 += 1 } }
                if b.area == .study { study.1 += Double(b.minutes); study.0 += Double(b.minutes) * v }
                if b.area == .home || b.area == .food { home.1 += 1; if v >= 1 { home.0 += 1 } }
                if b.tag == "bed" { bed.1 += 1; if v > 0 { bed.0 += 1 } }
            }
        }
        func most(_ n: Int) -> Double { Double(n <= 2 ? n : Int((Double(n) * 0.75).rounded(.up))) }
        let hours = (study.1 * 0.75 / 30).rounded(.up) / 2
        return [
            Bounty(id: "train", title: "Iron and Road", area: .training, have: Double(training.0), need: Double(max(min(training.1, 1), training.1 - 1)), unit: "sessions"),
            Bounty(id: "study", title: "Candle Hours", area: .study, have: (study.0 / 6).rounded() / 10, need: hours, unit: "hours"),
            Bounty(id: "home", title: "Tidy Hearth", area: .home, have: Double(home.0), need: most(home.1), unit: "chores and meals"),
            Bounty(id: "bed", title: "Early Bells", area: .rest, have: Double(bed.0), need: most(bed.1), unit: "nights"),
        ].filter { $0.need > 0 }
    }

    // MARK: Story

    public func story() -> [GoalState] {
        let evidence = journal.entries.values.compactMap { e -> Evidence? in
            guard case .progress(let d, _, let v, let w) = e.kind, v > 0 else { return nil }
            return Evidence(day: d, tag: w.tag, area: w.area, minutes: Double(w.minutes) * v, miles: w.miles * v)
        }
        let readings = journal.readings()
        return trails.map { trail in
            var foundCurrent = false
            let states = trail.chapters.map { ch -> ChapterState in
                var c = measure(ch, evidence, readings[ch.id] ?? [])
                if journal.chapterDone(ch.id) != nil { c.finished = true }
                if c.finished { c.progress = 1 }
                c.bossHealth = c.finished ? 0 : 1
                if let boss = ch.boss, !c.finished {
                    if boss.needed <= 0 { c.bossHealth = max(0.1, 1 - 0.9 * c.progress) }
                    else {
                        let mine = evidence.filter { $0.day >= boss.from && (boss.tags.isEmpty ? $0.area == .study : boss.tags.contains($0.tag)) }
                        let t = boss.tags.isEmpty ? mine.reduce(0) { $0 + $1.minutes } / 60 : Double(mine.count)
                        let need = boss.tags.isEmpty ? boss.needed / 60 : boss.needed
                        c.bossHealth = max(0.1, 1 - 0.9 * t / need)
                        c.detail = "\(Int(min(t, need))) of \(Int(need)) \(boss.unit)"
                        if ch.goal == .tap { c.have = t; c.need = need; c.start = boss.from }
                    }
                }
                c.status = c.finished ? .done : isOver(ch) ? .passed : foundCurrent ? .ahead : .current
                if c.status == .current { foundCurrent = true }
                c.overdue = !c.finished && c.status != .passed && (c.date.map { $0 < today } ?? false)
                pace(&c)
                return c
            }
            return GoalState(trail, states, today: today, began: began)
        }
    }

    /// True once the only days that could finish a step are behind us.
    private func isOver(_ c: Chapter) -> Bool {
        switch c.goal {
        case .quests(_, _, _, let to), .total(_, _, _, _, let to): to < today
        default: false
        }
    }
    struct Evidence { var day: Day, tag: String, area: Area, minutes: Double, miles: Double }

    /// How far along a step is, from what was checked off or logged.
    private func measure(_ ch: Chapter, _ all: [Evidence], _ readings: [(day: Day, value: Double)]) -> ChapterState {
        var c = ChapterState(chapter: ch, date: ch.date, status: .ahead, progress: 0, detail: "", bossHealth: 1, overdue: false)
        c.start = ch.start
        func count(_ have: Double, _ need: Double) { c.have = have; c.need = need; c.progress = need > 0 ? min(1, max(0, have / need)) : 0; c.finished = have >= need - 0.000_1 }
        switch ch.goal {
        case .tap: break
        case .quests(let tags, let n, let from, let to):
            let have = all.filter { $0.day >= from && $0.day <= to && tags.contains($0.tag) }.count
            count(Double(have), Double(n)); c.detail = n == 1 ? "" : "\(min(have, n)) of \(n)"
        case .total(let m, let tags, let need, let from, let to):
            let mine = all.filter { $0.day >= from && $0.day <= to && tags.contains($0.tag) }
            count(m == .miles ? mine.reduce(0) { $0 + $1.miles } : mine.reduce(0) { $0 + $1.minutes } / 60, need)
            c.unit = m.rawValue; c.detail = "\(plain(min(c.have, need))) of \(plain(need)) \(m.rawValue)"
        case .streak(let tags, let days, let from):
            let did = Set(all.filter { $0.day >= from && tags.contains($0.tag) }.map(\.day)), plan = blocks.filter { $0.isQuest && tags.contains($0.tag) }
            var run = 0, best = 0, d = from
            while d <= today {
                if did.contains(d) { run += 1; best = max(best, run) }
                else if d < today, !journal.usedRest(d), plan.contains(where: { $0.occurs(on: d) }) { run = 0 }
                d = d + 1
            }
            count(Double(run), Double(days)); if best >= days { c.finished = true }
            c.unit = "days"; c.detail = "\(c.finished ? days : run) of \(days) days in a row"
        case .weeks(let tags, let per, let weeks, let from):
            let by = Dictionary(grouping: all.filter { $0.day >= from && tags.contains($0.tag) }, by: { $0.day.weekStart }).mapValues(\.count)
            count(Double(by.values.filter { $0 >= per }.count), Double(weeks))
            c.unit = "weeks"; c.detail = "\(min(weeks, Int(c.have))) of \(weeks) good weeks"
            c.note = "\(min(per, by[today.weekStart] ?? 0)) of \(per) this week"
            c.weekHave = Double(by[today.weekStart] ?? 0); c.weekNeed = Double(per)
        case .amount(let start, let target, let unit, _):
            let now = readings.last?.value ?? start, span = target - start
            c.have = now; c.need = target; c.unit = unit; c.readings = readings.map(\.value)
            c.progress = span == 0 ? 1 : min(1, max(0, (now - start) / span))
            c.finished = readings.contains { span >= 0 ? $0.value >= target : $0.value <= target }
            c.detail = span >= 0 ? "\(isMoney(unit) ? quantity(now, unit) : plain(now)) of \(quantity(target, unit))" : "\(quantity(now, unit)), aiming for \(quantity(target, unit))"
        }
        return c
    }

    /// Compares how far along a step is with how much of its time has passed.
    private func pace(_ c: inout ChapterState) {
        guard !c.finished, c.status != .passed, let end = c.date, let start = c.start, end > start, today >= start else { return }
        var done = c.progress, left = c.need - c.have, unit = c.unit, whole = true
        switch c.chapter.goal {
        case .tap:
            guard let boss = c.chapter.boss, boss.needed > 0 else { return }
            done = min(1, c.have / max(1, c.need)); unit = boss.tags.isEmpty ? "study hours" : boss.unit; whole = !boss.tags.isEmpty
        case .quests(_, let n, _, _): if n < 4 { return }
        case .weeks(_, _, let n, _): if n < 3 { return }
        case .streak(_, let days, _):
            // A streak can't be rushed. It either still fits or it doesn't.
            c.pace = end - today + 1 >= days - Int(c.have) ? .onTrack : .behind
            c.advice = c.pace == .behind ? "There aren't enough days left. Move the date, or go for the longest run you can." : ""
            return
        case .total, .amount: left = abs(left); whole = false
        }
        let expected = min(1, Double(today - start) / Double(end - start))
        c.pace = today - start < 3 ? .onTrack : done >= expected + 0.1 ? .ahead : done >= expected - 0.1 ? .onTrack : .behind
        let weeks = Double(end - today) / 7
        if case .weeks = c.chapter.goal { c.pace = weeks + 1 >= left ? .onTrack : .behind; return }
        guard left > 0, end > today else { return }
        if weeks < 1 { c.advice = "\(quantity(whole ? left.rounded(.up) : left, unit)) to go" }
        else {
            let per = left / weeks
            c.advice = "About \(quantity(whole || per >= 10 ? per.rounded(.up) : (per * 10).rounded(.up) / 10, unit)) a week gets you there"
        }
    }

    // MARK: Goals through the day and week

    /// The goals a quest moves forward on `day`.
    public func goals(for b: Block, on day: Day, in story: [GoalState]) -> [GoalState] {
        guard b.isQuest else { return [] }
        return story.filter { $0.isFed(by: b, on: day) }
    }
    /// How many of the week's quests move a goal forward, and how many are done.
    public func week(of day: Day, for goal: GoalState) -> (done: Int, planned: Int) {
        var done = 0, planned = 0
        for i in 0..<7 {
            let d = day.weekStart + i
            for b in blocks where b.isQuest && b.occurs(on: d) && goal.isFed(by: b, on: d) {
                planned += 1; if journal.progress(d, b.id)?.value ?? 0 > 0 { done += 1 }
            }
        }
        return (done, planned)
    }

    /// Milestones for the calendar.
    public func milestones() -> [Day: [ChapterState]] {
        var out: [Day: [ChapterState]] = [:]
        for t in story() { for c in t.chapters { if let d = c.date { out[d, default: []].append(c) } } }
        return out
    }

    // MARK: Everything

    public static let streakPrizes: [(days: Int, coins: Int)] = [(3, 15), (7, 50), (14, 100), (30, 250), (60, 500), (100, 1000)]
    public static let perfectDay = (xp: 50, coins: 15)

    public func state() -> GameState {
        var g = GameState(today: today, began: began, profile: profile, todaySummary: summary(today))
        var xp = 0, coins = 0, finished = Set<String>()

        for e in journal.entries.values {
            switch e.kind {
            case .progress(_, _, let v, let w):
                guard v > 0 else { continue }
                let got = Int((Double(w.xp) * v).rounded())
                xp += got
                coins += Int((Double(w.coins) * v).rounded())
                g.areaXP[w.area, default: 0] += got
                g.totalMiles += w.miles * v
                if w.area == .study { g.totalStudyMinutes += Int(Double(w.minutes) * v) }
                if v >= 1 { g.questsDone += 1 }
            case .buy(_, let cost), .redeem(_, let cost, _): coins -= cost
            case .tend(_, _, _, let c): coins += c
            default: break
            }
        }

        var streak = 0, lost = 0, back = 0, kept = 0, tokens = 1, missedRun = 0
        var areaRun: [Area: Int] = [:]
        let chores = Cottage.chores(journal)
        var health = 100, dawn = 100
        var d = began
        while d <= today {
            let s = d == today ? g.todaySummary : summary(d)
            g.status[d] = s.status
            dawn = health
            // A day with nothing on it is neither here nor there.
            if s.quests.isEmpty, s.status == .kept { d = d + 1; continue }
            health = min(100, max(0, health + Vigor.change(s.status, done: s.doneCount, chores: chores[d] ?? 0)))
            switch s.status {
            case .kept:
                streak += 1; kept += 1; missedRun = 0
                if lost > 0 {
                    back += 1
                    if back == 3 { streak += lost / 2; lost = 0; back = 0 }
                }
                if kept % 7 == 0 { tokens = min(3, tokens + 1) }
            case .rested: tokens = max(0, tokens - 1)
            case .missed:
                missedRun += 1
                lost = max(lost, streak); streak = 0; back = 0
            default: break
            }
            g.bestStreak = max(g.bestStreak, streak)
            if s.allDone { xp += Engine.perfectDay.xp; coins += Engine.perfectDay.coins; finished.insert("perfect.\(d.n)") }
            for (a, v) in s.areas {
                if v > 0 { areaRun[a, default: 0] += 1 } else if d < today && s.status != .rested { areaRun[a] = 0 }
            }
            d = d + 1
        }
        g.streak = streak; g.restTokens = tokens; g.areaStreak = areaRun
        g.embers = lost / 2; g.emberDays = back
        g.wilt = min(3, missedRun)
        for p in Engine.streakPrizes where g.bestStreak >= p.days { coins += p.coins }

        var w = began.weekStart
        while w <= today {
            for b in bounties(weekOf: w) where b.done { xp += Bounty.xp; coins += Bounty.coins; finished.insert("bounty.\(w.n).\(b.id)") }
            w = w + 7
        }
        g.story = story()
        for t in g.story { for c in t.chapters where c.status == .done { xp += c.chapter.xp; coins += c.chapter.coins; finished.insert(c.id) } }
        for e in journal.entries.values {
            if case .award(let id, _, let x, let c) = e.kind, !finished.contains(id) { xp += x; coins += c }
        }

        g.xp = xp; g.coins = max(0, coins); g.level = Level(xp: xp)

        g.monuments = g.story.filter { $0.horizon == .finished }.map { ($0, tale(of: $0).reached) }.sorted { ($0.1, $0.0.id) < ($1.1, $1.0.id) }.map(\.0)
        // Only what slipped on your watch: not dates from before you moved in.
        g.late = g.story.flatMap(\.chapters).filter { c in c.overdue && c.isByHand && c.date.map { today - $0 <= 30 && $0 >= began } ?? false }
        let most = 100 - min(40, g.late.count * 10)
        g.health = min(health, most)
        g.cottage = Cottage.state(journal, today: today, questsDone: g.todaySummary.doneCount, dawnGloom: Vigor.gloom(min(dawn, most)), level: g.level.number)
        return g
    }
}
