import Foundation

/// Reaching a goal: the last stretch of its trail, a flag in the ground, then fireworks
/// over the homestead and a statue that stays there.
public struct Finale: Sendable {
    /// Seconds: the walk ends, the flag lands, the scene turns to home, the statue lands.
    public static let arrives = 2.6, planted = 3.0, turns = 4.4, home = 5.2, statue = 6.0, settled = 7.2
    /// The trail before and after its last stop is reached.
    let map: PixelCanvas, won: PixelCanvas, path: [(x: Int, y: Int)], straight: Bool
    let before: Homestead, after: Homestead
    let icon: Icon

    /// `look` is the homestead with the new statue already standing.
    public init(_ trail: Trail, look: HomesteadLook, season: Season) {
        let layout = trail.layout ?? .winding, n = max(5, min(10, trail.chapters.count))
        // More ground above the last stop, so it isn't tucked under the top of the screen.
        let extra = 76
        func land(_ reached: Int) -> PixelCanvas {
            let m = TrailArt.draw(trail.area, theme: trail.theme, layout: layout, count: n, reached: reached, bosses: [], season: season)
            var c = PixelCanvas(m.w, m.h + extra)
            for y in 0..<c.h { let row = y >= extra ? y - extra : y >= 38 ? 75 - y : y; for x in 0..<m.w { c.px[y * m.w + x] = m.px[row * m.w + x] } }
            return c
        }
        map = land(n - 1); won = land(n)
        path = [n - 2, n - 1].map { let p = TrailArt.stop($0, of: n, layout); return (p.x, p.y + extra) }; straight = layout == .straight
        var night = look; night.light = .night; night.wilt = 0; night.spotlight = true
        after = Homestead(night)
        night.spotlight = false
        if !night.monuments.isEmpty { night.monuments.removeLast() }
        before = Homestead(night)
        icon = trail.face
    }

    public func frame(_ t: Double, width: Int, height: Int, player: Look, coach: Look) -> PixelCanvas {
        let w = min(width, Homestead.width), h = min(height, Homestead.height)
        if t < Finale.turns { return trail(t, w, h, player) }
        let scene = homestead(t, w, h, player, coach)
        guard t < Finale.home else { return scene }
        // Ordered dots, one picture giving way to the other.
        var c = trail(Finale.turns, w, h, player); let f = (t - Finale.turns) / (Finale.home - Finale.turns)
        for y in 0..<c.h { for x in 0..<c.w where Double([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y % 4) * 4 + x % 4]) / 16 < f { c.px[y * c.w + x] = scene.px[y * c.w + x] } }
        return c
    }

    private func trail(_ t: Double, _ w: Int, _ h: Int, _ player: Look) -> PixelCanvas {
        let f = min(1, max(0, t / Finale.arrives)), e = straight ? f : f * f * (3 - 2 * f), a = path[0], b = path[1]
        let x = Double(a.x) + Double(b.x - a.x) * e, y = Double(a.y) + Double(b.y - a.y) * f
        // Look a little ahead of the walker, and never past the edge of the map.
        let top = min(max(0, map.h - h), max(0, Int(y) - h * 55 / 100)), left = (Homestead.width - w) / 2
        var c = (t >= Finale.planted ? won : map).cropped(left, top, w, h)
        let there = t >= Finale.arrives, step = Int(t * 6), px = Int(x) - left - 13 + (there ? -15 : 0), py = Int(y) - top - 36
        if t >= Finale.planted - 0.25 {
            // The flag drops in and stands.
            let drop = max(0, (Finale.planted - t) / 0.25), fx = b.x - left + 4, fy = b.y - top + 2 - Int(drop * 46)
            c.oval(Double(fx) + 1, Double(b.y - top) + 2, 5, 2, 0x5B3626)
            c.rect(fx, fy - 40, 2, 41, 0x7A4B30); c.rect(fx, fy - 40, 1, 41, 0xC98D58); c.oval(Double(fx) + 0.5, Double(fy - 41), 2, 2, 0xF2B33D)
            for i in 0..<22 { let wave = Int((sin(Double(i) / 3.2 - t * 7) * Double(i) / 11).rounded()); c.rect(fx + 2 + i, fy - 39 + wave, 1, 18, i == 21 ? 0x8E2F2A : 0xD9552F); c.dot(fx + 2 + i, fy - 39 + wave, 0xF28A5C); c.dot(fx + 2 + i, fy - 22 + wave, 0xA8412F) }
            c.blit(icon.draw(), fx + 4, fy - 39)
            if t < Finale.planted + 0.5 { for k in 0..<10 { let d = (t - Finale.planted) * 40, an = Double(k) / 10 * .pi; if d > 0 { c.rect(fx + Int(cos(an) * d), b.y - top + 2 - Int(sin(an) * d * 0.5), 2, 2, 0xE8D3B0) } } }
        }
        c.blit(Villager.draw(player, frame: step, cheer: t > Finale.planted && step % 2 == 0), px, py)
        if t > Finale.planted { confetti(&c, t - Finale.planted) }
        return c
    }

    private func homestead(_ t: Double, _ w: Int, _ h: Int, _ player: Look, _ coach: Look) -> PixelCanvas {
        let tick = Int(t * 4), standing = t >= Finale.statue, left = (Homestead.width - w) / 2
        var c = (standing ? after : before).frame(tick, player: player, coach: coach, cheer: true)
        let spots = after.look.monuments.count
        if spots > 0 {
            let p = Homestead.monumentSpot(spots - 1)
            if !standing, t > Finale.statue - 0.35 {
                let drop = (Finale.statue - t) / 0.35
                c.blit(Homestead.monument(after.look.monuments[spots - 1]), p.x - 9, p.y - 25 - Int(drop * drop * 90))
            }
            if standing { for k in 0..<7 where (tick + k * 3) % 5 < 2 { let a = Double(k) / 7 * 2 * .pi; Finale.spark(&c, p.x + Int(cos(a) * 14), p.y - 13 + Int(sin(a) * 15), 0xFFF3B8) } }
        }
        Finale.fireworks(&c, t - Finale.home + 0.6)
        let top = min(max(0, 118 - h / 2), max(0, Homestead.height - h))
        return c.cropped(left, top, w, h)
    }

    static func spark(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ q: RGB) { c.dot(x, y, 0xFFFFFF); c.dot(x - 1, y, q); c.dot(x + 1, y, q); c.dot(x, y - 1, q); c.dot(x, y + 1, q) }

    /// One goes up every half second or so. Each climbs, bursts and falls.
    static func fireworks(_ c: inout PixelCanvas, _ t: Double) {
        let colors: [RGB] = [0xFFD75E, 0xF07A5A, 0x7FD1C2, 0xF6B8C8, 0x9DB8FF, 0xC79AF0]
        for i in max(0, Int(t / 0.55) - 5)...max(0, Int(t / 0.55)) {
            let age = t - Double(i) * 0.55; guard age > 0, age < 2.2 else { continue }
            var r = Dice(i * 31 + 7); let x = 40 + r.int(112), y = 18 + r.int(56), q = colors[r.int(colors.count)], q2 = colors[r.int(colors.count)]
            if age < 0.45 {
                let f = age / 0.45, yy = 150 - Int(Double(150 - y) * (1 - (1 - f) * (1 - f)))
                c.rect(x, yy, 1, 4, 0xFFF3B8); c.dot(x, yy + 5, 0xF6A13A); c.dot(x, yy + 7, 0xB86A3A); continue
            }
            let b = age - 0.45, spread = 34 * (1 - exp(-b * 3.2)), fade = min(1, b / 1.7)
            if b < 0.16 { c.oval(Double(x), Double(y), 9 - b * 40, 9 - b * 40, 0xFFFFFF) }
            for k in 0..<42 {
                let a = Double(k) / 42 * 2 * .pi, d = spread * [1, 0.68, 0.36][k % 3], px = Double(x) + cos(a) * d, py = Double(y) + sin(a) * d * 0.9 + b * b * 7
                if fade > 0.55, (k + Int(b * 14)) % 3 != 0 { continue }
                let col = mix(k % 2 == 0 ? q : q2, 0x35457A, fade * 0.7)
                if fade < 0.6 { c.rect(Int(px), Int(py), 2, 2, b < 0.2 ? 0xFFFFFF : col); c.dot(Int(px - cos(a) * 3), Int(py - sin(a) * 3), mix(col, 0x35457A, 0.5)) } else { c.dot(Int(px), Int(py), col) }
            }
        }
    }
    func confetti(_ c: inout PixelCanvas, _ t: Double) {
        let colors: [RGB] = [0xFFD75E, 0xE2523A, 0x7FD1C2, 0xF6B8C8, 0x5B9C48, 0x5698CC]
        for k in 0..<60 {
            var r = Dice(k * 13 + 3); let speed = 34 + Double(r.int(40)), x = r.int(c.w) + Int(3 * sin(t * 4 + Double(k))), y = Int(t * speed) - r.int(60)
            if y >= 0 { c.rect(x, y, (Int(t * 8) + k) % 2 + 1, 2, colors[k % colors.count]) }
        }
    }
}

