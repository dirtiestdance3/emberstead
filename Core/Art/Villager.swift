import Foundation

/// Draws a villager from a `Look`: 24 by 34 pixels, facing the viewer.
public enum Villager {
    public static let width = 26, height = 36

    public static let skins: [(RGB, RGB)] = [(0xFBE0C8, 0xE8B596), (0xF3C9A5, 0xD99C74), (0xDDA678, 0xBC7F52), (0xB97B4E, 0x935A36), (0x8A5636, 0x693D26), (0x5E3A28, 0x44281C)]
    public static let hairs: [(RGB, RGB, RGB)] = [(0x3B2B33, 0x241A22, 0x5A4450), (0x6B3F2A, 0x472819, 0x8E5A3A), (0xB06A33, 0x834920, 0xD18E4C),
                                                  (0xE8BE62, 0xBF8F3C, 0xF8DC92), (0xB8402F, 0x872A22, 0xDB6447), (0xC9C4C2, 0x958F92, 0xEDEAE4),
                                                  (0x3F7F86, 0x285960, 0x65A9AB), (0x9A5A9C, 0x6D3C73, 0xBF82BC)]
    static let ink: RGB = 0x3A2226

    /// `frame` 1 is the bob of a two-frame idle. `cheer` raises both arms.
    public static func draw(_ look: Look, frame: Int = 0, cheer: Bool = false, blink: Bool = false) -> PixelCanvas {
        var c = PixelCanvas(width, height)
        let (skin, skinD) = skins[min(max(0, look.skin), skins.count - 1)]
        let (hair, hairD, hairL) = hairs[min(max(0, look.hairColor), hairs.count - 1)]
        let bob = frame % 2
        let y = 1 + bob            // head and torso sink one pixel on the bob
        let wide = look.build == .masculine
        let bx = wide ? 8 : 9, bw = wide ? 10 : 8

        // Things worn behind the body
        if look.extra == "cape" {
            for j in 0..<13 { c.rect(6 - j / 5, y + 18 + j, 14 + 2 * (j / 5), 1, j % 5 == 4 ? 0x9E2B3A : 0xC43D4B) }
        }
        if look.extra == "backpack" { c.rect(5, y + 18, 16, 9, 0x4C7A4A); c.rect(5, y + 18, 16, 2, 0x6B9C5E); c.rect(6, y + 16, 14, 2, 0xC98B4A) }
        switch look.hair {
        case .long: c.rect(5, y + 10, 16, 14, hairD); c.rect(6, y + 23, 14, 2, hairD)
        case .ponytail: c.oval(21.5, Double(y + 11), 2.4, 4.6, hair); c.rect(20, y + 6, 2, 2, 0xC43D4B); c.rect(22, y + 13, 1, 2, hairD)
        case .curly: c.oval(6, Double(y + 13), 3.4, 4.4, hairD); c.oval(19, Double(y + 13), 3.4, 4.4, hairD)
        default: break
        }

        // Legs and shoes stay planted
        let (leg, legD) = bottom(look.bottom)
        let shorts = look.bottom == "shorts", dress = look.top == "dress"
        for lx in [9, 14] {
            c.rect(lx, 27, 3, 6, shorts || dress ? skin : leg)
            c.rect(lx + 2, 27, 1, 6, shorts || dress ? skinD : legD)
            if shorts { c.rect(lx, 27, 3, 3, leg) }
            if look.bottom == "plaid" && !dress { c.dot(lx, 28, 0xE8C36A); c.dot(lx + 1, 30, 0xE8C36A); c.dot(lx, 32, 0xE8C36A) }
            c.rect(lx, 32, 3, 2, shorts ? 0xE0662E : 0x6B4430)
            c.dot(lx - (lx == 9 ? 1 : -3), 33, shorts ? 0xE0662E : 0x6B4430)
        }
        if !dress { c.rect(9, 26, 8, 2, leg); c.rect(9, 27, 8, 1, legD); c.clear(12, 28, 2, 6) }

        // Torso
        let t = top(look.top)
        c.rect(bx, y + 18, bw, 8, t.main)
        c.rect(bx + bw - 2, y + 18, 2, 8, t.dark)
        c.rect(bx, y + 18, 2, 3, t.light)
        if look.build == .feminine && !dress { c.clear(bx, y + 22, 1, 2); c.clear(bx + bw - 1, y + 22, 1, 2) }
        switch look.top {
        case "flannel":
            for j in stride(from: 1, to: 8, by: 3) { c.rect(bx, y + 18 + j, bw, 1, 0x8E2A2F) }
            for i in stride(from: 1, to: bw, by: 3) { for j in 0..<8 { c.dot(bx + i, y + 18 + j, j % 3 == 1 ? 0x5E1C24 : 0xE8705E) } }
            c.rect(12, y + 18, 2, 8, 0xF5E6CC)
        case "vest": c.rect(12, y + 18, 2, 8, 0xF5E6CC); c.dot(11, y + 21, 0xE8C36A); c.dot(11, y + 24, 0xE8C36A)
        case "hoodie": c.rect(10, y + 18, 6, 2, t.dark); c.rect(10, y + 23, 6, 2, t.dark); c.dot(11, y + 20, 0xF5E6CC); c.dot(14, y + 20, 0xF5E6CC)
        case "track": c.rect(12, y + 18, 2, 8, 0xF7F2E4); c.rect(bx, y + 21, bw, 1, 0xF2B33D)
        case "parka": c.rect(bx, y + 25, bw, 2, 0xF7F2E4); c.rect(12, y + 19, 2, 7, 0x2D4A66); c.rect(9, y + 17, 8, 2, 0xF7F2E4)
        case "ranger": c.rect(bx, y + 23, bw, 1, 0x4A2F22); c.dot(13, y + 23, 0xF2B33D); c.rect(12, y + 18, 1, 5, t.dark); c.rect(bx, y + 25, bw, 3, t.main); c.rect(bx + bw - 2, y + 25, 2, 3, t.dark)
        case "dress":
            for j in 0..<6 { c.rect(8 - j / 3, y + 24 + j, 10 + 2 * (j / 3), 1, j == 5 ? t.light : t.main) }
            c.rect(16, y + 24, 2, 5, t.dark); c.rect(bx, y + 23, bw, 1, 0xF7F2E4)
            for (i, j) in [(9, 26), (13, 27), (11, 21), (15, 25)] { c.dot(i, y + j, 0xF7F2E4) }
        default: break
        }
        // Arms
        let up = cheer
        for side in [0, 1] {
            let ax = side == 0 ? bx - 3 : bx + bw
            let sleeve = side == 0 ? t.main : t.dark
            if up {
                let hx = side == 0 ? 1 : 22
                c.rect(side == 0 ? 3 : bx + bw, y + 18, side == 0 ? bx - 3 : 23 - bx - bw, 3, sleeve); c.rect(hx, y + 14, 3, 6, sleeve); c.rect(hx, y + 11, 3, 3, skin)
            } else {
                c.rect(ax, y + 18, 3, look.top == "tee" || look.top == "vest" ? 3 : 6, look.top == "vest" ? 0xF5E6CC : sleeve)
                if look.top == "tee" || look.top == "vest" { c.rect(ax, y + 21, 3, 3, look.top == "vest" ? 0xDCC8A6 : skin) }
                c.rect(ax, y + 24, 3, 2, skin)
            }
            if !up { c.clear(side == 0 ? ax : ax + 2, y + 18) }
        }
        if look.extra == "backpack" { c.rect(bx + 1, y + 18, 1, 6, 0x7A4B2A); c.rect(bx + bw - 2, y + 18, 1, 6, 0x7A4B2A) }

        // Head
        c.rect(6, y + 6, 14, 11, skin); c.rect(7, y + 5, 12, 13, skin); c.rect(5, y + 11, 16, 3, skin)
        c.rect(8, y + 17, 10, 1, skinD); c.rect(19, y + 8, 1, 8, skinD); c.dot(20, y + 13, skinD); c.dot(5, y + 13, skinD)
        if blink { c.rect(8, y + 13, 3, 1, ink); c.rect(15, y + 13, 3, 1, ink) }
        else {
            for ex in [9, 15] { c.rect(ex, y + 11, 2, 4, ink); c.dot(ex, y + 11, 0xFFFFFF) }
            if look.build == .feminine { c.dot(8, y + 12, ink); c.dot(17, y + 12, ink) }
        }
        c.rect(7, y + 15, 2, 1, 0xEE8F7C); c.rect(17, y + 15, 2, 1, 0xEE8F7C)
        if cheer { c.rect(12, y + 15, 2, 2, 0x8E2F35) } else { c.rect(12, y + 16, 2, 1, 0xA5523F) }
        if look.extra == "beard" {
            c.rect(6, y + 14, 2, 3, hair); c.rect(18, y + 14, 2, 3, hairD); c.rect(7, y + 16, 12, 3, hair); c.rect(8, y + 19, 10, 1, hairD); c.rect(11, y + 16, 4, 1, 0xA5523F); c.rect(10, y + 15, 6, 1, hair)
        }

        // Hair in front
        func cap(_ topY: Int) {
            c.rect(9, topY, 8, 1, hair); c.rect(7, topY + 1, 12, 1, hair); c.rect(6, topY + 2, 14, 2, hair); c.rect(5, topY + 4, 16, 3, hair)
            c.rect(9, topY + 1, 5, 1, hairL); c.rect(7, topY + 2, 3, 1, hairL); c.rect(18, topY + 2, 2, 2, hairD); c.rect(19, topY + 4, 2, 3, hairD)
        }
        switch look.hair {
        case .bald: c.rect(9, y + 6, 4, 1, mix(skin, 0xFFFFFF, 0.5))
        case .buzz: c.rect(7, y + 4, 12, 2, hair); c.rect(6, y + 5, 14, 3, hair); c.rect(6, y + 8, 1, 3, hairD); c.rect(19, y + 6, 1, 5, hairD); c.rect(9, y + 5, 5, 1, hairL)
        case .short:
            cap(y + 2); c.rect(5, y + 8, 2, 4, hair); c.rect(19, y + 8, 2, 4, hairD); c.rect(8, y + 8, 5, 2, hair); c.rect(13, y + 8, 6, 1, hair)
        case .messy:
            cap(y + 2); c.rect(5, y + 8, 2, 4, hair); c.rect(19, y + 8, 2, 4, hairD)
            for (i, j) in [(8, 1), (12, 0), (16, 1), (4, 6), (21, 5)] { c.rect(i, y + j, 2, 2, i > 15 ? hairD : hair) }
            for (i, n) in [(7, 2), (10, 3), (13, 1), (16, 2)] { c.rect(i, y + 8, 2, n, hair) }
        case .long:
            cap(y + 2); c.rect(5, y + 8, 2, 13, hair); c.rect(19, y + 8, 2, 13, hairD); c.rect(7, y + 8, 6, 2, hair); c.rect(14, y + 8, 5, 1, hair); c.rect(5, y + 12, 1, 5, hairL)
        case .bun:
            c.oval(12.5, Double(y + 1), 3.6, 2.6, hair); c.rect(10, y, 3, 1, hairL); c.rect(10, y + 3, 6, 1, hairD)
            cap(y + 3); c.rect(5, y + 9, 2, 3, hair); c.rect(19, y + 9, 2, 3, hairD); c.rect(7, y + 9, 4, 1, hair); c.rect(15, y + 9, 4, 1, hair)
        case .curly:
            for (i, j, r) in [(7, 5, 3.2), (11, 3, 3.4), (15, 3, 3.4), (19, 5, 3.0), (5, 9, 2.6), (20, 9, 2.6)] { c.oval(Double(i), Double(y + j), r, r, i > 17 ? hairD : hair) }
            c.rect(6, y + 5, 14, 3, hair); for (i, j) in [(7, 3), (11, 1), (15, 1), (10, 6), (17, 6)] { c.rect(i, y + j, 2, 1, hairL) }
        case .ponytail:
            cap(y + 2); c.rect(5, y + 8, 1, 4, hair); c.rect(20, y + 8, 1, 3, hairD); c.rect(6, y + 8, 8, 1, hair); c.rect(6, y + 9, 5, 1, hair); c.rect(15, y + 8, 4, 1, hair)
        }

        // Accessories in front
        switch look.extra {
        case "scarf": c.rect(8, y + 17, 10, 3, 0xD9552F); c.rect(8, y + 19, 10, 1, 0xA93B24); c.rect(14, y + 19, 3, 6, 0xD9552F); c.rect(14, y + 21, 3, 1, 0xF2B33D); c.rect(14, y + 24, 3, 1, 0xF2B33D)
        case "glasses":
            for ex in [7, 14] { c.rect(ex, y + 10, 5, 1, 0x6B4430); c.rect(ex, y + 15, 5, 1, 0x6B4430); c.rect(ex, y + 10, 1, 6, 0x6B4430); c.rect(ex + 4, y + 10, 1, 6, 0x6B4430) }
            c.rect(12, y + 12, 2, 1, 0x6B4430)
        case "headphones": c.rect(6, y + 1, 14, 1, 0x3F4658); c.rect(5, y + 2, 2, 8, 0x3F4658); c.rect(19, y + 2, 2, 8, 0x3F4658); c.rect(3, y + 9, 3, 6, 0xE0662E); c.rect(20, y + 9, 3, 6, 0xB84A20)
        case "medal": c.line(9, y + 18, 12, y + 22, 0x3F6FB5); c.line(16, y + 18, 13, y + 22, 0x3F6FB5); c.oval(12.5, Double(y + 23), 1.8, 1.8, 0xF2B33D); c.dot(12, y + 22, 0xFFF0B0)
        case "cape": c.rect(8, y + 17, 10, 2, 0xC43D4B); c.rect(12, y + 18, 2, 2, 0xF2B33D)
        default: break
        }
        hat(look.hat, &c, y)
        c.outline(ink)
        return c
    }

