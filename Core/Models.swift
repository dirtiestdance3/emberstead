import Foundation

/// The parts of life the app tracks. Each one grows a different part of the homestead.
public enum Area: String, Codable, CaseIterable, Sendable, Identifiable {
    case training, study, career, home, food, rest, social, play, work
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .training: "Training"
        case .study: "Study"
        case .career: "Career"
        case .home: "Chores"
        case .food: "Meals"
        case .rest: "Rest"
        case .social: "People"
        case .play: "Play"
        case .work: "Work"
        }
    }
    /// Areas that can earn XP, in the order they are listed.
    public static let earning: [Area] = [.training, .study, .career, .home, .food, .rest, .social]
}

/// How hard something is. This is the only thing anyone chooses; XP and coins follow from it.
public enum Effort: String, Codable, CaseIterable, Sendable, Identifiable {
    case easy, medium, hard
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    public var xp: Int { switch self { case .easy: 10; case .medium: 20; case .hard: 40 } }
    public var coins: Int { switch self { case .easy: 2; case .medium: 5; case .hard: 10 } }
    /// The same three sizes for a step of a goal.
    public var stepXP: Int { switch self { case .easy: 50; case .medium: 150; case .hard: 300 } }
    public var stepCoins: Int { switch self { case .easy: 15; case .medium: 40; case .hard: 90 } }
    public static let boss = (xp: 200, coins: 110)

    /// Early versions had a fourth size, which reads as hard.
    public init?(named s: String) {
        let l = s.lowercased()
        if let e = Effort(rawValue: l) { self = e } else if l == "epic" { self = .hard } else { return nil }
    }
    public init(from decoder: Decoder) throws { self = Effort(named: try decoder.singleValueContainer().decode(String.self)) ?? .medium }
}

/// How big a real treat is. Its price follows from that.
public enum Treat: String, CaseIterable, Sendable, Identifiable {
    case small, medium, big
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    public var cost: Int { switch self { case .small: 200; case .medium: 600; case .big: 2000 } }
    public var note: String { switch self { case .small: "a few good days"; case .medium: "about two weeks"; case .big: "a month or more" } }
    init(cost: Int) { self = cost < 400 ? .small : cost < 1300 ? .medium : .big }
}

/// What a quest contributes to the "minimum day" that keeps a streak alive.
public enum Role: String, Codable, Sendable { case training, study }

/// What in Apple Health can complete a quest.
public enum HealthLink: Codable, Hashable, Sendable {
    case run(miles: Double)
    case strength(minutes: Int)
    case bedtime(by: Int)
}

public enum Repeat: Codable, Hashable, Sendable {
    /// 1 = Monday ... 7 = Sunday
    case weekly([Int])
    /// Every second week, counted from the anchor day.
    case everyOtherWeek(anchor: Day)
    case firstOfMonth(weekday: Int)
    case once(Day)
    /// Every so many days, counted from the anchor day.
    case interval(days: Int, anchor: Day)
    /// The same date each month. 31 means the last day of shorter months.
    case monthly(date: Int)
    /// No date. It waits on its list until it's done.
    case someday

    public func matches(_ day: Day) -> Bool {
        switch self {
        case .weekly(let days): return days.contains(day.weekday)
        case .everyOtherWeek(let anchor): return (day - anchor) % 14 == 0
        case .firstOfMonth(let weekday): return day.weekday == weekday && day.dayOfMonth <= 7
        case .once(let d): return d == day
        case .interval(let days, let anchor): return (day - anchor) % max(1, days) == 0
        case .monthly(let date): return day.dayOfMonth == min(date, day.nextMonthStart - day.monthStart)
        case .someday: return false
        }
    }

