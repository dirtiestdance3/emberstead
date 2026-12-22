import SwiftUI

struct HomesteadView: View {
    enum Page2: Hashable { case home, shop, rewards }
    @Environment(Game.self) private var game
    var wide: Bool
    @State private var page: Page2 = Demo.argument("-view") == "shop" ? .shop : .home
    @State private var newReward = false
    @State private var rewardTitle = ""
    @State private var rewardCost = 200
    @State private var confirm: RealReward?

    var body: some View {
        Page(maxWidth: wide ? 980 : 720) {
            HStack {
                PixelSegments(options: [(.home, "Home"), (.shop, "Shop"), (.rewards, "Rewards")], selection: $page)
                CoinLabel(coins: game.state.coins, size: 20)
            }
            switch page {
            case .home:
                if wide { HStack(alignment: .top, spacing: 18) { SceneView().framed(padding: 5).frame(maxWidth: 480); growth } }
                else { SceneView().framed(padding: 5); growth }
            case .shop: shop
            case .rewards: rewards
            }
        }
        .confirmationDialog("Spend \(confirm?.cost ?? 0) coins on \(confirm?.title ?? "")?", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), titleVisibility: .visible) {
            Button("Yes, I earned it") { if let c = confirm { game.redeem(c) }; confirm = nil }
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
            if game.state.wilt > 0 { Text("Some crops are drooping. One minimum day perks them up.").pixel(16, Theme.accent) }
        }
        .framed()
    }

    @ViewBuilder var shop: some View {
        ForEach(ShopItem.Slot.allCases) { slot in
            let items = Shop.items.filter { $0.slot == slot && $0.cost > 0 }
            SectionTitle(slot.title)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                ForEach(items) { i in
                    let owned = game.owns(i), placed = game.profile.decorations.contains(i.value)
                    VStack(spacing: 8) {
                        ItemPreview(item: i).frame(height: 84)
                        Text(i.name).pixel(17, bold: true).multilineTextAlignment(.center)
                        if !owned { CoinLabel(coins: i.cost) }
                        if owned && slot == .decoration { Button(placed ? "Put away" : "Place") { toggle(i) }.buttonStyle(.pixelQuiet) }
                        else if owned { Text("In your wardrobe").pixel(15, Theme.good).frame(minHeight: 44) }
                        else { Button("Buy") { game.buy(i) }.buttonStyle(.pixel).disabled(game.state.coins < i.cost) }
                    }
                    .frame(maxWidth: .infinity).framed()
                }
            }
        }
        Text("Clothes work for you and your coach. Put them on from the Coach page.").pixel(16, Theme.soft)
    }
    func toggle(_ i: ShopItem) {
        game.update { p in if p.decorations.contains(i.value) { p.decorations.removeAll { $0 == i.value } } else { p.decorations.append(i.value) } }
    }

    @ViewBuilder var rewards: some View {
        Text("Real treats, priced by you. A full weekday earns roughly 60 coins.").pixel(17, Theme.soft)
        ForEach(Shop.rewards(game.journal)) { r in
            HStack(spacing: 10) {
                IconView(.gift, size: 30)
                VStack(alignment: .leading, spacing: 2) { Text(r.title).pixel(18, bold: true).fixedSize(horizontal: false, vertical: true); CoinLabel(coins: r.cost, size: 16) }
                Spacer(minLength: 0)
                Button("Claim") { confirm = r }.buttonStyle(.pixel).disabled(game.state.coins < r.cost)
                Button { game.add(.reward(r, deleted: true), celebrate: false) } label: { Text("×").pixel(20, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Remove \(r.title)")
            }
            .framed()
        }
        if newReward {
            VStack(alignment: .leading, spacing: 10) {
                TextField("What's the treat?", text: $rewardTitle).textFieldStyle(.plain).font(Theme.font(17)).padding(10).background { PixelRect().fill(Theme.paper) }
                Stepper(value: $rewardCost, in: 20...5000, step: 20) { CoinLabel(coins: rewardCost) }
                HStack {
                    Button("Add") {
                        game.add(.reward(RealReward(id: "real.\(UUID().uuidString.prefix(8))", title: rewardTitle, cost: rewardCost), deleted: false), celebrate: false)
                        rewardTitle = ""; newReward = false
                    }.buttonStyle(.pixel).disabled(rewardTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Cancel") { newReward = false }.buttonStyle(.pixelQuiet)
                }
            }
            .framed()
        } else { Button("Add a reward") { newReward = true }.buttonStyle(.pixel) }
        let past = game.journal.entries.values.compactMap { e -> (id: String, at: Int64, title: String, day: Day)? in
            if case .redeem(let t, _, let d) = e.kind { return (e.id, e.at, t, d) } else { return nil }
        }.sorted { $0.at > $1.at }
        if !past.isEmpty {
            SectionTitle("Claimed")
            ForEach(past.prefix(12), id: \.id) { p in HStack { Text(p.title).pixel(17); Spacer(); Text(p.day.short).pixel(15, Theme.soft) } }
        }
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
