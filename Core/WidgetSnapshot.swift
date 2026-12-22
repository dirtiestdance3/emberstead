import Foundation

/// The little the widget needs, handed over through the shared app group.
public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public var day: Day
    public var streak: Int
    public var level: Int
    public var done: Int
    public var total: Int
    /// Titles and start minutes of what's left today.
    public var next: [Item]
    public var coach: Look
    public var coachName: String
    public var cabin: Int
    public var growth: [String: Int]
    public var decorations: [String]

    public struct Item: Codable, Hashable, Sendable { public var title: String; public var start: Int?; public var area: Area }

    public init(_ e: Engine, _ g: GameState, minute: Int) {
        let s = g.todaySummary
        day = g.today; streak = g.streak; level = g.level.number; done = s.doneCount; total = s.quests.count
        // Widgets can be seen by anyone, so personal quests show only their area.
        next = s.quests.filter { !$0.done }.map {
            Item(title: ["appointment", "call"].contains($0.block.tag) ? $0.block.area.title : $0.block.title, start: $0.block.start, area: $0.block.area)
        }
        coach = g.profile.coach; coachName = g.profile.coachName; cabin = g.cabin
        growth = Dictionary(uniqueKeysWithValues: Area.earning.map { ($0.rawValue, g.growth($0)) })
        decorations = g.profile.decorations
    }
    public func look(minute: Int) -> HomesteadLook {
        var l = HomesteadLook(season: Season(day), light: Light(minute: minute, season: Season(day)))
        l.cabin = cabin; l.streak = streak; l.decorations = Set(decorations)
        for (k, v) in growth { if let a = Area(rawValue: k) { l.growth[a] = v } }
        return l
    }

    static var file: URL? {
        #if canImport(Darwin)
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget.json")
        #else
        return nil
        #endif
    }
    public func write() { if let f = Self.file, let d = try? JSONEncoder().encode(self) { try? d.write(to: f, options: .atomic) } }
    public static func read() -> WidgetSnapshot? { file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) } }
}
