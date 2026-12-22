import SwiftUI

/// Where the coach is on the walk round the app.
struct Walk: Equatable {
    var stops: [Tour.Stop]
    var at = 0
    /// The goal that set it off, so Trails can point at it.
    var goal: String?
    var stop: Tour.Stop { stops[at] }
    var isLast: Bool { at == stops.count - 1 }
}

/// Collects where things are on screen, so the tour can point at them.
struct SpotKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { a, _ in a } }
}
extension View {
    /// Marks something the tour points at. The id lets the page scroll to it.
    func spot(_ s: Tour.Spot) -> some View { anchorPreference(key: SpotKey.self, value: .bounds) { [s.rawValue: $0] }.id(s) }
    @ViewBuilder func spot(_ s: Tour.Spot, if yes: Bool) -> some View { if yes { spot(s) } else { self } }
    func tabSpot(_ t: Tab) -> some View { anchorPreference(key: SpotKey.self, value: .bounds) { ["tab." + t.rawValue: $0] } }
}

/// Everything but one rectangle.
struct Spotlight: Shape {
    var hole: CGRect
    var animatableData: CGRect.AnimatableData { get { hole.animatableData } set { hole.animatableData = newValue } }
    func path(in rect: CGRect) -> Path {
        var p = Path(rect.insetBy(dx: -400, dy: -400))
        if hole.width > 0 { p.addRect(hole) }
        return p
    }
}

/// The screen dimmed around one thing, a hand pointing at it, and the coach explaining.
struct TourView: View {
    @Environment(Game.self) private var game
    @Environment(\.accessibilityReduceMotion) private var still
    var walk: Walk
    /// What to point at, in this view's space.
    var target: CGRect?
    /// The tab the page belongs to.
    var tab: CGRect?
    var size: CGSize
    var move: (Int) -> Void
    var end: (Bool) -> Void
    @State private var height: CGFloat = 220

    var body: some View {
        let hole = target.map { $0.insetBy(dx: -6, dy: -6).intersection(CGRect(origin: .zero, size: size)) }.flatMap { $0.isNull || $0.height < 8 ? nil : $0 }
        let below = hole.map { size.height - $0.maxY >= $0.minY } ?? true
        ZStack(alignment: .topLeading) {
            Spotlight(hole: hole ?? CGRect(x: size.width / 2, y: size.height / 2, width: 0, height: 0))
                .fill(Color.black.opacity(0.66), style: FillStyle(eoFill: true))
                .contentShape(Rectangle())
                .onTapGesture { p in if hole?.contains(p) ?? false { next() } }
            if let tab, walk.stop.spot != nil { ring(tab.insetBy(dx: 2, dy: 1), Theme.cream) }
            if let hole {
                ring(hole, Theme.gold)
                hand(hole, below)
            }
            bubble
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                .frame(width: wide)
                .offset(x: min(max((hole?.midX ?? size.width / 2) - wide / 2, 14), size.width - wide - 14), y: top(hole, below))
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .animation(still ? nil : .easeInOut(duration: 0.35), value: walk.at)
        .animation(still ? nil : .easeInOut(duration: 0.25), value: target)
        .accessibilityAddTraits(.isModal)
    }
    var wide: CGFloat { min(440, size.width - 28) }
    /// Beside what's being pointed at, and always fully on screen.
    func top(_ hole: CGRect?, _ below: Bool) -> CGFloat {
        guard let hole else { return max(12, (size.height - height) / 2) }
        return below ? min(hole.maxY + 54, size.height - height - 12) : max(12, hole.minY - 54 - height)
    }
    func ring(_ r: CGRect, _ color: Color) -> some View {
        Rectangle().strokeBorder(color, lineWidth: 4).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY).allowsHitTesting(false).accessibilityHidden(true)
    }
    func hand(_ r: CGRect, _ below: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { t in
            let bob = still ? 0 : 4 * sin(t.date.timeIntervalSinceReferenceDate * 6)
            IconView(.point, size: 54).rotationEffect(.degrees(below ? 180 : 0))
                .offset(x: min(max(r.midX - 27, 6), size.width - 60), y: below ? min(r.maxY - 2, size.height - 60) + bob : max(r.minY - 52, 2) + bob)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    var bubble: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                TimelineView(.periodic(from: .now, by: 0.4)) { t in
                    let f = still ? 0 : Int(t.date.timeIntervalSinceReferenceDate / 0.4)
                    PixelImage(Villager.draw(game.profile.coach, frame: f, cheer: walk.stop.spot == nil && f % 2 == 0).cropped(0, 0, 26, 24)).frame(width: 60)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(game.profile.coachName).pixel(14, bold: true, Theme.accent)
                    Text(walk.stop.title).pixel(20, bold: true)
                    Text(walk.stop.text).pixel(17).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                if !walk.isLast { Button("Skip tour") { end(false) }.buttonStyle(.plain).pixel(15, Theme.soft).frame(minHeight: 44) }
                Spacer(minLength: 0)
                Text("\(walk.at + 1) of \(walk.stops.count)").pixel(14, Theme.soft)
                if walk.at > 0 { Button { move(-1) } label: { Text("‹").pixel(20, bold: true) }.buttonStyle(.pixelQuiet).accessibilityLabel("Back") }
                Button(walk.at == 0 ? "Show me" : walk.isLast ? "Thanks!" : "Next") { next() }.buttonStyle(.pixel).keyboardShortcut(.defaultAction)
            }
        }
        .framed(padding: 12)
    }
    func next() { if walk.isLast { end(true) } else { move(1) } }
}
