import Foundation

/// How well the homestead is doing, from 0 to 100. Good days build it up and missed ones
/// wear it down. Levels and coins are never touched, so everything lost here grows back.
public enum Vigor {
    /// What one day does to it. `done` counts finished quests, `chores` things done around the cottage.
    static func change(_ status: DayStatus, done: Int, chores: Int) -> Int {
        let effort = min(10, done * 2) + min(10, chores * 3)
        switch status {
        case .kept: return 20 + effort
        case .missed: return min(-10, effort - 35)
        case .rested, .pending: return effort
        case .before, .future: return 0
        }
    }
    /// 0 bright, 1 drooping, 2 fading, 3 cold.
    public static func gloom(_ health: Int) -> Int { health >= 70 ? 0 : health >= 45 ? 1 : health >= 20 ? 2 : 3 }
    public static func word(_ gloom: Int) -> String { ["Thriving", "Drooping", "Fading", "Gone cold"][min(3, max(0, gloom))] }
}

/// Something you can grow, catch or gather.
public struct Find: Identifiable, Hashable, Sendable {
    public enum Rarity: Int, Sendable { case common, uncommon, rare; public var title: String { ["Common", "Uncommon", "Rare"][rawValue] } }
    public var id: String
    public var name: String
    public var coins: Int
    public var rarity: Rarity
    /// Crops: how many days of watering it takes, and the level that brings the seeds.
    public var waters = 0
    public var level = 1
    /// Fish: when it's about. Nil means all year.
    public var season: Season?
    public var isCrop: Bool { id.hasPrefix("crop.") }
    public var isFish: Bool { id.hasPrefix("fish.") }
}

/// Life at the cottage. Finished quests give energy, and energy is spent on tending things.
public enum Cottage {
    public static let finds: [Find] = [
        .init(id: "crop.radish", name: "Radish", coins: 6, rarity: .common, waters: 2),
        .init(id: "crop.lettuce", name: "Lettuce", coins: 6, rarity: .common, waters: 2),
        .init(id: "crop.carrot", name: "Carrot", coins: 10, rarity: .common, waters: 3),
        .init(id: "crop.strawberry", name: "Strawberry", coins: 15, rarity: .uncommon, waters: 4, level: 3),
        .init(id: "crop.sunflower", name: "Sunflower", coins: 16, rarity: .uncommon, waters: 4, level: 6),
        .init(id: "crop.blueberry", name: "Blueberry", coins: 20, rarity: .uncommon, waters: 5, level: 10),
        .init(id: "crop.pumpkin", name: "Pumpkin", coins: 24, rarity: .uncommon, waters: 5, level: 15),
        .init(id: "crop.starfruit", name: "Starfruit", coins: 40, rarity: .rare, waters: 7, level: 25),
        .init(id: "fish.minnow", name: "Minnow", coins: 2, rarity: .common),
        .init(id: "fish.bluegill", name: "Bluegill", coins: 3, rarity: .common),
        .init(id: "fish.carp", name: "Mirror carp", coins: 5, rarity: .uncommon),
        .init(id: "fish.trout", name: "Rainbow trout", coins: 7, rarity: .uncommon, season: .spring),
        .init(id: "fish.bass", name: "Lake bass", coins: 7, rarity: .uncommon, season: .summer),
        .init(id: "fish.salmon", name: "Red salmon", coins: 7, rarity: .uncommon, season: .autumn),
        .init(id: "fish.perch", name: "Ice perch", coins: 7, rarity: .uncommon, season: .winter),
        .init(id: "fish.koi", name: "Golden koi", coins: 15, rarity: .rare),
        .init(id: "fish.moon", name: "Moonfish", coins: 18, rarity: .rare),
        .init(id: "egg.brown", name: "Brown egg", coins: 3, rarity: .common),
        .init(id: "egg.blue", name: "Blue egg", coins: 6, rarity: .uncommon),
        .init(id: "egg.gold", name: "Golden egg", coins: 20, rarity: .rare),
    ]
    public static func find(_ id: String) -> Find? { finds.first { $0.id == id } }
    public static let crops = finds.filter(\.isCrop)
    public static let plotCount = 4, castsADay = 3, wishCoins = 30
    /// Everyone wakes up with a little, and every finished quest adds one.
    static let morningEnergy = 2, mostEnergy = 12