    /// "Mon, Wed and Fri", "Tomorrow", "Every other week".
    public func words(_ today: Day) -> String {
        switch self {
        case .weekly(let d):
            let s = Set(d)
            if s.count == 7 { return "Every day" }; if s == [1, 2, 3, 4, 5] { return "Weekdays" }; if s == [6, 7] { return "Weekends" }
            let n = s.sorted().map { s.count == 1 ? Day.weekdayNames[$0 - 1] + "s" : String(Day.weekdayNames[$0 - 1].prefix(3)) }
            return n.count < 2 ? n.first ?? "Never" : n.dropLast().joined(separator: ", ") + " and " + n[n.count - 1]
        case .once(let d): return d == today ? "Today" : d == today + 1 ? "Tomorrow" : d.long
        case .everyOtherWeek: return "Every other week"
        case .firstOfMonth(let w): return "The first \(Day.weekdayNames[w - 1]) of the month"
        case .interval(let n, _): return "Every \(n) days"
        case .monthly(let d): return d == 31 ? "The last day of the month" : "Monthly on day \(d)"
        case .someday: return "No date"
        }
    }
}

/// One entry in the plan: either a quest that earns XP, or a plain timeline block.
public struct Block: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var detail: String
    public var start: Int?
    public var end: Int?
    public var area: Area
    public var isQuest: Bool
    public var effort: Effort
    public var repeats: Repeat
    public var from: Day?
    public var until: Day?
    public var steps: [String]
    /// More than 1 makes a counter, such as three study sessions.
    public var target: Int
    /// Focused minutes the finished quest is worth, for weekly totals.
    public var minutes: Int
    public var miles: Double
    public var role: Role?
    public var health: HealthLink?
    /// Groups quests for story progress, such as "longrun" or "career.resume".
    public var tag: String
    /// Days left out of the repeat, such as race day or a day you chose to skip.
    public var skip: [Day] = []
    /// Taken out of the routine. Kept only because it was already done on its last day.
    public var ended: Bool?
    /// A chosen icon. Without one, it follows the area.
    public var icon: String?
    // What Reminders would offer. All of it is optional, so older saves still open.
    public var flagged: Bool?
    public var priority: Priority?
    /// The goal whose list it's on. Without one, it goes with a goal that counts its tag, if any.
    public var goal: String?
    /// Minutes before its time to be reminded. Nil means no reminder.
    public var alert: Int?
    public var place: Place?
    public var link: String?
    public var face: Icon { icon.flatMap(Icon.init(rawValue:)) ?? (["run", "longrun", "race"].contains(tag) ? .run : Icon(area)) }

    public init(id: String, title: String, detail: String = "", start: Int? = nil, end: Int? = nil,
                area: Area, isQuest: Bool = true, effort: Effort = .easy, repeats: Repeat,
                from: Day? = nil, until: Day? = nil, steps: [String] = [], target: Int = 1,
                minutes: Int = 0, miles: Double = 0, role: Role? = nil,
                health: HealthLink? = nil, tag: String = "", skip: [Day] = [], icon: String? = nil) {
        self.id = id; self.title = title; self.detail = detail; self.start = start; self.end = end
        self.area = area; self.isQuest = isQuest; self.effort = effort; self.repeats = repeats
        self.from = from; self.until = until; self.steps = steps; self.target = max(1, target)
        self.minutes = minutes; self.miles = miles; self.role = role; self.health = health; self.tag = tag; self.skip = skip; self.icon = icon
    }

    /// The id without its edit date. It stays the same however often a quest is edited.
    public var root: String { String(id.split(separator: "@", omittingEmptySubsequences: false)[0]) }

    /// True while the block still has days ahead of it, today included.
    public func isLive(_ today: Day) -> Bool {
        if ended == true { return false }
        if let until, until < today { return false }
        if case .once(let d) = repeats { return d >= today }
        return true
    }

    public func occurs(on day: Day) -> Bool {
        if let from, day < from { return false }
        if let until, day > until { return false }
        if skip.contains(day) { return false }
        return repeats.matches(day)
    }

    public var timeText: String {
        guard let start else { return "Any time" }
        guard let end else { return clock(start) }
        return clock(start) + "–" + clock(end)
    }
    /// Quests that offer the shorter "minimum version".
    public var hasMinimum: Bool { isQuest && role != nil && target == 1 && minutes > 30 }

    public enum Part: String, CaseIterable, Sendable { case anytime, morning, afternoon, evening }
    public var part: Part {
        guard let start else { return .anytime }
        return start < 12 * 60 ? .morning : start < 17 * 60 + 45 ? .afternoon : .evening
    }
}

