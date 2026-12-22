import Foundation

/// The opening: high above the clouds, down through them, and home to the cottage.
/// Drawn the same way as everything else, so the last frame is the homestead itself.
public struct Descent: Sendable {
    public let look: HomesteadLook
    /// How much sky there is above the homestead.
    public static let climb = 430
    static let ground = 288, width = 192
    private let sky: PixelCanvas
    private let layers: [(art: PixelCanvas, y: Int, speed: Double, drift: Double)]

    public init(_ look: HomesteadLook) {
        self.look = look
        let light = look.light
        // From deep, high air down to exactly where the homestead's own sky begins.
        // (measured from the finished picture, because evening light tints it).
        let edge = Homestead(look).frame(0).px.prefix(Descent.width).map(PixelCanvas.unpack), n = edge.count
        let low = RGB(edge.reduce(0) { $0 + $1.0 } / n) << 16 | RGB(edge.reduce(0) { $0 + $1.1 } / n) << 8 | RGB(edge.reduce(0) { $0 + $1.2 } / n)
        let bright: RGB = switch light { case .day: 0x3E78B8; case .dawn: 0x4A4F8E; case .dusk: 0x3C3568; case .night: 0x0E1434 }
        // When the cottage has been let go, it's gray all the way up.
        let gray = [0, 0.3, 0.65, 0.85][look.wilt], high = mix(bright, light == .night ? 0x1A1D28 : 0x555D6E, gray)
        var c = PixelCanvas(Descent.width, Descent.climb), r = Dice(77)
        for y in 0..<Descent.climb {
            let f = Double(y) / Double(Descent.climb - 1) * 14, band = Int(f), part = f - Double(band)
            for x in 0..<Descent.width {
                // Ordered dithering between 14 bands of color.
                let order = Double([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y % 4) * 4 + x % 4]) / 16
                c.dot(x, y, mix(high, low, Double(min(14, band + (part > order ? 1 : 0))) / 14))
            }
        }
        if light != .day {
            for _ in 0..<(light == .night ? 150 : 60) {
                let x = r.int(Descent.width), y = r.int(light == .night ? 330 : 170), k = r.int(6)
                c.dot(x, y, k == 0 ? 0xFFF3CF : 0xB9C4EE); if k == 0 { c.dot(x + 1, y, 0x8E9ACB); c.dot(x - 1, y, 0x8E9ACB); c.dot(x, y + 1, 0x8E9ACB); c.dot(x, y - 1, 0x8E9ACB) }
            }
        }
        sky = c