    static func top(_ id: String) -> (main: RGB, dark: RGB, light: RGB) {
        switch id {
        case "flannel": (0xC8463F, 0x963033, 0xDE6D59)
        case "vest": (0x4F7F52, 0x37603F, 0x74A267)
        case "tee": (0xF0E3C4, 0xD0BA92, 0xFFF7E0)
        case "dress": (0xD9824A, 0xB15F33, 0xF2A765)
        case "hoodie": (0x7A5488, 0x583B66, 0x9A73A6)
        case "track": (0x2F6E8E, 0x214F6A, 0x4F93AF)
        case "parka": (0x4D86B8, 0x35628E, 0x78AED6)
        case "ranger": (0x6B5B38, 0x4B4028, 0x8D7A4C)
        default: (0xF0E3C4, 0xD0BA92, 0xFFF7E0)
        }
    }
    static func bottom(_ id: String) -> (RGB, RGB) {
        switch id {
        case "denim": (0x44618E, 0x304768)
        case "brown": (0x7D5637, 0x5B3D27)
        case "black": (0x44404E, 0x2F2B38)
        case "shorts": (0x35495E, 0x263646)
        case "plaid": (0x8F3F3A, 0x6B2C2C)
        default: (0x7D5637, 0x5B3D27)
        }
    }
    static func hat(_ id: String, _ c: inout PixelCanvas, _ y: Int) {
        switch id {
        case "straw":
            c.clear(7, y - 1, 12, 4)
            c.rect(8, y + 0, 10, 5, 0xE9C46A); c.rect(9, y - 1, 8, 1, 0xF7DE93); c.rect(16, y + 0, 2, 5, 0xC79A45); c.rect(8, y + 3, 10, 2, 0xB5452F)
            c.rect(2, y + 5, 22, 2, 0xE9C46A); c.rect(3, y + 7, 20, 1, 0xC79A45); for i in stride(from: 3, to: 23, by: 3) { c.dot(i, y + 5, 0xF7DE93) }
        case "beanie":
            c.clear(7, y - 1, 12, 3)
            c.rect(7, y + 1, 12, 2, 0x3F7F86); c.rect(6, y + 2, 14, 4, 0x3F7F86); c.rect(18, y + 2, 2, 4, 0x2C5D66); c.rect(5, y + 6, 16, 3, 0xF0E3C4)
            for i in stride(from: 6, to: 21, by: 2) { c.rect(i, y + 6, 1, 3, 0xD6C39B) }
            c.oval(12.5, Double(y - 1), 2, 1.6, 0xF7F2E4); c.rect(8, y + 2, 3, 1, 0x62A3A6)
        case "headband": c.rect(5, y + 7, 16, 2, 0xE0662E); c.rect(5, y + 7, 16, 1, 0xF58A4B); c.rect(21, y + 8, 2, 1, 0xE0662E); c.rect(22, y + 9, 1, 3, 0xB84A20)
        case "cap":
            c.clear(7, y - 1, 12, 3)
            c.rect(7, y + 1, 12, 2, 0x2F6B4F); c.rect(6, y + 2, 14, 5, 0x2F6B4F); c.rect(17, y + 2, 3, 5, 0x214D39); c.rect(10, y + 2, 5, 4, 0xF5E6CC); c.rect(12, y + 3, 1, 2, 0xE0662E)
            c.rect(4, y + 7, 18, 2, 0x214D39); c.rect(6, y + 7, 9, 1, 0x4C8C69)
        case "flower":
            c.rect(5, y + 6, 16, 1, 0x4F7F52)
            for (i, k) in [5, 9, 13, 17].enumerated() { let f: RGB = [0xF2B33D, 0xE97C8C, 0xF7F2E4, 0xC98BD1][i]; c.rect(k, y + 5, 3, 3, f); c.dot(k + 1, y + 6, i == 0 ? 0xE0662E : 0xF2B33D) }
        case "wizard":
            c.clear(7, y - 1, 12, 4)
            for j in 0..<7 { c.rect(12 - j * 2 / 3 , y - 1 + j, 3 + j * 4 / 3, 1, 0x4B3F7D) }
            for j in 2..<7 { c.rect(13 + j * 2 / 3 - 1, y - 1 + j, 2, 1, 0x352C5C) }
            c.rect(3, y + 6, 20, 2, 0x4B3F7D); c.rect(3, y + 7, 20, 1, 0x352C5C); c.rect(8, y + 5, 10, 1, 0xF2B33D); c.dot(11, y + 3, 0xFFE58A); c.dot(14, y + 1, 0xFFE58A)
        case "crown":
            c.rect(7, y + 2, 12, 4, 0xF2B33D); c.rect(17, y + 2, 2, 4, 0xC9862A); for i in [7, 10, 12, 15, 17] { c.rect(i, y, 2, 2, 0xF2B33D) }
            c.clear(9, y, 1, 2); c.clear(14, y, 1, 2); c.rect(12, y + 3, 2, 2, 0xC0405A); c.dot(8, y + 3, 0x6FC7D8); c.dot(16, y + 3, 0x6FC7D8); c.rect(7, y + 2, 9, 1, 0xFFE58A)
        default: break
        }
    }
}
