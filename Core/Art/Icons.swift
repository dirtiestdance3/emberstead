import Foundation

/// Sixteen-pixel icons, drawn as text so they are easy to change.
public enum Icon: String, CaseIterable, Sendable {
    case training, study, career, home, food, rest, social, play, work
    case coin, flame, star, lock, check, calendar, map, house, shirt, gear, flag, token, bell, heart, gift, plus, scroll, run, crown

    public init(_ a: Area) { self = Icon(rawValue: a.rawValue) ?? .star }

    static let pal: [Character: RGB] = [
        "k": 0x3A2226, "w": 0xFFF9EC, "c": 0xF0E3C4, "s": 0xCBB894, "o": 0xE8792B, "O": 0xB84A20, "y": 0xF7C948, "Y": 0xC9862A,
        "r": 0xD2413A, "R": 0x942B31, "g": 0x5B9C48, "G": 0x37603F, "b": 0x4D86B8, "B": 0x304F7C, "p": 0x8A5E99, "P": 0x583B66,
        "n": 0xA66B40, "N": 0x6B4430, "a": 0xA9A3AD, "A": 0x6D6673, "l": 0x9CCDE6, "m": 0xF2A1A0, "d": 0x4A4350,
    ]
    var rows: [String] {
        switch self {
        case .training: ["", "", "", "  kk        kk", " kAAk      kAAk", "kkAakk    kkaAkk", "kAkaak    kaakAk", "kAkaakkkkkkaakAk", "kAkaawwwwwwaakAk", "kAkaakkkkkkaakAk", "kAkaak    kaakAk", "kkAakk    kkaAkk", " kAAk      kAAk", "  kk        kk"]
        case .study: ["", "", " kkkkkk kkkkkk", "kbbbbbbkbbbbbbk", "kbwwwwckcwwwwbk", "kbwssswkwssswbk", "kbwwwwckcwwwwbk", "kbwssswkwssswbk", "kbwwwwckcwwwwbk", "kbwsswwkwsswwbk", "kbwwwwckcwwwwbk", "kbcwwwwkwwwwcbk", "kBkkkkcwckkkkBk", "kBBBBBkkkBBBBBk", " kkkkk   kkkkk"]
        case .career: ["", "", "     kkkkkk", "    kNkkkkNk", "    kk    kk", " kkkkkkkkkkkkkk", "knnnnnnnnnnnnnnk", "knnnnnnnnnnnnnNk", "knnnnnnkknnnnnNk", "kkkkkkkyykkkkkkk", "kNNNNNkyykNNNNNk", "knnnnnnkknnnnnNk", "knnnnnnnnnnnnnNk", "kNNNNNNNNNNNNNNk", " kkkkkkkkkkkkkk"]
        case .home: ["            kkk", "           knNk", "          knNk", "         knNk", "        knNk", "       knNk", "      knNk", "    kkkNk", "   krrRkk", "  kyyyrRk", " kyYyyyrk", " kyyYyyyk", "kyYyyYyyk", "kyyYyyYk", " kkyyykk", "   kkk"]
        case .food: ["", "    k  k  k", "   k  k  k", "    k  k  k", "", " kkkkkkkkkkkkk", "kaaaaaaaaaaaaak", "kkkkkkkkkkkkkkk", " kaaaaaaaaaaAk", "kkawaaaaaaaaAkk", "kkawaaaaaaaaAkk", " kaaaaaaaaaaAk", " kaaaaaaaaaAAk", "  kAAAAAAAAAk", "   kkkkkkkkk"]
        case .rest: ["", "     kkkkk", "   kkyyykk   k", "  kyyykk    kwk", "  kyyk       k", " kyyk", " kyyk     k", " kyyk    kwk", " kyyyk    k", " kyyyyk    kk", "  kyyyykkkkyk", "  kYyyyyyyyYk", "   kkYYYYYkk", "     kkkkk"]
        case .social: ["", " kkkkkkkkk", "kwwwwwwwwwk", "kwkwwkwwkwkkkk", "kwwwwwwwwwkoook", "kwwwwwwwwwkooook", " kkwkkkkkkooook", "  kwkooooooooOk", "  kkokooooooook", "   kooooooooook", "   kOooooooOOk", "    kkkkkkOkk", "          kOk", "           kk"]
        case .play: ["", "", "", "  kkkk    kkkk", " kppppkkkkppppk", "kpppppppppppppPk", "kppkpppppppprppk", "kpkkkpkppkpbpgpk", "kppkppppppppyppk", "kpppppkkkkpppppk", "kppppkkPPkkppppk", "kpppk      kpppk", "kPPk        kPPk", " kk          kk"]
        case .work: ["", "     kkkkkk", "   kkyyyyyykk", "  kyyyyyyyyyyk", "  kyywyyyyyYyk", " kyywyyyyyyYYyk", " kyyyyyyyyyyyyk", " kyyyyyyyyyyyYk", "kkkkkkkkkkkkkkkk", "kYYYYYYYYYYYYYYk", " kkkkkkkkkkkkkk"]
        case .coin: ["", "    kkkkkkk", "  kkyyyyyyykk", "  kywwyyyyyYk", " kywyyyyyyyyYk", " kywyykkkyyyYk", " kyyyykYkyyyYk", " kyyyykykyyyYk", " kyyyykykyyyYk", " kyyyykykyyyYk", " kyyyykkkyyyYk", " kyyyyyyyyyYYk", "  kyyyyyyyYYk", "  kkYYYYYYYkk", "    kkkkkkk"]
        case .flame: ["       k", "      kok", "     kook", "    kkook k", "   kokookkok", "   kooooooook", "  kooooyooook", "  koooyyoooOk", " koooyyyyooOk", " kooyyyyyyoOk", " kooyywwyyoOk", " kooyywwyyoOk", "  kooywwyoOk", "   kOoyyoOk", "    kkkkkk"]
        case .star: ["", "       kk", "      kyyk", "      kyyk", "     kywyyk", " kkkkkwyyykkkkk", " kyywwyyyyyyyYk", "  kyyyyyyyyyYk", "   kyyyyyyyYk", "    kyyyyyyk", "   kyyyyyyyYk", "   kyyyYYyyYk", "  kyyYkkkkYyYk", "  kkkk    kkkk"]
        case .lock: ["", "     kkkkkk", "    kaaaaaAk", "   kaakkkkaAk", "   kak    kAk", "   kak    kAk", "  kkkkkkkkkkkk", "  kYyyyyyyyyYk", "  kyyyykkyyyYk", "  kyyyykkyyyYk", "  kyyyyykyyyYk", "  kyyyyykyyyYk", "  kYYYYYYYYYYk", "  kkkkkkkkkkkk"]
        case .check: ["", "", "            kk", "           kggk", "          kgggk", "         kgggk", " kk     kgggk", "kggk   kgggk", "kgggk kgggk", " kgggkgggk", "  kgggggk", "   kgggGk", "    kgGk", "     kk"]
        case .calendar: ["", "   kk     kk", "  kaak   kaak", " kkaakkkkkaakkk", "krraarrrrraarrrk", "krrrrrrrrrrrrrRk", "kkkkkkkkkkkkkkkk", "kwwwwwwwwwwwwwck", "kwkkwkkwookwkkck", "kwwwwwwwoowwwwck", "kwkkwkkwwwwkkwck", "kwwwwwwwwwwwwwck", "kwkkwkkwkkwkkwck", "kccccccccccccccck", " kkkkkkkkkkkkkk"]
        case .map: ["", "", " kkk      kkkk", "kccckkkkkkwwwck", "kcccwwwkccwwwck", "kcrcwwwkccwgwck", "kccrwwwkcgggwck", "kcccrwwkccgwwck", "kcccwrwkccwwwck", "kgccwwrrcwwwwck", "kggcwwwkrrwkwkk", "kgccwwwkccrwkck", "kcccwwwkcckwkkk", " kkkkwwwkcwwkk", "     kkkkkkk"]
        case .house: ["", "       kk", "      krrk  kk", "     krrrrkkAk", "    krrRrrrkAk", "   krrrrrrrrkk", "  krrrRrrrRrrk", " krrrrrrrrrrrrk", " kkkkkkkkkkkkkk", "  kccccccccsk", "  kclkcnnkcsk", "  kclkcnNkcsk", "  kccccnykcsk", "  kccccnNkcsk", "  kkkkkkkkkkk"]
        case .shirt: ["", "", "   kkkk  kkkk", " kkrrrkwwkrrRkk", "krrrrrrkkrrrrRRk", "krrrRrrrrrRrrrRk", "krrkRrrrrrRrkRRk", " kkkRRRRRRRRkkk", "   krRrrrrRRk", "   krRrrrrRRk", "   kRRRRRRRRk", "   krRrrrrRRk", "   krRrrrrRRk", "   kkkkkkkkkk"]
        case .gear: ["", "      kkkk", "   kk kaak kk", "  kaakkaakkaak", "  kaaaaaaaaaAk", "   kaaaaaaaAk", " kkkaakkkkaakkk", "kaaaakk  kkaaaAk", "kaaaakk  kkaaaAk", " kkkaakkkkaakkk", "   kaaaaaaaAk", "  kaaaaaaaaaAk", "  kaAkkaakkAAk", "   kk kAAk kk", "      kkkk"]
        case .flag: ["", "  kkk", "  kNkkkkkkkkkk", "  kNkrrrrrrrrk", "  kNkrrrrrrrk", "  kNkrrrrrrk", "  kNkrrrrrrrk", "  kNkRRRRRRRRk", "  kNkkkkkkkkkk", "  kNk", "  kNk", "  kNk", "  kNk", " kkNkk", "kgggggk", " kkkkk"]
        case .token: ["", "     kkkk", "   kkGGGGkk", "  kGggggggGk", "  kggwggggGk", " kggwgggkggGk", " kgggggkgggGk", " kggggkggggGk", " kgggkkkgggGk", " kggggggggGGk", "  kggggggGGk", "   kkGGGGkk", "     kkkk"]
        case .bell: ["", "       kk", "      kYYk", "     kkyykk", "    kyyyyyYk", "   kywyyyyyYk", "   kywyyyyyYk", "   kyyyyyyyYk", "   kyyyyyyyYk", "  kyyyyyyyyyYk", " kyyyyyyyyyyyYk", " kYYYYYYYYYYYYk", "  kkkkkooOkkkk", "      kooOk", "       kkk"]
        case .heart: ["", "", "  kkkk  kkkk", " krrrrkkrrrrk", "krwwrrrrrrrrRk", "krwrrrrrrrrrRk", "krrrrrrrrrrrRk", "krrrrrrrrrrRRk", " krrrrrrrrrRk", "  krrrrrrrRk", "   krrrrrRk", "    krrrRk", "     krRk", "      kk"]
        case .gift: ["", "   kkk   kkk", "  kyyyk kyyyk", "  kykyykyykyk", "   kkyyyyykk", " kkkkkyyykkkkk", "krrrrryyyrrrrRk", "krrrrryyyrrrrRk", "kkkkkkkkkkkkkkk", " krrrryyyrrrRk", " krrrryyyrrrRk", " krrrryyyrrrRk", " krrrryyyrrrRk", " kRRRRYYYRRRRk", " kkkkkkkkkkkkk"]
        case .plus: ["", "", "      kkkk", "      kwwk", "      kwwk", "      kwwk", "  kkkkkwwkkkkk", "  kwwwwwwwwwwk", "  kwwwwwwwwwwk", "  kkkkkwwkkkkk", "      kwwk", "      kwwk", "      kwwk", "      kkkk"]
        case .scroll: ["", "   kkkkkkkkkkk", "  kswwwwwwwwwsk", "  kkcwwwwwwwckk", "   kwkkkkkkwk", "   kwwwwwwwwk", "   kwkkkkkwwk", "   kwwwwwwwwk", "   kwkkkkkkwk", "   kwwwwwwwwk", "   kwkkkwrrwk", "  kkcwwwwrrckk", "  kswwwwwwwwwsk", "   kkkkkkkkkkk"]
        case .run: ["", "", "     kkk", "    kook", "   kkoowkkk", "   kowoookkkk", "   koowoooookkk", "  kooowooooooook", " kkoooowwooooook", "kookooooooowwook", "kOOOOOOOOOOOOOOk", "kwwwwwwwwwwwwwwk", " kssskssskssssk", "  kkkkkkkkkkkk"]
        case .crown: ["", "", "  k    kk    k", " kyk  kyyk  kyk", " kyyk kyyk kyyk", " kyyykyyyykyyyk", " kywyyywyyyyyYk", " kywyyyyyyyyyYk", " kyyryyybyyyryYk", " kyyyyyyyyyyyYk", " kYYYYYYYYYYYYk", " kkkkkkkkkkkkkk"]
        }
    }
    public func draw() -> PixelCanvas {
        var c = PixelCanvas(17, 17)
        let r = rows
        let w = r.map(\.count).max() ?? 0
        c.art((17 - w) / 2, max(0, (17 - r.count) / 2), r, Icon.pal)
        return c
    }
}

