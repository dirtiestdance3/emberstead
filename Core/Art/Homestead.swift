import Foundation

/// What the homestead looks like right now. Two equal values always draw the same picture.
public struct HomesteadLook: Hashable, Sendable {
    public var season: Season
    public var light: Light
    public var cabin = 0
    public var growth: [Area: Int] = [:]
    /// 0 bright, 1 drooping, 2 fading, 3 cold.
    public var wilt = 0
    public var streak = 0
    /// Your own patch at the bottom of the field.
    public struct Plot: Hashable, Sendable { public var crop: String, stage: Int, wet: Bool; public init(crop: String, stage: Int, wet: Bool) { self.crop = crop; self.stage = stage; self.wet = wet } }
    public var plots: [Plot?] = Array(repeating: nil, count: Cottage.plotCount)
    public var decorations: Set<String> = []
    /// The icons of goals you've reached, as statues. Oldest first.
    public var monuments: [String] = []
    /// Lights the newest statue at night.
    public var spotlight = false
    public init(season: Season, light: Light) { self.season = season; self.light = light }
    public init(_ g: GameState, minute: Int) {
        season = Season(g.today); light = Light(minute: minute, season: season)
        cabin = g.cabin; wilt = g.gloom; streak = g.streak
        plots = g.cottage.plots.map { p in p.map { Plot(crop: $0.crop.id, stage: $0.stage, wet: $0.wateredToday) } }
        for a in Area.earning { growth[a] = g.growth(a) }
        monuments = g.monuments.suffix(Homestead.monumentPlaces).map(\.trail.face.rawValue)
        decorations = Set(g.profile.decorations)
    }
    func level(_ a: Area) -> Int { growth[a] ?? 0 }
}

/// Paints the homestead: a still base, then a few moving things on top each frame.
public struct Homestead: Sendable {
    public static let width = 192, height = 288
    /// The part shown as a banner.
    public static let banner = (x: 0, y: 66, w: 192, h: 112)

    public let look: HomesteadLook
    let base: PixelCanvas
    /// Light sources: position, radius.
    let glows: [(Int, Int, Int)]

    struct Leaves { let dark: RGB, mid: RGB, light: RGB, top: RGB }

    public init(_ look: HomesteadLook) {
        self.look = look
        var p = Painter(look)
        p.paint()
        // In a cold cottage nobody has lit the lamps. Only the coals are left.
        glows = look.wilt == 3 ? p.glows.suffix(0) + [(73, 172, 9)] : p.glows
        if look.wilt > 0 { Homestead.drain(&p.c, look.wilt) }
        base = p.c
    }

    /// Lets the color run out: paler, darker and bluer with each step down.
    static func drain(_ c: inout PixelCanvas, _ gloom: Int) {
        let keep = [256, 178, 96, 30][gloom], light = [256, 244, 212, 176][gloom], cold = [0, 14, 38, 58][gloom]
        for i in c.px.indices where c.px[i] >> 24 != 0 {
            let (r, g, b) = PixelCanvas.unpack(c.px[i]), gray = (r * 77 + g * 150 + b * 29) / 256
            func ch(_ v: Int, _ to: Int) -> Int { let s = (gray * (256 - keep) + v * keep) / 256 * light / 256; return (s * (256 - cold) + to * cold) / 256 }
            c.px[i] = PixelCanvas.pack(ch(r, 74), ch(g, 84), ch(b, 108))
        }
    }

    /// `t` counts animation steps, about four a second.
    public func frame(_ t: Int, player: Look? = nil, coach: Look? = nil, cheer: Bool = false) -> PixelCanvas {
        var c = base
        let s = look
        // Chimney or campfire smoke
        let smoke = s.cabin == 0 ? (72, 160) : s.cabin == 1 ? (117, 92) : (119, 80)
        for k in 0..<4 where s.wilt < 3 {
            let age = (t + k * 4) % 16
            let x = smoke.0 + (age / 3) + (k % 2), y = smoke.1 - age * 2
            let r = 1 + age / 5
            c.rect(x, y, r + 1, r, mix(0xE9E4E0, 0xB9B4BC, Double(age) / 16))
        }
        // Campfire: taller with a longer streak, embers when things have slipped
        let flame = s.wilt >= 2 ? 1 : min(5, 2 + s.streak / 5)
        if s.wilt == 3 {
            // Coals and a thread of smoke
            for (k, x) in [70, 73, 76].enumerated() where (t / 2 + k) % 3 != 0 { c.dot(x, 174 - k % 2, 0xC2502E) }
            for k in 0..<10 { let y = 171 - k * 3 - t % 3; c.dot(73 + (k + t / 3) % 3 - 1, y, mix(0x8A8D98, 0x5E6270, Double(k) / 10)) }
        } else { for i in -2...2 {
            let top = max(1, flame + (t + i * 3) % 3 - abs(i))
            for j in 0..<top { c.dot(73 + i, 174 - j, j == 0 ? 0xFFE58A : j < top - 1 ? 0xF6A13A : 0xE0562E) }
        } }
        // Water shimmer
        let icy = s.season == .winter
        for k in 0..<7 {
            let x = 124 + (k * 17) % 46, y = 205 + (k * 11) % 30
            if Painter.inPond(x, y, inset: 5), Painter.inPond(x + 5, y, inset: 5) {
                let o = (t / 2 + k) % 4
                c.rect(x + o, y, 4, 1, icy ? 0xDDF1F5 : 0x8FC4E2)
            }
        }
        // Chickens
        if s.level(.food) >= 1, s.wilt < 3 {
            for k in 0..<min(4, s.level(.food) + 1) {
                let step = (t / 6 + k * 5) % 12
                let x = 150 + (k * 9) % 26 + (step < 6 ? step : 12 - step), y = 168 + (k * 5) % 11
                Painter.chicken(&c, x, y, pecking: (t / 2 + k) % 5 == 0, flip: step >= 6, brown: k % 2 == 1)
            }
        }
        if s.decorations.contains("cat") { Painter.cat(&c, 118, 146, tail: t / 3 % 2) }
        // Crows move in when nobody's about.
        if s.wilt >= 2 {
            for (k, p) in [(22, 208), (58, 222), (166, 176), (120, 108), (40, 196)].prefix(s.wilt == 3 ? 5 : 3).enumerated() {
                let hop = (t / 5 + k * 4) % 9 == 0
                Painter.crow(&c, p.0 + (t / 9 + k) % 3 * 2, p.1 - (hop ? 2 : 0), pecking: (t / 3 + k * 2) % 6 < 2, flip: k % 2 == 1)
            }
        }
        if let coach { c.blit(Villager.draw(coach, frame: t / 2, cheer: cheer && t / 2 % 2 == 0, blink: t % 17 == 0), 80, 130) }
        if let player { c.blit(Villager.draw(player, frame: t / 2 + 1, cheer: cheer && t / 2 % 2 == 1, blink: t % 19 == 7), 48, 133) }

        tint(&c, t)

        // Weather and drifting things, drawn after the light so they stay bright
        if s.wilt >= 2, s.season != .winter {
            // Rain in place of petals, leaves and fireflies
            for k in 0..<(s.wilt == 3 ? 90 : 55) { let y = (k * k * 37 + k * 71 + t * (11 + k % 4)) % 288, x = (k * k * 23 + k * 47 + 9_600_000 - t * 3) % 192; c.dot(x, y, 0x9FB0C8); c.dot(x, y + 1, 0x8598B4); c.dot(x - 1, y + 2, 0x8598B4) }
            return c
        }
        switch s.season {
        case .winter:
            for k in 0..<(70 + s.wilt * 25) { let sp = 1 + k % 2; c.dot((k * 53 + (t * sp) / 3 + (t / 4 + k) % 3) % 192, (k * 37 + t * sp) % 288, s.light == .night ? 0xB9C6E8 : 0xFFFFFF) }
        case .autumn:
            for k in 0..<16 { let x = (k * 41 + t) % 192, y = (k * 67 + t * 2) % 288; c.rect(x, y, 2, 1, [0xD9552F, 0xF2B33D, 0xA8412F][k % 3]) }
        case .spring:
            for k in 0..<16 { c.rect((k * 47 + t) % 192, (k * 59 + t) % 288, 1 + k % 2, 1, k % 3 == 0 ? 0xFFFFFF : 0xF6B8C8) }
        case .summer:
            if s.light == .night || s.light == .dusk {
                for k in 0..<18 where (t / 3 + k) % 4 != 0 { c.dot((k * 43 + (t / 5) % 7) % 192, 130 + (k * 31 + t / 6 % 5) % 150, 0xE8F58A) }
            }
        }
        return c
    }