        let fair: (RGB, RGB, RGB) = switch light {
        case .day: (0xFFFFFF, 0xE3EDF6, 0xB9CDE3); case .dawn: (0xFFF1E4, 0xF3C9C2, 0xC49DB8)
        case .dusk: (0xFFE2B8, 0xF0AC86, 0xB87C8C); case .night: (0xA9B6DE, 0x7787BC, 0x4C5A92)
        }
        let dull: (RGB, RGB, RGB) = light == .night ? (0x5A6072, 0x444A5C, 0x303546) : (0xB4B9C4, 0x969CAA, 0x747B8C)
        let p = (mix(fair.0, dull.0, gray), mix(fair.1, dull.1, gray), mix(fair.2, dull.2, gray))
        func bank(_ h: Int, _ seed: Int, _ puffs: Int, _ size: ClosedRange<Int>, solid: Int, haze: Double) -> PixelCanvas {
            var art = PixelCanvas(Descent.width + 64, h), r = Dice(seed)
            let q = (mix(p.0, low, haze), mix(p.1, low, haze), mix(p.2, low, haze))
            for i in 0..<puffs {
                let s = Double(size.lowerBound + r.int(size.upperBound - size.lowerBound + 1)), y = Double(size.upperBound + 4) + Double(i) / Double(puffs) * Double(h - size.upperBound * 2 - 8), x = Double(r.int(art.w))
                Descent.cloud(&art, x, y, s, q, &r)
            }
            if solid > 0 { for x in 0..<art.w { let top = h - solid + Int(5 * sin(Double(x) / 13) + 3 * sin(Double(x) / 5)); art.rect(x, top, 1, h - top, q.1); if (x + top) % 3 != 0 { art.dot(x, top, q.0) } } }
            return art
        }
        // Far to near. Nearer layers are bigger and rush past faster.
        layers = [(bank(190, 5, 16, 9...14, solid: 0, haze: 0.35), 40, 1.0, 1), (bank(210, 21, 20, 15...22, solid: 0, haze: 0.12), 110, 1.3, -1.6), (bank(240, 43, 13, 26...36, solid: 0, haze: 0), 225, 2.0, 2.4)]
    }

    static func cloud(_ art: inout PixelCanvas, _ x: Double, _ y: Double, _ s: Double, _ q: (RGB, RGB, RGB), _ r: inout Dice) {
        var c = PixelCanvas(Int(s * 3.6) + 4, Int(s * 1.9) + 4)
        let mx = Double(c.w) / 2, my = s * 1.12 + 1
        let parts = [(-0.95, 0.1, 0.5), (-0.4, -0.22, 0.66), (0.28, -0.32, 0.74), (0.92, 0.02, 0.54), (0, 0.12, 0.8)].map { ($0.0 + (r.unit() - 0.5) * 0.24, $0.1 + (r.unit() - 0.5) * 0.12, $0.2) }
        for (dx, dy, k) in parts { c.oval(mx + dx * s, my + dy * s + 2, k * s, k * s * 0.72, q.2) }
        for (dx, dy, k) in parts { c.oval(mx + dx * s, my + dy * s, k * s, k * s * 0.7, q.1) }
        for (dx, dy, k) in parts.dropLast() { c.oval(mx + dx * s - k * s * 0.12, my + dy * s - k * s * 0.18, k * s * 0.72, k * s * 0.44, q.0) }
        // A flat base, as clouds have, with its corners rounded off.
        let base = Int(my + s * 0.46)
        for i in 0..<c.w where c.has(i, base - 1) { c.dot(i, base - 1, q.2); c.dot(i, base - 2, q.2) }
        c.clear(0, base, c.w, c.h - base)
        art.blit(c, Int(x) - c.w / 2, Int(y) - c.h / 2)
    }

    /// Eases from a gentle drift into the fall and settles softly at the bottom.
    public static func ease(_ t: Double) -> Double {
        let x = min(1, max(0, t))
        if x < 0.42 { return x * x * x * 5.4478458 }
        let left: Double = (1 - x) / 0.58
        return 1 - left * left * left * 0.59638
    }
    /// Where the top of a view this tall comes to rest over the homestead: centered on the cottage.
    static func rest(_ h: Int) -> Int { climb + min(max(0, 122 - h / 2), max(0, ground - h)) }

    /// One frame. `fall` runs from 0 in the clouds to 1 at home, `home` is the homestead as it looks now.
    public func frame(fall: Double, tick: Double, width w: Int, height h: Int, home: PixelCanvas) -> PixelCanvas {
        let w = min(w, Descent.width), h = min(h, Descent.ground), cam = Int((Double(Descent.rest(h)) * Descent.ease(fall)).rounded()), left = (Descent.width - w) / 2
        var c = PixelCanvas(w, h)
        for y in 0..<h {
            let from = y + cam, src = from < Descent.climb ? sky : home, row = from < Descent.climb ? from : from - Descent.climb
            if row < src.h { for x in 0..<w { c.px[y * w + x] = src.px[row * src.w + x + left] } }
        }
        for l in layers {
            let y = l.y - Int(Double(cam) * l.speed)
            if y < h, y + l.art.h > 0 { c.blit(l.art, -32 - left + Int(l.drift * tick * 3) % 32, y) }
        }
        return c
    }
}
