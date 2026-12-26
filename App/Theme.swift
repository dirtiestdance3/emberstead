import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
    }
    /// A color that follows light and dark mode.
    init(_ light: UInt32, dark: UInt32) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(Color(hex: dark)) : NSColor(Color(hex: light)) })
        #else
        self.init(hex: light)
        #endif
    }
}

/// Parchment by day, lamp-lit plum by night.
enum Theme {
    static let paper = Color(0xF6E2C0, dark: 0x2A212D)
    static let card = Color(0xFFF5DF, dark: 0x3A2E3D)
    static let inset = Color(0xEFD3A6, dark: 0x4C3B4B)
    static let frame = Color(0x8A4B2A, dark: 0x966A4C)
    static let edge = Color(0xD9A66C, dark: 0x5E4757)
    static let ink = Color(0x43261D, dark: 0xF8E9D2)
    static let soft = Color(0x7A5743, dark: 0xCDB39C)
    static let accent = Color(0xC94A22, dark: 0xF58A52)
    static let button = Color(0xD9552F, dark: 0xC9502B)
    static let good = Color(0x3F7A38, dark: 0x8BCB6E)
    static let leaf = Color(0x5B9C48, dark: 0x5B9C48)
    static let gold = Color(0xF2B33D, dark: 0xF2B33D)
    static let night = Color(0x4A3550, dark: 0x1F1824)
    static let cream = Color(hex: 0xFFF5DF)

    @MainActor static var readable = false

    /// The pixel font (Jersey, drawn a little narrow, hence the scale), or the system's rounded one when "Easy-read text" is on.
    @MainActor static func font(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        readable ? .system(size: size - 1, weight: bold ? .bold : .medium, design: .rounded)
                 : .custom(bold ? "Jersey20-Regular" : "Jersey10-Regular", size: size * 1.28, relativeTo: style)
    }
    static func color(_ a: Area) -> Color {
        switch a {
        case .training: Color(hex: 0xD9552F)
        case .study: Color(hex: 0x4D86B8)
        case .career: Color(hex: 0x9A6A3E)
        case .home: Color(hex: 0xE0A030)
        case .food: Color(hex: 0x5B9C48)
        case .rest: Color(hex: 0x7A5C9E)
        case .social: Color(hex: 0xD0607A)
        case .play, .work: Color(hex: 0x8D8290)
        }
    }
}

extension View {
    @MainActor func pixel(_ size: CGFloat = 16, bold: Bool = false, _ color: Color = Theme.ink) -> some View {
        font(Theme.font(size, bold: bold)).foregroundStyle(color)
    }
}

/// A rectangle whose corners step in like chunky pixels.
struct PixelRect: InsettableShape {
    var step: CGFloat = 3
    var inset: CGFloat = 0
    func inset(by amount: CGFloat) -> PixelRect { PixelRect(step: step, inset: inset + amount) }
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset), s = min(step, r.width / 5, r.height / 5)
        var p = Path()
        p.addRect(CGRect(x: r.minX + 2 * s, y: r.minY, width: max(0, r.width - 4 * s), height: r.height))
        p.addRect(CGRect(x: r.minX + s, y: r.minY + s, width: s, height: max(0, r.height - 2 * s)))
        p.addRect(CGRect(x: r.maxX - 2 * s, y: r.minY + s, width: s, height: max(0, r.height - 2 * s)))
        p.addRect(CGRect(x: r.minX, y: r.minY + 2 * s, width: s, height: max(0, r.height - 4 * s)))
        p.addRect(CGRect(x: r.maxX - s, y: r.minY + 2 * s, width: s, height: max(0, r.height - 4 * s)))
        return p
    }
}

/// The wooden frame around most things.
struct Framed: ViewModifier {
    var fill: Color = Theme.card
    var border: Color = Theme.frame
    var padding: CGFloat = 12
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                ZStack {
                    PixelRect().fill(border)
                    PixelRect(inset: 3).fill(Theme.edge)
                    PixelRect(inset: 5).fill(fill)
                }
            }
    }
}
extension View {
    func framed(_ fill: Color = Theme.card, border: Color = Theme.frame, padding: CGFloat = 12) -> some View {
        modifier(Framed(fill: fill, border: border, padding: padding))
    }
}