    /// Colors the whole scene for the time of day and lets lamps push the dark back in rings.
    func tint(_ c: inout PixelCanvas, _ t: Int) {
        let (r, g, b): (Int, Int, Int)
        switch look.light {
        case .day: return
        case .dawn: (r, g, b) = (262, 226, 216)
        case .dusk: (r, g, b) = (260, 218, 200)
        case .night: (r, g, b) = (96, 112, 176)
        }
        let night = look.light == .night
        let flicker = t % 3 == 0 ? 1 : 0
        for y in 0..<c.h {
            for x in 0..<c.w {
                let i = y * c.w + x
                let (pr, pg, pb) = PixelCanvas.unpack(c.px[i])
                var lit = 0
                if night {
                    for (gx, gy, gr) in glows {
                        let dx = x - gx, dy = (y - gy) * 5 / 4
                        let d = dx * dx + dy * dy, rr = gr + flicker
                        if d < rr * rr / 6 { lit = 3; break } else if d < rr * rr / 2 { lit = max(lit, 2) } else if d < rr * rr { lit = max(lit, 1) }
                    }
                }
                let k = lit
                c.px[i] = PixelCanvas.pack(pr * (r + (268 - r) * k / 3) / 256, pg * (g + (232 - g) * k / 3) / 256, pb * (b + (170 - b) * k / 3) / 256)
            }
        }
        if night {
            for (gx, gy, _) in glows { c.dot(gx, gy, 0xFFF3B8) }
        }
    }
}

struct Painter {
    var c = PixelCanvas(Homestead.width, Homestead.height)
    let s: HomesteadLook
    var glows: [(Int, Int, Int)] = []
    let horizon = 104

    init(_ s: HomesteadLook) { self.s = s }

    var ground: (RGB, RGB, RGB) {
        switch s.season {
        case .winter: (0xE6EDF4, 0xC9D7E6, 0xF8FBFD)
        case .autumn: (0xD08A45, 0xB4703A, 0xE3A65A)
        case .spring: (0x86B85A, 0x6A9C4B, 0xA5D070)
        case .summer: (0x6FA84B, 0x568B40, 0x8FC25D)
        }
    }
    var dirt: (RGB, RGB, RGB) { s.season == .winter ? (0xC9B8A6, 0xAE9A8A, 0xE2D8CC) : (0xE0B071, 0xC48F53, 0xF0C88A) }

    mutating func paint() {
        sky(); hills(); farTrees(); land()
        tower(); statues(back: true); cabin(); coop(); field(); pond(); gate(); yard(); trees(); statues(back: false); decorations()
    }

    /// Statues behind the cabin go up before it, the rest after everything else.
    mutating func statues(back: Bool) {
        for (i, m) in s.monuments.enumerated() {
            let p = Homestead.monumentSpot(i); guard (p.y < 150) == back else { continue }
            c.oval(Double(p.x), Double(p.y) + 1, 10, 2.5, ground.1); c.blit(Homestead.monument(m), p.x - 9, p.y - 25)
            if s.spotlight, i == s.monuments.count - 1 { glows.append((p.x, p.y - 12, 34)) }
        }
    }

    // MARK: Backdrop