/// Story bosses, 44 pixels square.
public enum BossArt {
    public static let size = 44
    public static let all = ["giant", "warden", "tangle", "beast", "cloud", "watcher", "locksmith", "keeper"]
    static let ink: RGB = 0x2E1B24

    public static func draw(_ id: String, frame: Int = 0, defeated: Bool = false) -> PixelCanvas {
        var c = PixelCanvas(size, size)
        let b = frame % 2
        switch id {
        case "giant":
            for (x, y, w, h) in [(11, 14, 22, 18), (5, 17, 6, 14), (33, 17, 6, 14), (12, 32, 7, 9), (25, 32, 7, 9)] { stone(&c, x, y + (y < 32 ? b : 0), w, h - (y < 32 ? 0 : 0), 0x9C8F8A) }
            stone(&c, 14, 4 + b, 16, 11, 0xB5A8A0)
            c.rect(17, 8 + b, 4, 3, 0xFFD75E); c.rect(24, 8 + b, 4, 3, 0xFFD75E); c.dot(19, 9 + b, ink); c.dot(25, 9 + b, ink); c.rect(16, 7 + b, 5, 1, ink); c.rect(24, 7 + b, 5, 1, ink); c.rect(18, 13 + b, 8, 1, ink)
            c.rect(12, 3 + b, 7, 3, 0x5B9C48); c.rect(25, 13 + b, 6, 2, 0x5B9C48); c.rect(5, 16 + b, 6, 2, 0x5B9C48); c.rect(30, 24 + b, 3, 3, 0x5B9C48)
            c.rect(16, 21 + b, 12, 7, 0xF7F2E4); c.art(18, 23 + b, ["k kk ", "k  kk", "k kkk"], ["k": 0xC43D4B])
        case "warden":
            for j in 0..<30 { let half = 4 + j * 14 / 30; c.rect(22 - half, 12 + j, half * 2, 1, j < 12 ? 0xF4F9FC : j % 5 == 4 ? 0x5F7690 : 0x7E96AE); c.rect(22 + half / 2, 12 + j, half / 2, 1, j < 12 ? 0xCBDAE8 : 0x5F7690) }
            c.oval(22, Double(11 + b), 8, 8, 0xF4F9FC); c.rect(15, 9 + b, 14, 6, 0x35495E); c.rect(18, 11 + b, 2, 2, 0x9CE0F0); c.rect(24, 11 + b, 2, 2, 0x9CE0F0)
            c.rect(16, 15 + b, 12, 5, 0xDDE8F0); c.rect(18, 20 + b, 8, 4, 0xDDE8F0); c.rect(20, 24 + b, 4, 3, 0xDDE8F0)
            c.rect(37, 6 + b, 2, 34, 0x7A4B30); c.oval(38, Double(6 + b), 3, 3, 0x9CE0F0); c.dot(37, 5 + b, 0xFFFFFF)
        case "tangle":
            for i in 0..<7 { let a = Double(i) / 7 * 2 * .pi + Double(b) * 0.12; for k in 0..<17 { let r = 6 + Double(k); let w = a + sin(Double(k) / 3 + Double(i)) * 0.35; c.rect(22 + Int(cos(w) * r), 22 + Int(sin(w) * r * 0.85), 3, 3, [0x4D86B8, 0xE8792B, 0x5B9C48, 0xF2B33D, 0xC43D4B, 0x8A5E99, 0x3F7F86][i]) } }
            c.oval(22, 22, 10, 9, 0x44404E); c.oval(20, 20, 7, 6, 0x5E596B); eyes(&c, 17, 19, 0x9CF0A8)
            c.rect(17, 27, 11, 2, ink); for i in stride(from: 18, to: 28, by: 3) { c.rect(i, 27, 1, 1, 0xF2B33D) }
        case "beast":
            c.oval(22, Double(27 + b), 15, 12, 0x5B8A4A); c.oval(20, Double(24 + b), 11, 8, 0x78AB5C); c.oval(22, Double(32 + b), 9, 6, 0xE3EBC0)
            for i in 0..<6 { let x = 8 + i * 5; c.line(x, 14 + b + abs(i - 2) * 2, x + 3, 20 + b, 0x7A4B30); c.line(x + 1, 14 + b + abs(i - 2) * 2, x + 4, 20 + b, 0x5B3626) }
            for (x, y) in [(8, 38), (16, 40), (26, 40), (33, 38)] { c.rect(x, y, 5, 3, 0x7A4B30) }
            eyes(&c, 16, 22 + b, 0xFFD75E); c.rect(18, 30 + b, 9, 2, ink); c.dot(19, 30 + b, 0xFFFFFF); c.dot(25, 30 + b, 0xFFFFFF)
        case "cloud":
            for (x, y, r) in [(12, 26, 8), (32, 26, 8), (22, 20, 11), (17, 28, 8), (28, 28, 8)] { c.oval(Double(x), Double(y + b), Double(r), Double(r) * 0.85, 0xDDE8F2) }
            for (x, y, r) in [(11, 24, 6), (31, 24, 6), (20, 17, 8)] { c.oval(Double(x), Double(y + b), Double(r), Double(r) * 0.8, 0xFFFFFF) }
            eyes(&c, 16, 21 + b, 0x4D86B8); c.rect(19, 28 + b, 7, 1, ink)
            for x in [13, 22, 31] { c.line(x, 36, x - 2, 41, 0xF2B33D); c.line(x + 1, 36, x - 1, 41, 0xF7C948) }
            c.rect(15, 5 + b, 14, 3, 0xF2B33D); for x in [15, 21, 27] { c.rect(x, 2 + b, 2, 3, 0xF2B33D) }
        case "watcher":
            c.oval(22, Double(25 + b), 14, 15, 0x4B3F7D); c.oval(20, Double(22 + b), 10, 10, 0x6456A0); c.oval(22, Double(33 + b), 9, 7, 0xA79BD0)
            for x in [10, 30] { c.rect(x, 7 + b, 4, 8, 0x4B3F7D); c.dot(x + (x == 10 ? 0 : 3), 6 + b, 0x4B3F7D) }
            for x in [16.0, 28.0] { c.oval(x, Double(20 + b), 6, 6, 0xFFF3C0); c.oval(x, Double(20 + b), 3, 3, 0xF2A23D); c.rect(Int(x) - 1, 19 + b, 3, 3, ink) }
            c.rect(20, 25 + b, 4, 3, 0xF2B33D); c.rect(21, 28 + b, 2, 1, 0xF2B33D)
            for (x, y) in [(17, 32), (22, 34), (26, 32), (19, 36), (24, 37)] { c.rect(x, y + b, 2, 1, 0x4B3F7D) }
            c.rect(15, 40, 5, 2, 0xF2B33D); c.rect(25, 40, 5, 2, 0xF2B33D)
        case "locksmith":
            c.rect(9, 18 + b, 26, 22, 0xC9862A); c.rect(9, 18 + b, 26, 4, 0xF7C948); c.rect(31, 18 + b, 4, 22, 0x9A6420)
            for j in 0..<13 { let half = [5, 7, 8, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9][j]; c.rect(22 - half, 6 + j + b, 4, 1, 0xA9A3AD); c.rect(18 + half, 6 + j + b, 4, 1, 0x6D6673) }
            c.rect(17, 5 + b, 10, 3, 0xA9A3AD)
            eyes(&c, 16, 24 + b, 0xFFFFFF); c.oval(22, Double(32 + b), 2.4, 2.4, ink); c.rect(21, 33 + b, 3, 5, ink)
        default: // keeper
            for x in [6, 32] { stone(&c, x, 8, 6, 33, 0xA1959A); c.rect(x - 1, 5, 8, 3, 0xBDB1AC) }
            for x in stride(from: 14, to: 31, by: 4) { c.rect(x, 12 + b, 2, 28, 0x5B5262); c.rect(x, 9 + b, 2, 3, 0xF2B33D) }
            c.rect(12, 18 + b, 20, 2, 0x5B5262); c.rect(12, 34 + b, 20, 2, 0x5B5262)
            c.oval(22, Double(26 + b), 7, 7, 0xF2B33D); c.oval(21, Double(25 + b), 5, 5, 0xFFD977); eyes(&c, 17, 23 + b, 0xFFFFFF); c.rect(20, 30 + b, 5, 1, ink)
        }
        c.outline(ink)
        if defeated { for i in c.px.indices where c.px[i] >> 24 != 0 { let (r, g, b) = PixelCanvas.unpack(c.px[i]); let v = (r * 3 + g * 5 + b * 2) / 10; c.px[i] = PixelCanvas.pack(v * 9 / 10 + 20, v * 8 / 10 + 18, v * 8 / 10 + 22) } }
        return c
    }
    static func eyes(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ q: RGB) {
        for e in [x, x + 8] { c.rect(e, y, 4, 4, q); c.rect(e + 1, y + 1, 2, 3, ink) }
        c.line(x - 1, y - 2, x + 3, y - 1, ink); c.line(x + 12, y - 2, x + 8, y - 1, ink)
    }
    static func stone(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ q: RGB) {
        c.rect(x, y, w, h, q); c.rect(x, y, w, 1, mix(q, 0xFFFFFF, 0.35)); c.rect(x + w - 2, y, 2, h, mix(q, ink, 0.3)); c.rect(x, y + h - 1, w, 1, mix(q, ink, 0.3))
        var r = Dice(x * 7 + w); for _ in 0..<(w * h / 40) { let a = x + 1 + r.int(max(1, w - 4)), b = y + 2 + r.int(max(1, h - 4)); c.rect(a, b, 3, 1, mix(q, ink, 0.25)); c.dot(a + 2, b + 1, mix(q, ink, 0.25)) }
    }
}

