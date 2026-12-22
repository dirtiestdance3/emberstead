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
    public enum Status: Sendable { case done, current, ahead }
    public var chapter: Chapter
    public var date: Day?
    public var status: Status
    public var progress: Double
    public var detail: String
    /// 1 is untouched, 0 is beaten.
    public var bossHealth: Double
    public var overdue: Bool
    public var id: String { chapter.id }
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
    public var areaXP: [Area: Int] = [:]
    public var areaStreak: [Area: Int] = [:]
    public var status: [Day: DayStatus] = [:]
    public var todaySummary: DaySummary
    public var totalMiles = 0.0
    public var totalStudyMinutes = 0
    public var questsDone = 0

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

    public func story() -> [(trail: Trail, chapters: [ChapterState])] {
        trails.map { trail in
            var foundCurrent = false
            let states = trail.chapters.map { ch -> ChapterState in
                var progress = 0.0, detail = "", done = journal.chapterDone(ch.id) != nil
                if case .quests(let tags, let count, let from, let to) = ch.goal {
                    let have = tally(tags: tags, from: from, to: to).count
                    progress = min(1, Double(have) / Double(count))
                    detail = "\(min(have, count)) of \(count)"
                    if have >= count { done = true }
                }
                if done { progress = 1 }
                var health = done ? 0.0 : 1.0
                if let boss = ch.boss, !done {
                    let t = boss.tags.isEmpty ? tally(area: .study, from: boss.from, to: Story.far).minutes / 60
                                              : Double(tally(tags: boss.tags, from: boss.from, to: Story.far).count)
                    let need = boss.tags.isEmpty ? boss.needed / 60 : boss.needed
                    health = max(0.1, 1 - 0.9 * t / need)
                    detail = "\(Int(min(t, need))) of \(Int(need)) \(boss.unit)"
                }
                let date = ch.date
                let status: ChapterState.Status = done ? .done : foundCurrent ? .ahead : .current
                if status == .current { foundCurrent = true }
                return ChapterState(chapter: ch, date: date, status: status, progress: progress, detail: detail,
                                    bossHealth: health, overdue: !done && (date.map { $0 < today } ?? false))
            }
            return (trail, states)
        }
    }

    func tally(tags: [String] = [], area: Area? = nil, from: Day, to: Day) -> (count: Int, minutes: Double) {
        var n = 0, m = 0.0
        for e in journal.entries.values {
            guard case .progress(let d, _, let v, let w) = e.kind, v > 0, d >= from, d <= to else { continue }
            if let area { if w.area != area { continue } } else if !tags.contains(w.tag) { continue }
            n += 1; m += Double(w.minutes) * v
        }
        return (n, m)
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
            default: break
            }
        }

        var streak = 0, lost = 0, back = 0, kept = 0, tokens = 1, missedRun = 0
        var areaRun: [Area: Int] = [:]
        var d = began
        while d <= today {
            let s = d == today ? g.todaySummary : summary(d)
            g.status[d] = s.status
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
        for t in story() { for c in t.chapters where c.status == .done { xp += c.chapter.xp; coins += c.chapter.coins; finished.insert(c.id) } }
        for e in journal.entries.values {
            if case .award(let id, _, let x, let c) = e.kind, !finished.contains(id) { xp += x; coins += c }
        }

        g.xp = xp; g.coins = max(0, coins); g.level = Level(xp: xp)
        return g
    }
}