    /// Sky colors from the top down to the horizon.
    static func sky(_ s: HomesteadLook) -> [RGB] {
        switch (s.light, s.season) {
        case (.night, _): [0x2A3566, 0x35457A, 0x46598F, 0x5E70A2]
        case (.dawn, _): [0x9FB6D8, 0xE8C6C4, 0xF9D3A6, 0xFCE3B0]
        case (.dusk, _): [0x9C7FA8, 0xE79A7C, 0xF8B765, 0xFCD989]
        case (.day, .winter): [0x9CC3E0, 0xB4D3E8, 0xCFE4F0, 0xE6F1F5]
        case (.day, .autumn): [0x8FC0DC, 0xB5D6DE, 0xE3E3C8, 0xF9E2AE]
        default: [0x6FB4E3, 0x8FC8EA, 0xB4DDF0, 0xDCF0F2]
        }
    }
    mutating func sky() {
        let stops = Painter.sky(s).map { mix($0, s.light == .night ? 0x232838 : 0x8C93A2, [0, 0.2, 0.62, 0.8][s.wilt]) }
        for y in 0..<horizon {
            let f = Double(y) / Double(horizon) * Double(stops.count - 1)
            for x in 0..<c.w {
                // Ordered dither between bands keeps the old-console feel
                let d = [0.0, 0.5, 0.75, 0.25][(x & 1) + (y & 1) * 2] * 0.5
                let q = (f * 5 + d).rounded(.down) / 5
                let i = min(stops.count - 2, Int(q)); c.dot(x, y, mix(stops[i], stops[i + 1], min(1, q - Double(i))))
            }
        }
        if s.wilt >= 2 {
            // Low cloud from side to side: no sun, no stars.
            let a: RGB = s.light == .night ? 0x343A4E : 0x9AA0AE, b: RGB = s.light == .night ? 0x282D3E : 0x7C8292
            for (cx, cy, k) in [(18, 12, 1.7), (66, 20, 1.5), (118, 10, 1.9), (170, 22, 1.6), (40, 40, 1.1), (146, 46, 1.2), (94, 44, 0.9)] {
                c.oval(Double(cx), Double(cy) + 4, 19 * k, 6 * k, b); c.oval(Double(cx), Double(cy), 18 * k, 5.4 * k, a); c.oval(Double(cx) - 7 * k, Double(cy) - 4 * k, 8 * k, 5 * k, a); c.oval(Double(cx) + 6 * k, Double(cy) - 5 * k, 9 * k, 6 * k, a)
            }
        } else if s.light == .night {
            var r = Dice(7)
            for _ in 0..<(40 + 8 * s.level(.rest)) { let x = r.int(192), y = r.int(82); c.dot(x, y, r.int(4) == 0 ? 0xFFF3B8 : 0xC9D3F2) }
            c.oval(152, 66, 7, 7, 0xF7EFCB); c.oval(155, 64, 6, 6, mix(0x35457A, 0x46598F, 0.4))
        } else {
            let (x, y): (Double, Double) = s.light == .dawn ? (146, 90) : s.light == .dusk ? (46, 90) : (152, 30)
            c.oval(x, y, 10, 10, 0xFFEBB0); c.oval(x, y, 8, 8, 0xFFF7D6)
            for (cx, cy, k) in [(30, 24, 1.1), (108, 38, 0.8), (168, 70, 0.9), (62, 66, 0.7)] {
                let w: RGB = s.light == .day ? 0xFFFFFF : 0xFFEBD2, d: RGB = s.light == .day ? 0xD9E8F2 : 0xF2C9B0
                c.oval(Double(cx), Double(cy) + 2, 15 * k, 4 * k, d); c.oval(Double(cx), Double(cy), 14 * k, 3.6 * k, w)
                c.oval(Double(cx) - 5 * k, Double(cy) - 3 * k, 6 * k, 4 * k, w); c.oval(Double(cx) + 4 * k, Double(cy) - 4 * k, 6.5 * k, 5 * k, w)
            }
        }
    }
    mutating func hills() {
        let winter = s.season == .winter
        let far: (RGB, RGB, RGB) = winter ? (0xA9BCD6, 0x8FA5C4, 0xF3F7FB) : s.season == .autumn ? (0xD9A07A, 0xBF8468, 0xEBC19A) : (0x8FB3B8, 0x769CA6, 0xB4D0CC)
        for (px, ph, hw) in [(28, 34, 46), (84, 26, 40), (136, 38, 50), (186, 28, 40)] {
            for y in 0..<ph {
                let half = hw * y / ph
                let wob = (y * 7 % 5) - 2
                for x in (px - half - max(0, wob / 2))...(px + half + max(0, wob / 2)) {
                    let lit = x < px - (y % 6) / 2
                    let snow = winter && y < ph / 2 + (x * 5 % 7) - 3
                    c.dot(x, horizon - ph + y, snow ? (lit ? far.2 : 0xD3E0EE) : lit ? far.0 : far.1)
                }
            }
        }
    }
    mutating func farTrees() {
        var r = Dice(31)
        for i in 0..<34 {
            let x = i * 6 + r.int(4) - 4, y = horizon - 2 + r.int(6), h = 14 + r.int(8)
            let tone = 0.35 + r.unit() * 0.2
            if s.season == .winter || i % 4 == 0 { pine(x, y, h, haze: tone) }
            else { let l = leaves(r.int(5)); let rad = Double(h) / 2.4
                c.oval(Double(x), Double(y) - rad, rad, rad, mix(l.mid, 0xF6D9AE, tone * 0.6)); c.oval(Double(x) - 1, Double(y) - rad - 1, rad * 0.6, rad * 0.55, mix(l.light, 0xF6D9AE, tone * 0.6)) }
        }
    }
    mutating func land() {
        var r = Dice(5)
        c.rect(0, horizon, 192, 288 - horizon, ground.0)
        for _ in 0..<900 {
            let x = r.int(192), y = horizon + r.int(288 - horizon)
            let k = r.int(5)
            if k == 0 { c.dot(x, y, ground.2) } else if k < 3 { c.rect(x, y, 2, 1, ground.1) } else { c.dot(x, y, ground.1); c.dot(x + 1, y - 1, ground.1) }
        }
        // Seasonal bits on the ground
        for _ in 0..<150 {
            let x = r.int(192), y = horizon + 6 + r.int(180)
            switch s.season {
            case .autumn: c.rect(x, y, 2, 1, [0xB5402A, 0xF2B33D, 0x86355A, 0xE8792B][r.int(4)]); c.dot(x + r.int(2), y - 1, 0xC65A2C)
            case .spring where r.int(2) == 0: let f: RGB = [0xFFFFFF, 0xF6B8C8, 0xFFE58A][r.int(3)]; c.dot(x, y - 1, f); c.dot(x - 1, y, f); c.dot(x + 1, y, f); c.dot(x, y, 0xF2A23D)
            case .summer: c.dot(x, y, ground.2); c.dot(x, y - 1, ground.2); c.dot(x + 2, y, ground.2); if r.int(4) == 0 { c.dot(x + 1, y - 2, 0xFFE58A) }
            case .winter where r.int(3) == 0: c.rect(x, y, 4, 1, 0xFFFFFF); c.rect(x + 1, y + 1, 4, 1, 0xBCCDE0)
            default: break
            }
        }
        // A path from the porch down to the gate
        for y in 150..<288 {
            let mid = 98 + Int(10 * sin(Double(y) / 21)), half = 9 + (y - 150) / 22
            for x in (mid - half)...(mid + half) {
                let edge = x == mid - half || x == mid + half
                if edge && (x + y) % 3 == 0 { continue }
                c.dot(x, y, edge ? dirt.1 : (x * 7 + y * 13) % 29 == 0 ? dirt.1 : (x * 11 + y * 5) % 37 == 0 ? dirt.2 : dirt.0)
            }
        }
        c.oval(74, 160, 34, 13, dirt.1); c.oval(74, 159, 33, 12, dirt.0)
        for _ in 0..<26 { c.dot(44 + r.int(60), 150 + r.int(18), dirt.1) }
    }

    // MARK: Trees