    public struct Plot: Hashable, Sendable {
        /// Tells this planting apart from the ones before and after it in the same spot.
        public var key: String
        public var crop: Find
        public var waters = 0
        public var wateredToday = false
        public var ready: Bool { waters >= crop.waters }
        /// 0 seed, 1 sprout, 2 leafy, 3 ready.
        public var stage: Int { ready ? 3 : waters == 0 ? 0 : waters * 2 >= crop.waters ? 2 : 1 }
    }
    /// Something the coach would like this week.
    public struct Wish: Hashable, Sendable {
        public var id: String
        public var find: Find
        public var need: Int
        public var have: Int
        public var granted: Bool
    }
    public struct State: Hashable, Sendable {
        public var energy = 0
        public var plots: [Plot?] = Array(repeating: nil, count: Cottage.plotCount)
        public var fed = false
        public var stoked = false
        public var weeds = 0
        public var casts = 0
        /// How many of each thing have been found.
        public var book: [String: Int] = [:]
        public var wish: Wish?
        /// Anything worth doing right now, for the little markers on the picture.
        public func wants(_ p: Place) -> Bool {
            switch p {
            case .garden: plots.contains { $0 == nil || $0!.ready } || energy > 0 && plots.contains { !($0?.wateredToday ?? true) }
            case .coop: energy > 0 && !fed
            case .pond: energy > 0 && casts < Cottage.castsADay
            case .yard: energy > 0 && (!stoked || weeds > 0)
            case .coach: wish.map { !$0.granted && $0.have >= $0.need } ?? false
            }
        }
    }

    /// Where to tap on the picture, in its own pixels.
    public enum Place: String, CaseIterable, Sendable, Identifiable {
        case garden, coop, pond, yard, coach
        public var id: String { rawValue }
        public var title: String { switch self { case .garden: "Your patch"; case .coop: "The coop"; case .pond: "The pond"; case .yard: "The yard"; case .coach: "Your coach" } }
        public var area: (x: Int, y: Int, w: Int, h: Int) {
            switch self { case .garden: (6, 238, 78, 32); case .coop: (140, 138, 50, 48); case .pond: (112, 196, 76, 52); case .yard: (54, 164, 40, 26); case .coach: (79, 128, 28, 36) }
        }
    }

    public enum Act: Hashable, Sendable { case plant(plot: Int, crop: String), water(plot: Int), harvest(plot: Int), feed, stoke, weed, cast(quality: Int), wish }

    // MARK: Reading the journal

    static func chores(_ journal: Journal) -> [Day: Int] {
        var out: [Day: Int] = [:]
        for e in journal.entries.values {
            if case .tend(let d, let act, _, _) = e.kind, ["water", "feed", "stoke", "weed"].contains(act.prefix { $0 != "|" }) { out[d, default: 0] += 1 }
        }
        return out
    }

    /// `dawnGloom` is how gloomy it was before anything was done today.
    static func state(_ journal: Journal, today: Day, questsDone: Int, dawnGloom: Int, level: Int) -> State {
        var s = State(), used = 0, pulled = 0, watered: [String: Set<Day>] = [:], gone = Set<String>(), week: [String: Int] = [:], granted = Set<String>()
        for e in journal.entries.values {
            guard case .tend(let d, let act, let find, _) = e.kind else { continue }
            let part = act.split(separator: "|").map(String.init), key = part.count > 1 ? part[1] : ""
            if let find { s.book[find, default: 0] += 1; if d >= today.weekStart { week[find, default: 0] += 1 } }
            switch part[0] {
            case "water": watered[key, default: []].insert(d); if d == today { used += 1 }
            case "harvest": gone.insert(key)
            case "wish": granted.insert(key)
            case "feed": if d == today { s.fed = true; used += 1 }
            case "stoke": if d == today { s.stoked = true; used += 1 }
            case "weed": if d == today { pulled += 1; used += 1 }
            case "cast": if d == today { s.casts += 1; used += 1 }
            default: break
            }
        }
        for e in journal.entries.values {
            guard case .plant(let i, let crop, _, let key) = e.kind, s.plots.indices.contains(i), !gone.contains(key), let c = find(crop) else { continue }
            s.plots[i] = Plot(key: key, crop: c, waters: watered[key]?.count ?? 0, wateredToday: watered[key]?.contains(today) ?? false)
        }
        s.energy = max(0, min(mostEnergy, morningEnergy + questsDone) - used)
        s.weeds = max(0, dawnGloom * 2 - pulled)
        let id = "\(today.weekStart.n)", season = Season(today)
        let options = crops.filter { $0.level <= level && $0.waters <= 4 } + finds.filter { $0.isFish && $0.rarity == .common || $0.season == season }
        var r = Dice(today.weekStart.n)
        let pick = options[r.int(options.count)]
        s.wish = Wish(id: id, find: pick, need: pick.rarity == .common ? 2 : 1, have: week[pick.id] ?? 0, granted: granted.contains(id))
        return s
    }

