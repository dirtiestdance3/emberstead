import SwiftUI

/// The shop as a set of counters. Pick one, and see what it sells a page at a time.
struct ShopView: View {
    enum Counter: Hashable, Identifiable {
        case slot(ShopItem.Slot), treats
        static let all: [Counter] = ShopItem.Slot.allCases.map { .slot($0) } + [.treats]
        var id: String { switch self { case .slot(let s): s.rawValue; case .treats: "treats" } }
        var title: String { switch self { case .slot(let s): s.title; case .treats: "Real treats" } }
        var icon: Icon { switch self { case .slot(.top): .shirt; case .slot(.bottom): .pants; case .slot(.hat): .hat; case .slot(.extra): .glasses; case .slot(.decoration): .tree; case .treats: .gift } }
    }
    @Environment(Game.self) private var game
    var wide: Bool
    @State private var at: Counter? = Demo.argument("-counter").flatMap { c in Counter.all.first { $0.id == c } }

    var body: some View {
        if wide {
            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 6) { ForEach(Counter.all) { c in row(c, on: c == (at ?? Counter.all[0])) } }.frame(width: 230)
                counter(at ?? Counter.all[0])
            }
        } else if let at {
            HStack(spacing: 10) {
                Button { self.at = nil } label: { Text("‹").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Back to the shop")
                IconView(at.icon, size: 28)
                Text(at.title).pixel(24, bold: true).accessibilityAddTraits(.isHeader)
            }
            counter(at)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Counter.all) { c in
                    Button { at = c } label: {
                        VStack(spacing: 8) {
                            IconView(c.icon, size: 56)
                            Text(c.title).pixel(20, bold: true)
                            Text(note(c)).pixel(15, Theme.soft).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, minHeight: 128).framed().contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                }
            }
        }
    }
    func row(_ c: Counter, on: Bool) -> some View {
        Button { at = c } label: {
            HStack(spacing: 10) {
                IconView(c.icon, size: 28)
                VStack(alignment: .leading, spacing: 0) { Text(c.title).pixel(18, bold: true, on ? Theme.cream : Theme.ink); Text(note(c)).pixel(14, on ? Theme.cream : Theme.soft) }
                Spacer(minLength: 0)
            }
            .padding(10).background { PixelRect().fill(on ? Theme.button : Theme.inset) }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    func note(_ c: Counter) -> String {
        switch c {
        case .treats: return "\(Shop.rewards(game.journal).filter { $0.cost <= game.state.coins }.count) within reach"
        case .slot(let s):
            let all = Shop.items.filter { $0.slot == s && $0.cost > 0 }
            return "\(all.filter { game.owns($0) }.count) of \(all.count) owned"
        }
    }
    @ViewBuilder func counter(_ c: Counter) -> some View {
        switch c {
        case .slot(let s): Shelf(slot: s, size: wide ? 6 : 4).id(s)
        case .treats: TreatCounter()
        }
    }
}

/// One counter's goods, a page at a time.
struct Shelf: View {
    @Environment(Game.self) private var game
    var slot: ShopItem.Slot
    var size: Int
    @State private var page = 0

    var body: some View {
        let all = Shop.items.filter { $0.slot == slot && $0.cost > 0 }, pages = max(1, (all.count + size - 1) / size), now = min(page, pages - 1)
        let shown = Array(all.dropFirst(now * size).prefix(size))
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: size == 6 ? 3 : 2), spacing: 12) { ForEach(shown) { i in card(i) } }
            if pages > 1 {
                HStack {
                    Button { page = now - 1 } label: { Text("‹").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).disabled(now == 0).accessibilityLabel("Previous page")
                    Spacer()
                    HStack(spacing: 6) { ForEach(0..<pages, id: \.self) { i in Rectangle().fill(i == now ? Theme.button : Theme.edge).frame(width: 14, height: 10) } }.accessibilityElement().accessibilityLabel("Page \(now + 1) of \(pages)")
                    Spacer()
                    Button { page = now + 1 } label: { Text("›").pixel(22, bold: true) }.buttonStyle(.pixelQuiet).disabled(now == pages - 1).accessibilityLabel("Next page")
                }
            }
            Text(slot == .decoration ? "Decorations go straight to the cottage." : "Clothes fit you and your coach. Tap your coach's picture above to put them on.").pixel(15, Theme.soft)
        }
    }
    func card(_ i: ShopItem) -> some View {
        let owned = game.owns(i), placed = game.profile.decorations.contains(i.value), short = i.cost - game.state.coins
        return VStack(spacing: 8) {
            ItemPreview(item: i).frame(height: 84)
            Text(i.name).pixel(17, bold: true).multilineTextAlignment(.center)
            if owned {
                if slot == .decoration { Button(placed ? "Put away" : "Place") { game.toggleDecoration(i) }.buttonStyle(.pixelQuiet) }
                else { Text("In your wardrobe").pixel(15, Theme.good).frame(minHeight: 44) }
            } else {
                CoinLabel(coins: i.cost)
                if short > 0 { Text("\(short) to go").pixel(15, Theme.soft).frame(minHeight: 44) } else { Button("Buy") { game.buy(i) }.buttonStyle(.pixel) }
            }
        }
        .frame(maxWidth: .infinity).framed()
    }
}