/// The routine's name, when it properly starts, and the order things are listed in.
public struct RoutineInfo: Codable, Hashable, Sendable {
    public var name: String
    /// Before this day the board is a light prologue.
    public var starts: Day?
    public var order: [String]
    public var goalOrder: [String]
    public init(name: String = "My routine", starts: Day? = nil, order: [String] = [], goalOrder: [String] = []) {
        self.name = name; self.starts = starts; self.order = order; self.goalOrder = goalOrder
    }
}

public struct RealReward: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var cost: Int
    public var size: Treat { Treat(cost: cost) }
    public init(id: String, title: String, size: Treat) { self.id = id; self.title = title; cost = size.cost }
}

// MARK: - Characters

public enum Build: String, Codable, CaseIterable, Sendable, Identifiable {
    case feminine, masculine, neutral
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
}
public enum HairStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case short, messy, long, bun, curly, ponytail, buzz, bald
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
}

/// Everything that decides how a villager is drawn.
public struct Look: Codable, Hashable, Sendable {
    public var build: Build
    public var skin: Int
    public var hair: HairStyle
    public var hairColor: Int
    public var top: String
    public var bottom: String
    public var hat: String
    public var extra: String
    public init(build: Build, skin: Int, hair: HairStyle, hairColor: Int,
                top: String, bottom: String, hat: String = "none", extra: String = "none") {
        self.build = build; self.skin = skin; self.hair = hair; self.hairColor = hairColor
        self.top = top; self.bottom = bottom; self.hat = hat; self.extra = extra
    }
    public static let defaultCoach = Look(build: .neutral, skin: 2, hair: .bun, hairColor: 5,
                                          top: "vest", bottom: "brown", hat: "none", extra: "scarf")
    public static let defaultPlayer = Look(build: .masculine, skin: 1, hair: .messy, hairColor: 1,
                                           top: "flannel", bottom: "denim")
}

/// Settings and customization. The newest copy wins when devices sync.
public struct Profile: Codable, Hashable, Sendable {
    public var playerName = ""
    public var coachName = "Bramble"
    public var coach = Look.defaultCoach
    public var player = Look.defaultPlayer
    /// Areas that earn half again as much XP.
    public var focus: [Area] = [.training, .study, .career, .home, .food]
    public var resetHour = 4
    public var decorations: [String] = []
    public var reminders = true
    public var health = false
    public var readableText = false
    public var onboarded = false
    /// Whether the coach has shown you around.
    public var toured = false
    public init() {}

    public init(from decoder: Decoder) throws {
        // Every field is optional in the file so older saves keep loading.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile()
        playerName = try c.decodeIfPresent(String.self, forKey: .playerName) ?? d.playerName
        coachName = try c.decodeIfPresent(String.self, forKey: .coachName) ?? d.coachName
        coach = try c.decodeIfPresent(Look.self, forKey: .coach) ?? d.coach
        player = try c.decodeIfPresent(Look.self, forKey: .player) ?? d.player
        focus = try c.decodeIfPresent([Area].self, forKey: .focus) ?? d.focus
        resetHour = try c.decodeIfPresent(Int.self, forKey: .resetHour) ?? d.resetHour
        decorations = try c.decodeIfPresent([String].self, forKey: .decorations) ?? d.decorations
        reminders = try c.decodeIfPresent(Bool.self, forKey: .reminders) ?? d.reminders
        health = try c.decodeIfPresent(Bool.self, forKey: .health) ?? d.health
        readableText = try c.decodeIfPresent(Bool.self, forKey: .readableText) ?? d.readableText
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? d.onboarded
        // Anyone settled in before there was a tour knows their way around.
        toured = try c.decodeIfPresent(Bool.self, forKey: .toured) ?? onboarded
    }
}