    // MARK: Doing things

    /// What the journal should record, or nil if it can't be done right now.
    public static func perform(_ act: Act, _ g: GameState, key: String = String(UUID().uuidString.prefix(8))) -> Entry.Kind? {
        let c = g.cottage, day = g.today, energetic = c.energy > 0
        func plot(_ i: Int) -> Plot? { c.plots.indices.contains(i) ? c.plots[i] : nil }
        func got(_ act: String, _ f: Find?) -> Entry.Kind { .tend(day: day, act: act, find: f?.id, coins: f?.coins ?? 0) }
        var r = Dice(day.n * 37 + c.casts * 11 + 5)
        switch act {
        case .plant(let i, let crop):
            guard c.plots.indices.contains(i), c.plots[i] == nil, let f = find(crop), f.isCrop, f.level <= g.level.number else { return nil }
            return .plant(plot: i, crop: crop, day: day, key: key)
        case .water(let i):
            guard energetic, let p = plot(i), !p.ready, !p.wateredToday else { return nil }
            return got("water|\(p.key)", nil)
        case .harvest(let i):
            // Nothing comes out of tired ground.
            guard let p = plot(i), p.ready, g.gloom < 2 else { return nil }
            return got("harvest|\(p.key)", p.crop)
        case .feed:
            guard energetic, !c.fed else { return nil }
            let k = r.int(20)
            return got("feed", find(k == 0 ? "egg.gold" : k < 5 ? "egg.blue" : "egg.brown"))
        case .stoke: return energetic && !c.stoked ? got("stoke", nil) : nil
        case .weed: return energetic && c.weeds > 0 ? got("weed|\(c.weeds)", nil) : nil
        case .cast(let quality):
            guard energetic, c.casts < castsADay else { return nil }
            let season = Season(day), fish = finds.filter { $0.isFish && ($0.season == nil || $0.season == season) }
            func some(_ rarity: Find.Rarity) -> Find { let l = fish.filter { $0.rarity == rarity }; return l[r.int(l.count)] }
            let f: Find? = quality <= 0 ? nil : quality == 1 ? some(r.int(4) == 0 ? .uncommon : .common) : some(r.int(4) == 0 ? .rare : .uncommon)
            return got("cast|\(c.casts)", f)
        case .wish:
            guard let w = c.wish, !w.granted, w.have >= w.need else { return nil }
            return .tend(day: day, act: "wish|\(w.id)", find: nil, coins: wishCoins)
        }
    }
}

/// The walk round the app after your first goal, told by the coach.
public enum Tour {
    /// The parts of the screen it points at.
    public enum Spot: String, CaseIterable, Sendable { case cottage, stats, health, streak, quests, add, calendar, goals, practice, energy, places, shop, coach }
    public struct Stop: Hashable, Sendable {
        /// Nil shows the coach alone, in the middle.
        public var spot: Spot?
        public var tab: String
        public var title: String
        public var text: String
    }
    public static let gift = (xp: 20, coins: 25)