    func leaves(_ i: Int) -> Homestead.Leaves {
        let l = fresh(i), f = [0, 0.15, 0.6, 0.8][s.wilt], dry: RGB = 0x8A6E46
        return s.season == .winter ? l : .init(dark: mix(l.dark, 0x5A4632, f), mid: mix(l.mid, dry, f), light: mix(l.light, dry, f), top: mix(l.top, 0xA88A5C, f))
    }
    private func fresh(_ i: Int) -> Homestead.Leaves {
        switch s.season {
        case .winter: .init(dark: 0x2F5A55, mid: 0x447769, light: 0x5F947E, top: 0xF4F9FC)
        case .autumn: [.init(dark: 0xA63F26, mid: 0xD9662B, light: 0xF08F3A, top: 0xFFC05C), .init(dark: 0xB56A1E, mid: 0xE0982F, light: 0xF6BD4B, top: 0xFFE08A),
                       .init(dark: 0x5E2648, mid: 0x86355A, light: 0xB04A66, top: 0xD9707A), .init(dark: 0x8E2F2A, mid: 0xBF4632, light: 0xDE6B41, top: 0xF59A5C),
                       .init(dark: 0xA6502A, mid: 0xCF7C33, light: 0xEBA548, top: 0xFFCF78)][i % 5]
        case .spring: i % 3 == 0 ? .init(dark: 0xC46F8E, mid: 0xE79AB2, light: 0xF6BFCB, top: 0xFFE3E6) : .init(dark: 0x4B8745, mid: 0x6BAA50, light: 0x91C765, top: 0xBCE085)
        case .summer: .init(dark: 0x2F6B3C, mid: 0x468C47, light: 0x69AB55, top: 0x9CCB6C)
        }
    }
    mutating func pine(_ x: Int, _ y: Int, _ h: Int, haze: Double = 0) {
        let l = Homestead.Leaves(dark: 0x24504A, mid: 0x356A5A, light: 0x4F8A6D, top: 0xF4F9FC)
        func z(_ q: RGB) -> RGB { mix(q, s.season == .winter ? 0xC6D8E8 : 0xE8CFA8, haze) }
        c.rect(x, y - 2, 2, 3, z(0x5B3D2C))
        let tiers = max(3, h / 6)
        for k in 0..<tiers {
            let top = y - 2 - h + k * h / tiers, th = h / tiers + 3
            for j in 0..<th {
                let half = 1 + j * (3 + k * 2) / th
                for i in -half...half {
                    let snow = s.season == .winter && j < th / 2 && i < half / 2 + 1
                    c.dot(x + i, top + j, z(snow ? l.top : i < -half / 3 ? l.light : i > half / 3 ? l.dark : l.mid))
                }
                if j == th - 1 { for i in stride(from: -half, through: half, by: 2) { c.dot(x + i, top + j, z(0x1B3E3C)) } }
            }
        }
    }
    /// A round tree built from small overlapping leaf clumps, brighter toward the upper left.
    mutating func tree(_ x: Int, _ y: Int, _ rad: Int, _ kind: Int) {
        c.oval(Double(x), Double(y), Double(rad) * 0.8, 2.5, mix(ground.1, 0x3A2A3A, 0.35))
        c.rect(x - 2, y - rad, 4, rad, 0x7A4B30); c.rect(x + 1, y - rad, 1, rad, 0x55321F); c.dot(x - 3, y - 1, 0x7A4B30); c.dot(x + 2, y - 1, 0x55321F)
        let cy = y - rad - rad * 3 / 4
        var r = Dice(x * 31 + y * 7 + kind)
        if s.season == .winter || s.wilt == 3 {
            // Bare branches: snow on them in winter, nothing at all in a cold cottage.
            let snow: RGB = s.season == .winter ? 0xF4F9FC : 0x4E382C
            for i in 0..<11 {
                let a = Double(i) / 10 * .pi, L = Double(rad) * (0.8 + r.unit() * 0.45)
                let ex = x + Int(cos(a) * L), ey = y - rad - Int(sin(a) * L * 1.2)
                c.line(x, y - rad + 2, ex, ey, 0x6B4632); c.line(x, y - rad + 1, ex, ey - 1, snow)
                let mx = (x + ex) / 2, my = (y - rad + ey) / 2
                c.line(mx, my, mx + r.int(9) - 4, my - 5 - r.int(4), 0x6B4632)
            }
            return
        }
        let l = leaves(kind)
        c.oval(Double(x), Double(cy), Double(rad) + 1, Double(rad) + 1, mix(l.dark, 0x2A1626, 0.45))
        c.oval(Double(x), Double(cy), Double(rad), Double(rad), l.dark)
        for _ in 0..<(rad * rad) {
            let a = r.unit() * 2 * .pi, d = r.unit().squareRoot() * Double(rad - 1)
            let ox = cos(a) * d, oy = sin(a) * d
            let lit = (-ox * 0.6 - oy) / Double(rad) + r.unit() * 0.5 - 0.2
            let q: RGB = lit > 0.72 ? l.top : lit > 0.32 ? l.light : lit > -0.15 ? l.mid : l.dark
            let px = x + Int(ox), py = cy + Int(oy)
            c.rect(px - 1, py, 3, 1, q); c.dot(px, py - 1, q); c.dot(px, py + 1, mix(q, l.dark, 0.6))
        }
    }
    mutating func bush(_ x: Int, _ y: Int, _ kind: Int) {
        let l = s.season == .winter ? Homestead.Leaves(dark: 0x3C6A5C, mid: 0x5C8A74, light: 0xDCE8F0, top: 0xFFFFFF) : leaves(kind)
        c.oval(Double(x), Double(y), 7, 5, mix(l.dark, 0x2A1626, 0.4)); c.oval(Double(x), Double(y), 6, 4, l.mid)
        var r = Dice(x * 13 + y)
        for _ in 0..<16 { c.rect(x - 5 + r.int(9), y - 3 + r.int(3), 2, 1, l.light) }
        for _ in 0..<6 { c.dot(x - 4 + r.int(6), y - 3 + r.int(2), l.top) }
    }
    mutating func trees() {
        if s.season == .winter {
            for (x, y, h) in [(10, 142, 40), (186, 138, 36), (4, 170, 34), (30, 134, 30), (188, 276, 40), (0, 287, 16)] { pine(x, y, h) }
        } else {
            for (x, y, r, k) in [(10, 144, 17, 0), (34, 134, 13, 1), (187, 140, 15, 2), (2, 176, 14, 2), (190, 276, 17, 0)] { tree(x, y, r, k) }
        }
        tree(178, 286, 13, 1)
        for (x, y, k) in [(24, 283, 1), (184, 196, 0), (40, 144, 3), (160, 284, 2), (5, 284, 3)] { bush(x, y, k) }
    }

    // MARK: Buildings