/// Real treats: small, medium or big. The size sets the price.
struct TreatCounter: View {
    @Environment(Game.self) private var game
    @State private var adding = false
    @State private var title = ""
    @State private var size = Treat.small
    @State private var confirm: RealReward?
    @State private var page = 0

    var body: some View {
        let all = Shop.rewards(game.journal), pages = max(1, (all.count + 4) / 5), now = min(page, pages - 1)
        VStack(alignment: .leading, spacing: 12) {
            Text("Things you give yourself in real life.").pixel(16, Theme.soft)
            ForEach(all.dropFirst(now * 5).prefix(5)) { r in
                HStack(spacing: 10) {
                    IconView(.gift, size: 28)
                    VStack(alignment: .leading, spacing: 2) { Text(r.title).pixel(18, bold: true).fixedSize(horizontal: false, vertical: true); HStack(spacing: 8) { CoinLabel(coins: r.cost, size: 16); Text(r.size.title).pixel(15, Theme.soft) } }
                    Spacer(minLength: 0)
                    Button("Claim") { confirm = r }.buttonStyle(.pixel).disabled(game.state.coins < r.cost)
                    Button { game.add(.reward(r, deleted: true), celebrate: false) } label: { Text("×").pixel(20, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Remove \(r.title)")
                }
                .framed()
            }
            if pages > 1 {
                HStack {
                    Button("Back") { page = now - 1 }.buttonStyle(.pixelQuiet).disabled(now == 0)
                    Spacer(); Text("\(now + 1) of \(pages)").pixel(15, Theme.soft); Spacer()
                    Button("More") { page = now + 1 }.buttonStyle(.pixelQuiet).disabled(now == pages - 1)
                }
            }
            if adding {
                VStack(alignment: .leading, spacing: 10) {
                    EditorField("What's the treat?") { TextField("Movie night", text: $title).textFieldStyle(.plain) }
                    PixelSegments(options: Treat.allCases.map { ($0, $0.title) }, selection: $size)
                    Text("\(size.cost) coins, \(size.note)").pixel(15, Theme.soft)
                    HStack {
                        Button("Add") {
                            game.add(.reward(RealReward(id: "real.\(UUID().uuidString.prefix(8))", title: title.trimmingCharacters(in: .whitespaces), size: size), deleted: false), celebrate: false)
                            title = ""; adding = false
                        }
                        .buttonStyle(.pixel).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                        Button("Cancel") { adding = false }.buttonStyle(.pixelQuiet)
                    }
                }
                .framed()
            } else { Button("Add a treat") { adding = true }.buttonStyle(.pixel) }
            let past = claimed
            if !past.isEmpty {
                SectionTitle("Claimed")
                ForEach(past.prefix(6), id: \.id) { p in HStack { Text(p.title).pixel(17); Spacer(); Text(p.day.short).pixel(15, Theme.soft) } }
            }
        }
        .confirmationDialog("Spend \(confirm?.cost ?? 0) coins on \(confirm?.title ?? "")?", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), titleVisibility: .visible) {
            Button("Yes, I earned it") { if let c = confirm { game.redeem(c) }; confirm = nil }
        }
    }
    var claimed: [(id: String, at: Int64, title: String, day: Day)] {
        game.journal.entries.values.compactMap { e -> (id: String, at: Int64, title: String, day: Day)? in
            if case .redeem(let t, _, let d) = e.kind { return (e.id, e.at, t, d) } else { return nil }
        }.sorted { $0.at > $1.at }
    }
}