/// The trail map: a tall scroll with one stop per chapter, first chapter at the bottom.
public enum TrailArt {
    public static let width = 192, step = 58, top = 50, bottom = 40
    public static func height(_ count: Int) -> Int { top + bottom + step * max(0, count - 1) }
    public static func stop(_ i: Int, of count: Int) -> (x: Int, y: Int) {
        ([64, 128, 96, 60, 126, 100][i % 6], height(count) - bottom - i * step)
    }

    /// `reached` is how many chapters are done; the walked part of the path is brighter.
    public static func draw(_ trail: String, count: Int, reached: Int, bosses: Set<Int>, season: Season) -> PixelCanvas {
        var look = HomesteadLook(season: season, light: .day); look.cabin = 1
        var p = Painter(look)
        let h = height(count)
        p.c = PixelCanvas(width, h)
        let g = trail == "tower" ? (season == .winter ? (RGB(0xD5DDEE), RGB(0xB9C5DF), RGB(0xECF0FA)) : (RGB(0x5F8A6A), RGB(0x4C7259), RGB(0x7BA680))) : p.ground
        p.c.rect(0, 0, width, h, g.0)
        var r = Dice(count * 17 + trail.count)
        for _ in 0..<(h * 4) { p.c.rect(r.int(width), r.int(h), 1 + r.int(2), 1, r.int(3) == 0 ? g.2 : g.1) }
        // The path: a smooth curve through the stops
        let pts = (0..<count).map { stop($0, of: count) }
        func at(_ i: Int, _ f: Double) -> (Int, Int) {
            let a = pts[i], b = pts[i + 1], e = f * f * (3 - 2 * f)
            return (Int(Double(a.x) + Double(b.x - a.x) * e), Int(Double(a.y) + Double(b.y - a.y) * f))
        }
        for pass in 0..<2 { for i in 0..<max(0, count - 1) { for k in 0...64 {
            let (x, y) = at(i, Double(k) / 64), walked = i < reached
            if pass == 0 { p.c.oval(Double(x), Double(y), 7, 4, p.dirt.1) }
            else { p.c.oval(Double(x), Double(y), 5.4, 3, walked ? p.dirt.2 : p.dirt.0); if walked && k % 9 == 4 { p.c.rect(x - 1 + (k / 9 % 2) * 3, y, 2, 1, 0x8A5532) } }
        } } }
        // Scenery stays clear of the path and the labels beside it
        for i in 0..<count {
            let s = pts[i], left = s.x > 90
            for k in 0..<3 {
                let x = left ? 8 + r.int(16) : 184 - r.int(16), y = s.y - 8 + k * 17 - r.int(8)
                if y < 46 { continue }
                if trail == "road" && i >= 8 { rock(&p.c, x, y, snow: season == .winter || i > 10) }
                else if trail == "tower" ? k != 1 : season == .winter { p.pine(x, y, 24 + r.int(10)) } else { p.tree(x, y, 9 + r.int(3), r.int(5)) }
            }
            if i % 2 == 0 { p.bush(left ? 30 : 160, s.y + 22, i) }
        }
        // Stops
        for i in 0..<count {
            let (x, y) = pts[i], done = i < reached, now = i == reached, boss = bosses.contains(i)
            let rad = boss ? 11.0 : 8.0
            p.c.oval(Double(x), Double(y) + 3, rad + 1, rad * 0.8 + 1, Villager.ink)
            p.c.oval(Double(x), Double(y) + 2, rad, rad * 0.8, done ? 0x3E7538 : now ? 0xB84A20 : 0x6E625E)
            p.c.oval(Double(x), Double(y), rad, rad * 0.8, done ? 0x6DB356 : now ? 0xF28A3C : 0xB5A8A0)
            p.c.oval(Double(x) - 1, Double(y) - 1, rad * 0.6, rad * 0.42, done ? 0x8FCB74 : now ? 0xFFB057 : 0xCABFB6)
            if done && !boss { p.c.art(x - 4, y - 4, ["       k", "      k ", "k    k  ", " k  k   ", "  kk    "], ["k": 0xFFFFFF]) }
        }
        // The far end: mountains, a tower or a gate
        return p.c
    }
    static func rock(_ c: inout PixelCanvas, _ x: Int, _ y: Int, snow: Bool) {
        for j in 0..<16 { let half = 2 + j * 9 / 16; for i in -half...half { c.dot(x + i, y - 16 + j, snow && j < 6 ? 0xF4F9FC : i < 0 ? 0xA9A3AD : 0x857D8A) } }
        c.rect(x - 11, y, 23, 1, Villager.ink)
    }
}

/// The app icon: the cabin at dusk on a parchment tile.
public enum AppIconArt {
    public static func draw() -> PixelCanvas {
        var l = HomesteadLook(season: .autumn, light: .dusk); l.cabin = 2; l.growth = [.home: 2]
        let scene = Homestead(l).frame(5)
        return scene.cropped(70, 88, 64, 64)
    }
}