    mutating func cabin() {
        if s.cabin == 0 { tent(); return }
        let tier = s.cabin, winter = s.season == .winter
        let stone = tier == 3
        let w = [0, 46, 58, 64][tier], x = 96 - w / 2 + 6, h = [0, 24, 28, 30][tier], base = 150, y = base - h
        let wall: (RGB, RGB, RGB) = stone ? (0xA99C8E, 0x8A7D74, 0xC2B6A6) : (0xB07343, 0x8A5532, 0xC98D58)
        let roof: (RGB, RGB, RGB) = tier == 1 ? (0x9C4A34, 0x74342A, 0xBC6245) : (0x2F6B5B, 0x204D47, 0x4A8E76)
        // Chimney
        if tier >= 1 { let cx = x + w - 14; c.rect(cx, y - 30 + (tier == 1 ? 6 : 0), 9, 26, 0x8A7D74); for j in stride(from: 0, to: 26, by: 4) { c.rect(cx, y - 30 + j + (tier == 1 ? 6 : 0), 9, 1, 0x6E625E) }; c.rect(cx - 1, y - 32 + (tier == 1 ? 6 : 0), 11, 3, winter ? 0xF8FBFD : 0xA99C8E) }
        // Walls
        c.rect(x - 1, y - 1, w + 2, h + 2, Villager.ink)
        c.rect(x, y, w, h, wall.0)
        if stone {
            for j in 0..<(h / 4) { for i in 0..<(w / 7 + 1) {
                let bx = x + i * 7 - (j % 2) * 3, by = y + j * 4
                for xx in bx..<(bx + 6) where xx >= x && xx < x + w { c.rect(xx, by, 1, 3, (i * 3 + j * 5) % 4 == 0 ? wall.2 : (i + j) % 3 == 0 ? mix(wall.0, wall.1, 0.4) : wall.0) }
                if bx + 6 >= x && bx + 6 < x + w { c.rect(bx + 6, by, 1, 4, wall.1) }
            }; c.rect(x, y + j * 4 + 3, w, 1, wall.1) }
        } else {
            for j in stride(from: 0, to: h, by: 4) { c.rect(x, y + j, w, 1, wall.2); c.rect(x, y + j + 3, w, 1, wall.1) }
            for i in 0..<14 { c.rect(x + (i * 17) % (w - 4), y + (i * 4) % h + 1, 3, 1, wall.1) }
            c.rect(x, y, 3, h, wall.2); c.rect(x + w - 3, y, 3, h, wall.1)
        }
        // Gable roof
        let rh = [0, 24, 28, 32][tier]
        for j in 0..<rh {
            let half = (w / 2 + 5) * (j + 1) / rh, mid = x + w / 2, yy = y - rh + 4 + j
            c.dot(mid - half - 1, yy, Villager.ink); c.dot(mid + half + 1, yy, Villager.ink)
            for xx in (mid - half)...(mid + half) {
                let row = j % 4 == 3, seam = (xx + (j / 4) * 3) % 6 == 0
                c.dot(xx, yy, row ? roof.1 : seam ? roof.1 : xx < mid - half / 3 ? roof.2 : roof.0)
                if winter && (j < rh / 3 + (xx * 5 % 4) || (row && xx < mid)) { c.dot(xx, yy, xx < mid ? 0xF8FBFD : 0xD9E5F0) }
            }
        }
        c.rect(x - 6, y + 4, w + 13, 1, Villager.ink)
        c.rect(x, y + 5, w, 2, wall.1)
        // Attic window, door, windows
        let mid = x + w / 2, glass: RGB = s.wilt == 3 ? 0x2C3040 : s.light == .day ? 0x8FC4DC : 0xFFD977
        c.rect(mid - 5, y - 11, 10, 9, 0x5B3626); c.rect(mid - 4, y - 10, 8, 7, glass); c.rect(mid, y - 10, 1, 7, 0x5B3626); c.rect(mid - 4, y - 7, 8, 1, 0x5B3626)
        c.rect(mid - 6, base - 18, 12, 18, 0x5B3626); c.rect(mid - 5, base - 17, 10, 17, tier == 1 ? 0x7F4A2C : 0x2F7A68); c.rect(mid - 3, base - 15, 6, 5, glass); c.dot(mid + 3, base - 8, 0xF2B33D); c.rect(mid + 4, base - 17, 1, 17, tier == 1 ? 0x5F3520 : 0x205A4E)
        for wx in [x + 6, x + w - 16] {
            c.rect(wx, base - 17, 11, 10, 0x5B3626); c.rect(wx + 1, base - 16, 9, 8, glass); c.rect(wx + 5, base - 16, 1, 8, 0x5B3626); c.rect(wx + 1, base - 13, 9, 1, 0x5B3626)
            c.dot(wx + 2, base - 15, 0xFFFFFF); c.dot(wx + 3, base - 15, 0xFFFFFF)
            if s.level(.home) >= 2 { c.rect(wx - 1, base - 6, 13, 3, 0x7F4A2C); for i in 0..<6 { c.dot(wx + i * 2, base - 7, [0xE97C8C, 0xF2B33D, 0xF7F2E4][i % 3]); c.dot(wx + 1 + i * 2, base - 7, 0x4F8A52) } }
            glows.append((wx + 5, base - 12, 20))
        }
        glows.append((mid, base - 12, 24)); glows.append((mid, y - 7, 12))
        // Porch
        if tier >= 2 {
            c.rect(x - 4, base, w + 8, 4, 0x8A5532); c.rect(x - 4, base, w + 8, 1, 0xC98D58)
            for px in [x - 3, x + w + 1] { c.rect(px, base - 24, 2, 24, 0x7F4A2C) }
            for i in stride(from: x - 1, to: mid - 9, by: 4) { c.rect(i, base - 6, 1, 6, 0x9A6038) }
            for i in stride(from: mid + 10, to: x + w, by: 4) { c.rect(i, base - 6, 1, 6, 0x9A6038) }
            c.rect(x - 2, base - 7, mid - x - 7, 1, 0xC98D58); c.rect(mid + 9, base - 7, x + w - mid - 7, 1, 0xC98D58)
        }
        c.rect(mid - 7, base + (tier >= 2 ? 4 : 0), 14, 3, 0xA99C8E); c.rect(mid - 7, base + (tier >= 2 ? 6 : 2), 14, 1, 0x7D726B)
        if s.wilt >= 2 {
            // Loose shingles, a boarded window and cobwebs
            for (dx, dy) in [(-9, 3), (6, 9), (-14, 14), (12, 16)].prefix(s.wilt == 3 ? 4 : 2) { c.rect(mid + dx, y - rh + 8 + dy, 4, 2, 0x2A1C22); c.rect(mid + dx + 1, y - rh + 10 + dy, 4, 1, 0x4A3230) }
            c.line(x + 5, base - 16, x + 17, base - 8, 0xC9A070); c.line(x + 5, base - 15, x + 17, base - 7, 0x8A6238)
            if s.wilt == 3 { c.line(x + 17, base - 16, x + 5, base - 8, 0xC9A070); c.line(x + w - 17, base - 15, x + w - 5, base - 8, 0xC9A070); for k in 0..<4 { c.dot(mid + 4 - k, base - 17 + k, 0xDADDE6); c.dot(mid + 4, base - 17 + k, 0xDADDE6) } }
        }
        if s.decorations.contains("lights") {
            for i in 0...(w / 4) { let q: RGB = [0xFFD75E, 0xF07A5A, 0x7FD1C2][i % 3]; c.dot(x + i * 4, y + 6 + i % 2, q); if i % 2 == 0 { glows.append((x + i * 4, y + 6 + i % 2, 6)) } }
        }
    }
    mutating func tent() {
        let mid = 104, base = 150, winter = s.season == .winter
        for j in 0..<30 {
            let half = 3 + j * 23 / 30
            for x in (mid - half)...(mid + half) { c.dot(x, base - 30 + j, x < mid - half / 4 ? 0xEBCB92 : x < mid + half / 3 ? 0xD9AF6E : 0xB98A50) }
            c.dot(mid - half - 1, base - 30 + j, Villager.ink); c.dot(mid + half + 1, base - 30 + j, Villager.ink)
            if winter && j < 8 { for x in (mid - half)...mid { c.dot(x, base - 30 + j, 0xF8FBFD) } }
            if j > 9 { let o = (j - 9) * 7 / 20; c.rect(mid - o, base - 30 + j, o * 2 + 1, 1, s.light == .day ? 0x5B3A34 : 0xFFC765) }
        }
        c.rect(mid - 27, base, 55, 1, Villager.ink); c.rect(mid, base - 36, 1, 7, 0x7A4B30); c.rect(mid + 1, base - 36, 6, 3, 0xD9552F)
        for (x, y) in [(136, 146), (140, 149), (134, 150)] { c.rect(x, y, 8, 3, 0x9A6038); c.rect(x, y, 2, 3, 0xE0B071) }
        glows.append((mid, base - 8, 26))
    }
    /// The Signal Tower grows with study.
    mutating func tower() {
        let n = s.level(.study), x = 44, base = 128
        if n == 0 { c.rect(x - 1, base - 10, 2, 12, 0x7A4B30); c.rect(x - 5, base - 13, 10, 6, 0xC98D58); c.rect(x - 4, base - 11, 8, 1, 0x7A4B30); c.rect(x - 4, base - 9, 5, 1, 0x7A4B30); return }
        let h = 14 + n * 9
        c.rect(x - 7, base - h - 1, 15, h + 1, Villager.ink)
        for j in 0..<h { for i in -6...6 { c.dot(x + i, base - h + j, (j % 5 == 4) ? 0x776C74 : ((i + 6 + (j / 5) * 3) % 6 == 0) ? 0x776C74 : i < -2 ? 0xBDB1AC : i > 3 ? 0x887C80 : 0xA1959A) } }
        for k in 0..<max(1, n - 1) { let wy = base - 10 - k * 11; if wy > base - h + 4 { c.rect(x - 1, wy, 3, 5, s.light == .day ? 0x43394B : 0xFFD977); if s.light != .day { glows.append((x, wy + 2, 8)) } } }
        c.rect(x - 9, base - h - 4, 19, 4, 0x6B5F6B); c.rect(x - 9, base - h - 4, 19, 1, 0xBDB1AC)
        c.rect(x - 5, base - h - 12, 11, 8, Villager.ink); c.rect(x - 4, base - h - 11, 9, 7, n >= 3 ? 0xFFE58A : 0x8FB8C4); c.rect(x, base - h - 11, 1, 7, Villager.ink)
        for j in 0..<7 { c.rect(x - j - 1, base - h - 19 + j, j * 2 + 3, 1, s.season == .winter && j < 4 ? 0xF8FBFD : j % 3 == 2 ? 0x74342A : 0xA84C38) }
        if n >= 3 { glows.append((x, base - h - 8, 14 + n * 4)) }
    }
    /// Meals grow the coop and its birds.
    mutating func coop() {
        let n = s.level(.food); let x = 150, base = 163
        for i in stride(from: 140, to: 192, by: 7) { c.rect(i, 178, 3, 9, 0x8A5532); c.rect(i, 178, 1, 9, 0xC98D58); if s.season == .winter { c.rect(i, 177, 3, 1, 0xFFFFFF) } }
        c.rect(140, 181, 52, 2, 0xA66B40); c.rect(140, 185, 52, 1, 0x8A5532)
        c.oval(166, 171, 24, 7, mix(ground.0, dirt.0, 0.7))
        if n == 0 { c.rect(158, 158, 12, 7, 0x8A5532); c.rect(159, 159, 10, 3, 0xE9C46A); return }
        let w = 26, h = 14 + min(n, 3) * 2
        c.rect(x - 1, base - h - 1, w + 2, h + 2, Villager.ink)
        for i in 0..<w { c.rect(x + i, base - h, 1, h, i % 4 == 3 ? 0x8E3A2E : i < 6 ? 0xD2614A : 0xBC4C3A) }
        for j in 0..<10 { let half = 4 + j * 13 / 10; c.rect(x + w / 2 - half, base - h - 10 + j, half * 2, 1, s.season == .winter && j < 5 ? 0xF8FBFD : j % 3 == 2 ? 0x5B3626 : 0x8A5532); c.dot(x + w / 2 - half - 1, base - h - 10 + j, Villager.ink); c.dot(x + w / 2 + half, base - h - 10 + j, Villager.ink) }
        c.rect(x + 9, base - 10, 8, 10, 0x4A2A22); c.rect(x + 8, base - 11, 10, 1, 0xF7F2E4); c.rect(x + 8, base - 11, 1, 11, 0xF7F2E4); c.rect(x + 17, base - 11, 1, 11, 0xF7F2E4)
        c.rect(x + 11, base - h + 1, 4, 3, s.light == .day ? 0x43394B : 0xFFD977)
        if n >= 3 { c.rect(180, 158, 9, 7, 0xE9C46A); c.rect(180, 160, 9, 1, 0xC79A45); c.rect(183, 158, 1, 7, 0xB5452F) }
        if s.light == .night { glows.append((x + 13, base - 8, 14)) }
    }
    static func chicken(_ c: inout PixelCanvas, _ x: Int, _ y: Int, pecking: Bool, flip: Bool, brown: Bool) {
        let a: RGB = brown ? 0xB5703F : 0xFFF9EC, b: RGB = brown ? 0x8A5130 : 0xDCCBB0, d = flip ? -1 : 1
        c.rect(x - 2, y - 3, 5, 3, a); c.rect(x - 2, y - 1, 5, 1, b); c.rect(x - 3 * d, y - 4, 1, 2, a)
        let hy = pecking ? y - 2 : y - 6
        c.rect(d > 0 ? x + 2 : x - 3, hy, 2, 3, a); c.dot(x + 4 * d, hy + 1, 0xF2A23D); c.dot(d > 0 ? x + 2 : x - 2, hy - 1, 0xD2413A); c.dot(x + 3 * d, hy, Villager.ink)
        c.dot(x - 1, y, 0xF2A23D); c.dot(x + 1, y, 0xF2A23D)
    }
    static func crow(_ c: inout PixelCanvas, _ x: Int, _ y: Int, pecking: Bool, flip: Bool) {
        let a: RGB = 0x23202C, b: RGB = 0x3C3848, d = flip ? -1 : 1, hy = pecking ? y - 2 : y - 5
        c.rect(x - 2, y - 3, 5, 3, a); c.rect(x - 1, y - 3, 3, 1, b); c.rect(d > 0 ? x - 4 : x + 3, y - 2, 2, 1, a)
        c.rect(d > 0 ? x + 1 : x - 2, hy, 3, 3, a); c.rect(d > 0 ? x + 4 : x - 4, hy + 1, 2, 1, 0xB08A3C); c.dot(x + 2 * d, hy, 0xE8E4F0)
        c.dot(x - 1, y, 0x6E625E); c.dot(x + 1, y, 0x6E625E)
    }
    static func cat(_ c: inout PixelCanvas, _ x: Int, _ y: Int, tail: Int) {
        c.rect(x, y, 7, 5, 0xE08A3C); c.rect(x + 5, y - 3, 5, 5, 0xE08A3C); c.dot(x + 5, y - 4, 0xE08A3C); c.dot(x + 9, y - 4, 0xE08A3C)
        c.dot(x + 6, y - 1, Villager.ink); c.dot(x + 8, y - 1, Villager.ink); c.rect(x + 2, y, 1, 3, 0xB5602A); c.rect(x + 4, y, 1, 3, 0xB5602A); c.rect(x - 2, y - 2 + tail, 2, 1, 0xE08A3C); c.rect(x - 1, y - 1 + tail, 1, 4, 0xE08A3C); c.rect(x + 6, y + 4, 3, 1, 0xFFF1DC)
    }