    public static func stops(player: String, goal: String) -> [Stop] {
        let name = player.isEmpty ? "friend" : player
        return [
            .init(spot: nil, tab: "today", title: "Your first goal!", text: "\"\(goal)\" is on the map, \(name). Let me show you around. It takes a minute."),
            .init(spot: .cottage, tab: "today", title: "Home", text: "This is your cottage. It does well when you do, and what I say here changes with how your day is going."),
            .init(spot: .stats, tab: "today", title: "Your numbers", text: "Your level, your streak and your coins. Every quest you finish adds to them. The note turns the music on or off."),
            .init(spot: .streak, tab: "today", title: "The fire", text: "Do a little of what the day asks for and the fire stays lit. Sick or travelling? Tap Rest day to spend a token."),
            .init(spot: .quests, tab: "today", title: "The quest board", text: "Tap the box when something's done. Tap its name for details, a shorter version, or to change it."),
            .init(spot: .add, tab: "today", title: "Add anything", text: "Tap the plus and say it your way, like \"gym mon wed fri at 5:30\". I'll work out the rest."),
            .init(spot: .health, tab: "today", title: "The cottage's health", text: "Miss days and the crops wilt, the color drains and the fire dies down. Keep working on your goals and it all comes back."),
            .init(spot: .calendar, tab: "calendar", title: "Calendar", text: "See your plan by day, week, month or year. Use the arrows to move, and tap a day to open it."),
            .init(spot: .goals, tab: "trails", title: "Trails", text: "Every goal is a trail. Tap one to walk along it, log how far you've come, or edit it."),
            .init(spot: .practice, tab: "trails", title: "Look ahead", text: "Tap here to play the days forward on a copy and see how your goals turn out. Nothing real changes."),
            .init(spot: .energy, tab: "homestead", title: "Energy", text: "Each quest you finish gives you one energy to spend around the cottage."),
            .init(spot: .places, tab: "homestead", title: "Tap around", text: "Tap the patch to plant and water, the pond to fish, the coop to feed the hens, or the yard to stoke the fire. Tap me for a wish."),
            .init(spot: .shop, tab: "homestead", title: "Shop and book", text: "Spend coins on clothes, decorations or real treats. The book keeps everything you've grown and caught."),
            .init(spot: .coach, tab: "coach", title: "You and me", text: "Dress us up, check your progress, and change reminders, music and your routine under Settings."),
            .init(spot: nil, tab: "today", title: "That's the lot", text: "Here's \(gift.coins) coins to start you off. Pick the easiest quest on the board, and I'll see you by the fire."),
        ]
    }
}