/// A chunky button that sinks when pressed.
struct PixelButton: ButtonStyle {
    var fill: Color = Theme.button
    var text: Color = Theme.cream
    var full = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .font(Theme.font(17, bold: true))
            .foregroundStyle(text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: full ? .infinity : nil, minHeight: 44)
            .background {
                ZStack {
                    PixelRect().fill(Color(hex: 0x43261D))
                    PixelRect(inset: 3).fill(fill)
                    VStack { Spacer(); Rectangle().fill(.black.opacity(down ? 0 : 0.22)).frame(height: 4).padding(.horizontal, 6).padding(.bottom, 3) }
                }
            }
            .offset(y: down ? 2 : 0)
            .opacity(enabled ? 1 : 0.5)
            .contentShape(Rectangle())
    }
}
extension ButtonStyle where Self == PixelButton {
    static var pixel: PixelButton { PixelButton() }
    static var pixelQuiet: PixelButton { PixelButton(fill: Theme.inset, text: Theme.ink) }
}

/// Shows pixel art scaled up with hard edges.
struct PixelImage: View {
    var canvas: PixelCanvas
    var label: String?
    init(_ canvas: PixelCanvas, label: String? = nil) { self.canvas = canvas; self.label = label }
    var body: some View {
        picture.interpolation(.none).resizable().aspectRatio(CGFloat(canvas.w) / CGFloat(canvas.h), contentMode: .fit)
            .accessibilityHidden(label == nil).accessibilityLabel(label ?? "")
    }
    var picture: Image {
        #if canImport(CoreGraphics)
        let data = canvas.px.withUnsafeBufferPointer { Data(buffer: $0) }
        if let provider = CGDataProvider(data: data as CFData),
           let image = CGImage(width: canvas.w, height: canvas.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: canvas.w * 4,
                               space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) {
            return Image(decorative: image, scale: 1)
        }
        #endif
        return Image(systemName: "square")
    }
}

@MainActor enum Sprites {
    private static var icons: [Icon: PixelCanvas] = [:]
    static func icon(_ i: Icon) -> PixelCanvas {
        if let c = icons[i] { return c }
        let c = i.draw(); icons[i] = c; return c
    }
}
struct IconView: View {
    var icon: Icon
    var size: CGFloat = 28
    init(_ icon: Icon, size: CGFloat = 28) { self.icon = icon; self.size = size }
    var body: some View { PixelImage(Sprites.icon(icon)).frame(width: size, height: size) }
}

/// A segmented progress bar.
struct PixelBar: View {
    var value: Double
    var fill: Color = Theme.leaf
    var height: CGFloat = 14
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                PixelRect(step: 2).fill(Color(hex: 0x43261D))
                PixelRect(step: 1, inset: 2).fill(Theme.inset)
                Rectangle().fill(fill).frame(width: max(0, (geo.size.width - 6) * min(1, max(0, value)))).padding(3)
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.3)).frame(height: 2).padding(.horizontal, 3).padding(.top, 3) }
            }
        }
        .frame(height: height)
        .accessibilityElement().accessibilityLabel("Progress").accessibilityValue("\(Int(min(1, max(0, value)) * 100)) percent")
    }
}

struct CoinLabel: View {
    var coins: Int
    var size: CGFloat = 17
    var body: some View {
        HStack(spacing: 4) { IconView(.coin, size: size + 3); Text("\(coins)").pixel(size, bold: true).monospacedDigit().contentTransition(.numericText()).animation(.snappy.delay(0.5), value: coins) }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(coins) coins")
    }
}

/// A row of choices where one is lit, as in a pill switch.
struct PixelSegments<T: Hashable>: View {
    var options: [(T, String)]
    @Binding var selection: T
    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { value, name in
                let on = value == selection
                Button { selection = value } label: {
                    Text(name).pixel(16, bold: on, on ? Theme.cream : Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background { if on { PixelRect().fill(Theme.button) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .framed(Theme.inset, padding: 6)
    }
}

struct SectionTitle: View {
    var text: String
    var note: String = ""
    init(_ text: String, note: String = "") { self.text = text; self.note = note }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).pixel(20, bold: true).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if !note.isEmpty { Text(note).pixel(15, Theme.soft) }
        }
    }
}

/// The page background and scroll container every screen shares.
struct Page<Content: View>: View {
    var maxWidth: CGFloat = 720
    @ViewBuilder var content: Content
    @Environment(Stage.self) private var stage: Stage?
    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) { content }
                    .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 28)
                    .frame(maxWidth: maxWidth)
                    .frame(maxWidth: .infinity)
            }
            .background(Theme.paper)
            .scrollDismissesKeyboard(.interactively)
            // During the tour, bring what the coach is talking about into view.
            .task(id: stage?.walk?.at) {
                guard let s = stage?.walk?.stop.spot else { return }
                try? await Task.sleep(for: .seconds(0.05))
                withAnimation(.easeInOut(duration: 0.3)) { scroll.scrollTo(s, anchor: UnitPoint(x: 0.5, y: 0.2)) }
            }
        }
    }
}