    // MARK: Grounds

    /// Training grows the field. It droops when days are missed.
    mutating func field() {
        let n = s.level(.training), wilt = s.wilt, x0 = 8, y0 = 192, w = 74, h = 74
        let soil: (RGB, RGB, RGB) = s.season == .winter ? (0x8A6A58, 0x6E5247, 0xA98A76) : (0x8A5638, 0x6B3F2B, 0xA66E48)
        c.rect(x0 - 2, y0 - 2, w + 4, h + 4, soil.1)
        c.rect(x0, y0, w, h, soil.0)
        for j in stride(from: 0, to: h, by: 12) { c.rect(x0, y0 + j + 9, w, 3, soil.1); c.rect(x0, y0 + j, w, 1, soil.2) }
        let rows = min(4, 1 + n), stage = min(3, max(0, n))
        // A third of the rows droop, then two thirds, then all of them.
        for r in 0..<rows { for k in 0..<7 { crop(x0 + 5 + k * 10, y0 + 9 + r * 12, stage, r, wilt: (k + r * 2) % 3 < wilt) } }
        patch(x0, y0 + 48, w)
        for i in stride(from: x0 - 4, to: x0 + w + 4, by: 9) { c.rect(i, y0 + h - 1, 2, 7, 0x9A6038); c.dot(i, y0 + h - 1, s.season == .winter ? 0xFFFFFF : 0xC98D58) }
        c.rect(x0 - 4, y0 + h + 2, w + 8, 1, 0xA66B40)
    }
    /// Your own four plots, along the bottom of the field.
    mutating func patch(_ x0: Int, _ y0: Int, _ w: Int) {
        let earth: RGB = s.season == .winter ? 0x7A5A4A : 0x7A4A30
        c.rect(x0, y0 - 1, w, 26, mix(earth, 0x3A2226, 0.25))
        for (i, plot) in s.plots.enumerated() {
            let x = x0 + 1 + i * 18, mid = x + 8, y = y0 + 21
            c.rect(x, y0 + 1, 17, 22, 0x9A6038); c.rect(x + 1, y0 + 2, 15, 20, plot?.wet == true ? 0x4E3024 : earth)
            for j in stride(from: 5, to: 20, by: 5) { c.rect(x + 2, y0 + j, 13, 1, mix(plot?.wet == true ? 0x4E3024 : earth, 0x2A1820, 0.35)) }
            guard let plot else { continue }
            let dead = s.wilt >= 2, g: RGB = dead ? 0x9A7A3C : 0x5B9C48, lo: RGB = dead ? 0x74582E : 0x3E7538
            switch plot.stage {
            case 0: for dx in [-4, 0, 4] { c.rect(mid + dx, y - 6, 2, 1, 0xE9C99A); c.rect(mid + dx - 1, y - 5, 4, 1, 0x3A2226) }
            case 1: c.rect(mid, y - 7, 1, 5, lo); c.rect(mid - 3, y - 9, 3, 2, g); c.rect(mid + 1, y - 9, 3, 2, g)
            default:
                c.rect(mid - 5, y - 8, 11, 5, lo); c.rect(mid - 5, y - 11, 4, 4, g); c.rect(mid + 2, y - 11, 4, 4, g); c.rect(mid - 2, y - 13, 5, 5, g); c.rect(mid - 6, y - 6, 4, 3, g); c.rect(mid + 3, y - 6, 4, 3, g)
                if plot.stage == 3 { c.blit(FindArt.draw(plot.crop), mid - 10, y - 18) }
            }
        }
    }
    mutating func crop(_ x: Int, _ y: Int, _ stage: Int, _ row: Int, wilt: Bool) {
        let g: RGB = wilt ? 0x9A7A3C : s.season == .winter ? 0x5F9A7E : 0x5B9C48, gd: RGB = wilt ? 0x74582E : s.season == .winter ? 0x3F7566 : 0x3E7538
        if stage == 0 { c.rect(x - 1, y - 1, 3, 2, 0x5B3626); c.dot(x, y - 2, g); return }
        if wilt { c.rect(x, y - 6, 1, 6, gd); c.rect(x - 3, y - 6, 7, 1, g); c.rect(x - 5, y - 5, 3, 1, g); c.rect(x - 5, y - 4, 2, 3, gd); c.rect(x + 3, y - 5, 2, 4, gd); c.dot(x + 1, y - 1, g); return }
        if stage == 1 { c.rect(x, y - 4, 1, 4, gd); c.rect(x - 2, y - 5, 2, 2, g); c.rect(x + 1, y - 5, 2, 2, g); return }
        c.rect(x - 3, y - 5, 7, 4, gd); c.rect(x - 3, y - 7, 3, 3, g); c.rect(x + 1, y - 7, 3, 3, g); c.rect(x - 1, y - 8, 3, 3, g); c.rect(x - 4, y - 3, 3, 2, g)
        if stage < 3 { return }
        switch (s.season, row % 2) {
        case (.winter, 0): c.oval(Double(x), Double(y) - 3, 3.4, 3, 0xBFD8A6); c.oval(Double(x), Double(y) - 3, 2, 1.8, 0xE7F0C9)       // cabbage
        case (.winter, _): c.rect(x - 1, y - 4, 3, 5, 0xF7F2E4); c.rect(x + 1, y - 4, 1, 5, 0xD6CDB4)                                     // leek
        case (.autumn, 0): c.oval(Double(x), Double(y) - 2, 4, 3, 0xE8792B); c.rect(x - 1, y - 5, 1, 6, 0xC25A1E); c.dot(x - 2, y - 4, 0xFFB057); c.dot(x, y - 6, 0x4F7F52)
        case (.autumn, _): for (i, j) in [(-3, -4), (1, -5), (-1, -2), (3, -3)] { c.rect(x + i, y + j, 2, 2, 0xB5304F) }                      // berries
        case (.spring, 0): for (i, j) in [(-3, -3), (1, -4), (3, -2)] { c.rect(x + i, y + j, 2, 2, 0xE2443F); c.dot(x + i, y + j, 0xFF9A8A) }
        case (.spring, _): c.rect(x - 1, y - 9, 3, 3, 0xE97CA8); c.dot(x, y - 8, 0xFFE58A)
        case (.summer, 0): c.rect(x - 2, y - 11, 5, 5, 0xF2B33D); c.rect(x - 1, y - 10, 3, 3, 0x7A4B30)
        case (.summer, _): c.rect(x - 3, y - 4, 2, 3, 0xD9402F); c.rect(x + 2, y - 5, 2, 3, 0xD9402F)
        }
    }

