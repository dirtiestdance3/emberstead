import SwiftUI

struct HomesteadView: View {
    enum Place: String { case home, shop, book }
    @Environment(Game.self) private var game
    var wide: Bool
    @State private var place: Place = Demo.argument("-view").flatMap(Place.init(rawValue:)) ?? .home

    var body: some View {
        Page(maxWidth: wide ? 980 : 720) {
            HStack {
                PixelSegments(options: [(.home, "Home"), (.shop, "Shop"), (.book, "Book")], selection: $place).spot(.shop)
                CoinLabel(coins: game.state.coins, size: 20)
            }
            switch place {
            case .home:
                if wide {
                    HStack(alignment: .top, spacing: 18) {
                        CottageScene().framed(padding: 5).spot(.places).frame(maxWidth: 480)
                        VStack(spacing: 14) { EnergyRow().spot(.energy); HealthStrip(); growth }
                    }
                } else { EnergyRow().spot(.energy); CottageScene().framed(padding: 5).spot(.places); HealthStrip(); growth }
            case .shop: ShopView(wide: wide)
            case .book: BookView()
            }
        }
    }

    var growth: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("What's growing")
            ForEach([(Area.training, "The field"), (.study, "The Signal Tower"), (.food, "The coop"), (.home, "The yard"), (.career, "The gate"), (.rest, "Sky and pond"), (.social, "The picnic spot")], id: \.0) { a, name in
                let xp = game.state.areaXP[a] ?? 0, level = game.state.growth(a), goals = GameState.stages(a), low = level == 0 ? 0 : goals[level - 1]
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        IconView(Icon(a), size: 22); Text(name).pixel(17, bold: true); Text(a.title).pixel(15, Theme.soft); Spacer(minLength: 4)
                        Text(level == 5 ? "Fully grown" : "\(xp) / \(goals[level]) XP").pixel(15, Theme.soft)
                    }
                    PixelBar(value: level == 5 ? 1 : Double(xp - low) / Double(goals[level] - low), fill: Theme.color(a), height: 12)
                }
            }
            let up = GameState.cabinLevels
            Text(["The cabin goes up at level \(up[0]).", "A bigger cabin comes at level \(up[1]).", "Stone walls come at level \(up[2]).", "The cabin is as grand as it gets."][game.state.cabin]).pixel(16, Theme.soft)
        }
        .framed()
    }
}

struct ItemPreview: View {
    @Environment(Game.self) private var game
    var item: ShopItem
    var body: some View {
        if item.slot == .decoration { PixelImage(DecorationArt.draw(item.value)) }
        else { PixelImage(Villager.draw(game.profile.player.wearing(item))) }
    }
}
extension Look {
    func wearing(_ i: ShopItem) -> Look {
        var l = self
        switch i.slot {
        case .top: l.top = i.value
        case .bottom: l.bottom = i.value
        case .hat: l.hat = i.value
        case .extra: l.extra = i.value
        case .decoration: break
        }
        return l
    }
}
