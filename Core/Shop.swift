import Foundation

public struct ShopItem: Identifiable, Hashable, Sendable {
    public enum Slot: String, CaseIterable, Sendable, Identifiable {
        case top, bottom, hat, extra, decoration
        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .top: "Tops"
            case .bottom: "Bottoms"
            case .hat: "Hats"
            case .extra: "Accessories"
            case .decoration: "Homestead"
            }
        }
    }
    public var id: String
    public var name: String
    public var slot: Slot
    /// 0 means everyone starts with it.
    public var cost: Int
    /// The value stored in a `Look`, or the decoration name.
    public var value: String { String(id.split(separator: ".")[1]) }
}

public enum Shop {
    public static let items: [ShopItem] = [
        .init(id: "top.flannel", name: "Red flannel", slot: .top, cost: 0),
        .init(id: "top.vest", name: "Moss vest", slot: .top, cost: 0),
        .init(id: "top.tee", name: "Plain tee", slot: .top, cost: 0),
        .init(id: "top.dress", name: "Meadow dress", slot: .top, cost: 0),
        .init(id: "top.hoodie", name: "Plum hoodie", slot: .top, cost: 80),
        .init(id: "top.track", name: "Track jacket", slot: .top, cost: 120),
        .init(id: "top.parka", name: "Snow parka", slot: .top, cost: 180),
        .init(id: "top.ranger", name: "Ranger coat", slot: .top, cost: 260),
        .init(id: "bottom.denim", name: "Denim", slot: .bottom, cost: 0),
        .init(id: "bottom.brown", name: "Work trousers", slot: .bottom, cost: 0),
        .init(id: "bottom.black", name: "Black joggers", slot: .bottom, cost: 0),
        .init(id: "bottom.shorts", name: "Running shorts", slot: .bottom, cost: 60),
        .init(id: "bottom.plaid", name: "Plaid trousers", slot: .bottom, cost: 90),
        .init(id: "hat.straw", name: "Straw hat", slot: .hat, cost: 50),
        .init(id: "hat.beanie", name: "Wool beanie", slot: .hat, cost: 50),
        .init(id: "hat.headband", name: "Runner's headband", slot: .hat, cost: 70),
        .init(id: "hat.cap", name: "Trail cap", slot: .hat, cost: 90),
        .init(id: "hat.flower", name: "Flower crown", slot: .hat, cost: 110),
        .init(id: "hat.wizard", name: "Stargazer hat", slot: .hat, cost: 220),
        .init(id: "hat.crown", name: "Finisher's crown", slot: .hat, cost: 600),
        .init(id: "extra.scarf", name: "Knit scarf", slot: .extra, cost: 0),
        .init(id: "extra.glasses", name: "Round glasses", slot: .extra, cost: 0),
        .init(id: "extra.beard", name: "Beard", slot: .extra, cost: 0),
        .init(id: "extra.headphones", name: "Headphones", slot: .extra, cost: 90),
        .init(id: "extra.backpack", name: "Hiking pack", slot: .extra, cost: 120),
        .init(id: "extra.medal", name: "Medal", slot: .extra, cost: 200),
        .init(id: "extra.cape", name: "Hero's cape", slot: .extra, cost: 350),
        .init(id: "decoration.lanterns", name: "Path lanterns", slot: .decoration, cost: 80),
        .init(id: "decoration.scarecrow", name: "Scarecrow", slot: .decoration, cost: 100),
        .init(id: "decoration.bench", name: "Pond bench", slot: .decoration, cost: 120),
        .init(id: "decoration.beehive", name: "Beehives", slot: .decoration, cost: 160),
        .init(id: "decoration.cat", name: "Porch cat", slot: .decoration, cost: 240),
        .init(id: "decoration.lights", name: "Cabin string lights", slot: .decoration, cost: 280),
        .init(id: "decoration.telescope", name: "Telescope", slot: .decoration, cost: 400),
    ]
    public static func item(_ id: String) -> ShopItem? { items.first { $0.id == id } }

    /// Real treats, sized by you. These are only starting suggestions.
    public static let starterRewards = [
        RealReward(id: "real.gaming", title: "Extra hour of gaming", size: .small),
        RealReward(id: "real.takeout", title: "Takeout night", size: .medium),
        RealReward(id: "real.sleepin", title: "Slow Saturday, no chores", size: .medium),
        RealReward(id: "real.game", title: "Buy a new game", size: .big),
    ]
    public static func rewards(_ journal: Journal) -> [RealReward] {
        var map = Dictionary(uniqueKeysWithValues: starterRewards.map { ($0.id, $0) })
        for e in journal.entries.values {
            if case .reward(let r, let deleted) = e.kind { map[r.id] = deleted ? nil : r }
        }
        // Prices from before treats had sizes settle on the nearest one.
        return map.values.map { RealReward(id: $0.id, title: $0.title, size: $0.size) }.sorted { ($0.cost, $0.id) < ($1.cost, $1.id) }
    }
}