/// Small pictures of everything in the book.
public enum FindArt {
    public static func draw(_ id: String, hidden: Bool = false) -> PixelCanvas {
        var c = PixelCanvas(20, 20)
        func fish(_ body: RGB, _ belly: RGB, _ fin: RGB, long: Bool = false) {
            let rx = long ? 7.0 : 6.0, ry = long ? 3.4 : 4.4
            for j in 0..<7 { c.rect(1 + abs(j - 3) / 2, 7 + j, 4 - abs(j - 3) / 2, 1, fin) }
            c.rect(8, 4, 5, 3, fin); c.oval(11, 10, rx, ry, body); c.oval(11, 12, rx - 1.5, ry - 2.4, belly)
            c.rect(9, 10, 2, 2, fin); c.dot(15, 9, 0x2A1A20); c.dot(15, 8, 0xFFFFFF)
        }
        func leaves(_ x: Int, _ y: Int) { c.rect(x - 3, y - 2, 3, 3, 0x5B9C48); c.rect(x + 1, y - 2, 3, 3, 0x5B9C48); c.rect(x - 1, y - 4, 3, 4, 0x7DBB5C) }
        switch id {
        case "crop.radish": c.oval(10, 12, 4.4, 4.2, 0xD8405F); c.oval(8.6, 10.6, 1.6, 1.4, 0xF08AA0); c.rect(10, 16, 1, 3, 0xF7E9EC); leaves(10, 7)
        case "crop.lettuce": c.oval(10, 11, 6.6, 5.6, 0x5B9C48); c.oval(10, 11, 4.6, 4.2, 0x8CCB62); c.oval(10, 11, 2.4, 2.4, 0xCFEBA0); for (x, y) in [(5, 8), (14, 8), (6, 14), (13, 14)] { c.rect(x, y, 2, 1, 0xCFEBA0) }
        case "crop.carrot": for j in 0..<10 { c.rect(7 + j / 3, 8 + j, max(1, 7 - j * 2 / 3), 1, j % 4 == 2 ? 0xC9621E : 0xEE8430) }; leaves(10, 7)
        case "crop.strawberry": for j in 0..<9 { let h = [5, 6, 6, 6, 5, 4, 3, 2, 1][j]; c.rect(10 - h, 8 + j, h * 2, 1, 0xE03A40) }; for (x, y) in [(7, 10), (11, 10), (9, 12), (12, 13), (8, 14)] { c.dot(x, y, 0xFFE58A) }; leaves(10, 8)
        case "crop.sunflower": for (x, y) in [(10, 3), (10, 14), (4, 8), (15, 8), (6, 4), (14, 4), (6, 12), (14, 12)] { c.oval(Double(x), Double(y), 2.6, 2.6, 0xF5BE35) }; c.oval(10, 8.4, 4.4, 4.4, 0x7A4B30); c.rect(8, 7, 2, 1, 0x9A6038); c.rect(10, 15, 1, 4, 0x4F8A3C)
        case "crop.blueberry": for (x, y) in [(6.0, 11.0), (12.0, 10.0), (9.0, 14.0)] { c.oval(x, y, 3.6, 3.6, 0x4A63B8); c.oval(x - 1, y - 1.2, 1.2, 1, 0x8FA6EA); c.dot(Int(x), Int(y) - 3, 0x2C3A7A) }; leaves(10, 6)
        case "crop.pumpkin": c.oval(10, 12, 7, 5.4, 0xE8792B); for x in [6, 10, 14] { c.rect(x, 8, 1, 8, 0xC25A1E) }; c.rect(7, 8, 2, 2, 0xFFB057); c.rect(9, 4, 2, 4, 0x5B8A3A)
        case "crop.starfruit": for j in 0..<13 { let h = [1, 1, 2, 2, 7, 6, 5, 4, 5, 5, 6, 5, 2][j]; if j >= 10 { c.rect(10 - h, 3 + j, 3, 1, 0xF2D13B); c.rect(7 + h, 3 + j, 3, 1, 0xF2D13B) } else { c.rect(10 - h, 3 + j, h * 2, 1, 0xF2D13B) } }; c.rect(9, 7, 2, 4, 0xFFF3A0)
        case "fish.minnow": fish(0x9FB4C4, 0xE6EEF2, 0x6F8798, long: true)
        case "fish.bluegill": fish(0x4F86B8, 0xF2C46A, 0x355F8C)
        case "fish.carp": fish(0xB08A4A, 0xE8D3A0, 0x7F5F30)
        case "fish.trout": fish(0x7FA889, 0xF0A9A0, 0x56805F, long: true); for x in [8, 11, 13] { c.dot(x, 8, 0x3A5A42) }
        case "fish.bass": fish(0x5E8A4A, 0xDCE8B8, 0x40662F)
        case "fish.salmon": fish(0xD9604A, 0xF6C0A4, 0xA8402F, long: true)
        case "fish.perch": fish(0xA9D4E8, 0xF2FAFD, 0x5F9CC0); c.rect(9, 7, 1, 5, 0x5F9CC0); c.rect(12, 7, 1, 5, 0x5F9CC0)
        case "fish.koi": fish(0xF2B33D, 0xFFF1C4, 0xE07A2C); c.rect(8, 7, 3, 2, 0xE2523A)
        case "fish.moon": fish(0x6A5AA8, 0xD8CCF6, 0x463A80); c.oval(11, 9, 1.6, 1.6, 0xFFF3B8)
        case "egg.blue": egg(&c, 0x9CCBE0, 0xD6EEF6, 0x74A6C0)
        case "egg.gold": egg(&c, 0xF2B33D, 0xFFE9A0, 0xC98A22)
        default: egg(&c, 0xC98D58, 0xE8BC90, 0xA66B40)
        }
        c.outline(Villager.ink)
        if hidden { for i in c.px.indices where c.px[i] != 0 { c.px[i] = PixelCanvas.pack(0xB08C6A) } }
        return c
    }
    private static func egg(_ c: inout PixelCanvas, _ a: RGB, _ hi: RGB, _ lo: RGB) {
        c.oval(10, 11.5, 5, 5.4, a); c.oval(10, 9.4, 4, 4.8, a); c.oval(8.4, 8, 1.6, 2, hi); c.rect(7, 15, 7, 1, lo)
    }
}