extension Homestead {
    /// Statues stand here, oldest first. With more goals than places, the newest ones show.
    static let monumentSpots = [(x: 143, y: 134), (x: 61, y: 131), (x: 160, y: 131), (x: 53, y: 188), (x: 119, y: 194)]
    public static let monumentPlaces = monumentSpots.count
    static func monumentSpot(_ i: Int) -> (x: Int, y: Int) { monumentSpots[min(max(0, i), monumentSpots.count - 1)] }
    /// Where statue `i` can be tapped, in the picture's own pixels.
    public static func monumentArea(_ i: Int) -> (x: Int, y: Int, w: Int, h: Int) { let p = monumentSpot(i); return (p.x - 9, p.y - 25, 19, 27) }

    /// The goal's icon in gold, on a stone.
    public static func monument(_ icon: String) -> PixelCanvas {
        var c = PixelCanvas(19, 27)
        let art = (Icon(rawValue: icon) ?? .star).draw()
        for y in 0..<art.h { for x in 0..<art.w where art.px[y * art.w + x] >> 24 != 0 {
            let (r, g, b) = PixelCanvas.unpack(art.px[y * art.w + x]), l = (r * 77 + g * 150 + b * 29) / 256
            c.dot(x + (19 - art.w) / 2, y + 1, l < 60 ? 0x6B4420 : l < 110 ? 0xB07A24 : l < 170 ? 0xD99F2F : l < 225 ? 0xF5C84C : 0xFFEBA0)
        } }
        c.rect(3, 18, 13, 7, 0x3A2226); c.rect(4, 19, 11, 5, 0xA99C8E); c.rect(4, 19, 11, 1, 0xCFC4B8); c.rect(6, 21, 7, 1, 0x7D726B)
        c.rect(1, 24, 17, 3, 0x3A2226); c.rect(2, 24, 15, 2, 0x8A7D74); c.rect(2, 24, 15, 1, 0xBDB1AC)
        return c
    }
}