    static func inPond(_ x: Int, _ y: Int, inset: Double = 0) -> Bool {
        let dx = Double(x) - 150, dy = Double(y) - 220
        let wob = 2.2 * sin(atan2(dy, dx) * 5)
        let rx = 33 + wob - inset, ry = 24 + wob * 0.7 - inset
        return dx * dx / (rx * rx) + dy * dy / (ry * ry) <= 1
    }
    mutating func pond() {
        let winter = s.season == .winter
        for y in 188..<256 { for x in 108..<192 {
            if Painter.inPond(x, y, inset: 0) {
                let deep = Painter.inPond(x, y, inset: 9), shallow = !Painter.inPond(x, y, inset: 3)
                let topBank = !Painter.inPond(x, y - 4) && y < 220
                c.dot(x, y, topBank ? (winter ? 0xB6C4D4 : 0x9A6B42) : winter ? (deep ? 0xA9CFE0 : shallow ? 0xE3F1F6 : 0xC2DFEB) : deep ? 0x3F7CB8 : shallow ? 0x8FC4E2 : 0x5698CC)
            } else if Painter.inPond(x, y, inset: -4) { c.dot(x, y, winter ? 0xF8FBFD : (x * 3 + y) % 5 == 0 ? 0xE3BE84 : 0xC9995E) }
        } }
        if winter { c.line(138, 214, 150, 222, 0xE9F5F9); c.line(150, 222, 146, 232, 0xE9F5F9); c.line(150, 222, 164, 226, 0xE9F5F9) }
        // Reeds and dock
        for (x, y) in [(120, 206), (123, 204), (178, 236), (181, 233)] { c.rect(x, y - 9, 1, 11, 0x5B8A4A); c.rect(x, y - 12, 2, 4, 0x7A4B30) }
        c.rect(142, 236, 16, 14, 0x8A5532); for i in stride(from: 236, to: 250, by: 3) { c.rect(142, i, 16, 2, 0xB07343) }; c.rect(141, 235, 2, 6, 0x5B3626); c.rect(157, 235, 2, 6, 0x5B3626)
        if s.level(.rest) >= 2 && !winter { for (x, y) in [(136, 210), (164, 216), (160, 208)] { c.oval(Double(x), Double(y), 3, 1.6, 0x5B9C48); if s.level(.rest) >= 3 { c.rect(x, y - 1, 2, 1, 0xF6B8C8) } } }
        if s.level(.social) >= 1 { c.rect(120, 246, 14, 2, 0xA66B40); c.rect(121, 248, 2, 4, 0x7A4B30); c.rect(131, 248, 2, 4, 0x7A4B30); c.rect(124, 243, 3, 3, 0xF7F2E4); c.rect(128, 243, 3, 3, 0xE0662E) }
        if s.decorations.contains("bench") { c.rect(110, 200, 3, 12, 0x7A4B30); c.rect(108, 198, 14, 3, 0xC98D58); c.rect(108, 203, 14, 3, 0xB07343); c.rect(108, 206, 2, 5, 0x7A4B30); c.rect(120, 206, 2, 5, 0x7A4B30) }
    }
    /// Career opens the gate at the end of the path.
    mutating func gate() {
        let n = s.level(.career), y = 276
        if n == 0 { c.rect(122, y - 14, 2, 14, 0x7A4B30); c.rect(116, y - 15, 16, 7, 0xC98D58); c.rect(118, y - 13, 9, 1, 0x7A4B30); c.dot(128, y - 13, 0x7A4B30); c.rect(118, y - 11, 11, 1, 0x7A4B30); return }
        for x in [85, 121] {
            c.rect(x - 1, y - 21 - n, 8, 22 + n, Villager.ink); c.rect(x, y - 20 - n, 6, 20 + n, 0x9C8F8A); c.rect(x, y - 20 - n, 2, 20 + n, 0xBDB1AC)
            for j in stride(from: 3, to: 20 + n, by: 5) { c.rect(x, y - j, 6, 1, 0x776C74) }
            c.rect(x - 2, y - 24 - n, 10, 3, s.season == .winter ? 0xF8FBFD : 0xBDB1AC)
            if n >= 2 { c.rect(x + 1, y - 30 - n, 4, 6, 0x4A2A22); c.rect(x + 2, y - 29 - n, 2, 4, 0xFFD977); glows.append((x + 3, y - 27 - n, 20)) }
        }
        if n >= 3 {
            for i in 0..<31 { let dy = Int(8 * sin(Double(i) / 30 * .pi)); c.rect(91 + i, y - 22 - n - dy, 1, 3, i % 5 == 0 ? 0x5B3626 : 0x8A5532) }
            if n >= 4 { c.rect(96, y - 26 - n, 21, 8, 0xC98D58); c.rect(96, y - 19 - n, 21, 1, 0x7A4B30); c.rect(99, y - 23 - n, 15, 1, 0x7A4B30); c.dot(96, y - 26 - n, 0xE0B071) }
        }
    }
    /// Chores tidy the yard; a neglected one grows weeds.
    mutating func yard() {
        let n = s.level(.home)
        let weeds = [(60, 180), (110, 184), (128, 166), (40, 178), (90, 176), (100, 206), (92, 232), (136, 160), (24, 184), (112, 262), (96, 252), (176, 262)]
        if n == 0 || s.wilt >= 1 { for (x, y) in weeds.prefix([5, 4, 8, 12][s.wilt]) { let g: RGB = s.season == .winter ? 0x8FA08A : 0x7C8F3E; c.rect(x, y - 4, 1, 4, g); c.dot(x - 1, y - 3, g); c.dot(x + 1, y - 5, g); c.dot(x + 2, y - 2, g) } }
        if n >= 1 { for i in 0..<7 { c.oval(98 + Double(i % 2) * 5 + 8 * sin(Double(156 + i * 9) / 21), Double(158 + i * 9), 4, 2, 0x9C8F8A); c.oval(97.5 + Double(i % 2) * 5 + 8 * sin(Double(156 + i * 9) / 21), Double(157 + i * 9), 3.4, 1.4, 0xC2B6A6) } }
        if n >= 3 { c.rect(20, 160, 1, 16, 0x7A4B30); c.rect(42, 160, 1, 16, 0x7A4B30); c.rect(20, 161, 23, 1, 0xF0E3C4); for (i, q) in [RGB(0xF7F2E4), 0x4D86B8, 0xD9824A].enumerated() { c.rect(23 + i * 6, 162, 5, 7, q); c.rect(27 + i * 6, 162, 1, 7, mix(q, 0x3A2226, 0.25)) } }
        if n >= 4 { for (x, y) in [(132, 156), (140, 154)] { c.rect(x, y, 6, 6, 0x9A6038); c.rect(x, y + 1, 6, 1, 0x5B3626); c.oval(Double(x) + 2.5, Double(y), 3, 2, x == 132 ? 0xD2413A : 0xE8792B) } }
        // Campfire ring
        c.oval(73, 175, 8, 3.4, 0x6E625E); c.oval(73, 175, 6, 2.2, 0x3E3034)
        for (x, y) in [(66, 175), (69, 173), (77, 173), (80, 175), (70, 178), (76, 178)] { c.rect(x - 1, y - 1, 3, 2, 0xA99C8E) }
        c.line(69, 176, 77, 174, 0x7A4B30); c.line(69, 174, 77, 176, 0x5B3626)
        glows.append((73, 172, s.wilt >= 2 ? 14 : min(44, 24 + s.streak)))
    }
    mutating func decorations() {
        if s.decorations.contains("scarecrow") {
            let x = 88, y = 214
            c.rect(x, y - 4, 2, 16, 0x7A4B30); c.rect(x - 7, y - 1, 16, 2, 0x7A4B30); c.rect(x - 4, y - 2, 10, 8, 0xC8463F); c.rect(x - 7, y - 2, 3, 3, 0xC8463F); c.rect(x + 6, y - 2, 3, 3, 0xC8463F); c.rect(x - 2, y + 1, 3, 3, 0xF2B33D)
            c.rect(x - 3, y - 9, 8, 7, 0xE9C99A); c.dot(x - 1, y - 6, Villager.ink); c.dot(x + 3, y - 6, Villager.ink); c.rect(x - 1, y - 4, 4, 1, 0x8A4B2A); c.rect(x - 6, y - 10, 14, 2, 0xC79A45); c.rect(x - 2, y - 14, 6, 4, 0xE9C46A)
        }
        if s.decorations.contains("lanterns") {
            for (x, y) in [(84, 196), (113, 218), (78, 240)] { c.rect(x, y - 13, 1, 14, 0x4A2A22); c.rect(x - 2, y - 18, 5, 6, 0x4A2A22); c.rect(x - 1, y - 17, 3, 4, 0xFFD977); glows.append((x, y - 15, 18)) }
        }
        if s.decorations.contains("beehive") {
            for x in [134, 145] { let y = 272; c.rect(x, y - 11, 8, 11, 0xF0E3C4); c.rect(x, y - 8, 8, 1, 0xC9B48A); c.rect(x, y - 4, 8, 1, 0xC9B48A); c.rect(x - 1, y - 13, 10, 2, 0xE9C46A); c.rect(x + 3, y - 2, 2, 1, Villager.ink) }
        }
        if s.decorations.contains("telescope") {
            c.line(22, 188, 26, 178, 0x7A4B30); c.line(30, 188, 26, 178, 0x7A4B30); c.line(26, 188, 26, 178, 0x5B3626)
            for i in 0..<9 { c.rect(20 + i, 180 - i, 3, 3, i > 6 ? 0xF2B33D : 0x3F6FB5) }
        }
    }
}

/// Decorations on their own, for the shop.
public enum DecorationArt {
    public static func draw(_ id: String) -> PixelCanvas {
        var look = HomesteadLook(season: .autumn, light: .dusk); look.cabin = 2; look.growth = [.rest: 1]
        var with = look; with.decorations = [id]
        let area: (Int, Int) = switch id {
        case "lanterns": (98, 200); case "scarecrow": (74, 196); case "bench": (98, 192); case "beehive": (128, 250)
        case "cat": (104, 126); case "lights": (76, 112); case "telescope": (12, 166); default: (80, 130)
        }
        return Homestead(with).base.cropped(area.0, area.1, 34, 34)
    }
}
