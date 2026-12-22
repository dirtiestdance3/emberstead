import Foundation

/// Sixteen-pixel icons, drawn as text so they are easy to change.
public enum Icon: String, CaseIterable, Sendable {
    case training, study, career, home, food, rest, social, play, work
    case coin, flame, star, lock, check, calendar, map, house, shirt, gear, flag, token, bell, heart, gift, plus, scroll, run, crown
    case jar, sprout, paw, music, paint, camera, plane, car, tooth, drop, pill, laptop, trophy, mountain, bike, wave, coffee, pen, clock, globe, shield, sun, cart, key, hat, pants, glasses, tree, bolt, point

    /// The ones to pick from for a goal or a quest.
    public static let choices: [Icon] = [.star, .heart, .flame, .trophy, .training, .run, .bike, .wave, .mountain, .study, .pen, .laptop, .career, .jar, .cart, .key,
                                         .house, .home, .sprout, .tree, .paw, .food, .coffee, .drop, .tooth, .pill, .rest, .sun, .clock, .social, .gift, .play, .music, .paint, .camera, .plane, .car, .globe, .shield, .map]
    /// What a screen reader says.
    public var name: String {
        switch self {
        case .training: "Dumbbell"; case .run: "Shoe"; case .study: "Book"; case .career: "Briefcase"; case .home: "Broom"; case .food: "Pot"; case .rest: "Moon"; case .social: "Speech bubble"; case .play: "Game controller"
        case .drop: "Water drop"; case .pill: "Pill"; case .jar: "Savings jar"; case .wave: "Swimmer's wave"; case .paw: "Paw"
        default: rawValue.capitalized
        }
    }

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
        case .plane: ["", "  kk", "  krk", "  krrk", "  kwwwkkkkkkkk", "  kwwwwwwwwwlwk", " kwwwwwwwwwwwwwk", "  kkwwwbbbwwwck", "    kkkbbbkkkk", "      kbbbk", "       kbbbk", "        kkkk"]
        case .bolt: ["", "        kkkkk", "       kyyyk", "      kyyyk", "     kyyyk", "    kyyykkkk", "   kyyyyyyyk", "   kkkkyyyk", "      kyyk", "     kyyk", "     kyk", "    kyk", "    kk"]
        case .point: ["    kkkkkkkkk", "    krrrrrrRk", "    kkkkkkkkk", "   kwwwwwwwwck", "   kwwwwwwwwck", "   kwwwwwwwwck", "   kwckwwkwcck", "    kkkwwkkkk", "      kwwk", "      kwwk", "      kwwk", "      kwck", "      kwck", "       kk"]
        case .tooth: ["", "   kkkk kkkk", "  kwwwwkwwwwk", " kwlwwwwwwwwck", " kwlwwwwwwwwck", " kwwwwwwwwwwck", " kwwwwwwwwwwck", "  kwwwwwwwwck", "  kwwwwwwwwck", "  kwwwkkkwwck", "  kwwk   kwck", "  kwwk   kwck", "   kk     kk"]
        case .jar, .sprout, .paw, .music, .paint, .camera, .car, .drop, .pill, .laptop, .trophy, .mountain, .bike, .wave, .coffee, .pen, .clock, .globe, .shield, .sun, .cart, .key, .hat, .pants, .glasses, .tree: []
        case .crown: ["", "", "  k    kk    k", " kyk  kyyk  kyk", " kyyk kyyk kyyk", " kyyykyyyykyyyk", " kywyyywyyyyyYk", " kywyyyyyyyyyYk", " kyyryyybyyyryYk", " kyyyyyyyyyyyYk", " kYYYYYYYYYYYYk", " kkkkkkkkkkkkkk"]
        }
    }
    /// The newer icons are built from shapes, then outlined like the rest.
    private func shapes(_ c: inout PixelCanvas) {
        let p = Icon.pal; func q(_ ch: Character) -> RGB { p[ch]! }
        switch self {
        case .jar: c.rect(4, 5, 9, 10, q("l")); c.rect(3, 7, 11, 7, q("l")); c.rect(4, 9, 9, 5, q("y")); c.rect(4, 13, 9, 1, q("Y")); c.rect(5, 8, 2, 1, q("y")); c.rect(9, 8, 3, 1, q("y")); c.rect(5, 2, 7, 2, q("n")); c.rect(5, 6, 1, 6, q("w"))
        case .sprout: c.rect(4, 11, 9, 4, q("n")); c.rect(5, 14, 7, 1, q("N")); c.rect(3, 10, 11, 2, q("O")); c.rect(8, 5, 1, 5, q("G")); c.oval(5, 5, 3, 2, q("g")); c.oval(11.5, 3.5, 3, 2, q("g")); c.rect(4, 5, 3, 1, q("G")); c.rect(10, 4, 3, 1, q("G"))
        case .paw: c.oval(8, 11, 4.3, 3.4, q("n")); for (x, y) in [(3.0, 7.0), (6.2, 3.8), (10.0, 3.8), (13.0, 7.0)] { c.oval(x, y, 1.5, 1.9, q("n")) }; c.oval(8, 11.6, 2.6, 1.8, q("m"))
        case .music: c.rect(6, 2, 8, 2, q("p")); c.rect(6, 4, 8, 1, q("P")); c.rect(6, 3, 2, 10, q("P")); c.rect(12, 3, 2, 8, q("P")); c.oval(5, 13, 2.4, 1.8, q("p")); c.oval(11, 11, 2.4, 1.8, q("p"))
        case .paint: c.oval(8, 9, 6.4, 5.2, q("c")); c.oval(11, 11.6, 1.6, 1.3, q("k")); for (x, y, k) in [(4, 8, "r"), (6, 5, "y"), (10, 5, "g"), (5, 11, "b")] as [(Int, Int, Character)] { c.rect(x, y, 2, 2, q(k)) }
        case .camera: c.rect(2, 5, 13, 9, q("d")); c.rect(2, 7, 13, 5, q("A")); c.rect(5, 3, 5, 2, q("d")); c.oval(8, 9, 3.4, 3.4, q("w")); c.oval(8, 9, 2.4, 2.4, q("b")); c.rect(7, 8, 1, 1, q("w")); c.rect(12, 6, 2, 1, q("y"))
        case .car: c.rect(2, 8, 13, 4, q("r")); c.rect(4, 5, 8, 3, q("r")); c.rect(5, 6, 3, 2, q("l")); c.rect(9, 6, 2, 2, q("l")); c.rect(2, 11, 13, 1, q("R")); for x in [4.5, 12.0] { c.oval(x, 12.5, 1.9, 1.9, q("d")); c.rect(Int(x), 12, 1, 1, q("a")) }; c.rect(13, 9, 2, 1, q("y"))
        case .drop: for j in 0..<6 { c.rect(8 - j / 2, 2 + j, 1 + j / 2 * 2, 1, q("b")) }; c.oval(8, 10, 4.4, 4.2, q("b")); c.rect(6, 8, 1, 4, q("l")); c.rect(7, 12, 2, 1, q("l"))
        case .pill: for i in 0..<9 { c.rect(3 + i, 11 - i, 4, 3, i < 4 ? q("r") : q("w")) }; c.rect(8, 4, 1, 1, q("c")); c.rect(5, 9, 1, 1, q("m"))
        case .laptop: c.rect(3, 3, 11, 8, q("d")); c.rect(4, 4, 9, 6, q("b")); c.rect(5, 5, 4, 1, q("w")); c.rect(5, 7, 6, 1, q("l")); c.rect(1, 12, 15, 2, q("a")); c.rect(6, 12, 5, 1, q("A"))
        case .trophy: c.rect(4, 2, 9, 6, q("y")); c.rect(5, 8, 7, 1, q("y")); c.rect(2, 3, 2, 3, q("Y")); c.rect(13, 3, 2, 3, q("Y")); c.rect(7, 9, 3, 3, q("Y")); c.rect(5, 12, 7, 2, q("n")); c.rect(5, 3, 1, 4, q("w")); c.rect(11, 3, 2, 5, q("Y"))
        case .mountain: for j in 0..<11 { c.rect(8 - j * 7 / 11, 3 + j, 1 + j * 14 / 11, 1, j < 4 ? q("w") : q("A")); if j >= 2 { c.rect(9, 3 + j, j * 7 / 11, 1, j < 4 ? q("c") : q("d")) } }; c.rect(1, 14, 15, 1, q("g"))
        case .bike: for x in [4.0, 12.0] { c.oval(x, 11, 3.2, 3.2, q("A")); c.oval(x, 11, 2, 2, q("c")) }
        case .wave: c.oval(11, 5, 2, 2, q("m")); c.line(3, 8, 9, 6, q("m")); c.line(3, 9, 9, 7, q("m")); for (y, k) in [(9, "l"), (11, "b"), (13, "B")] as [(Int, Character)] { for x in 1..<16 { c.rect(x, y + (x / 2 % 2), 1, 2, q(k)) } }
        case .coffee: c.rect(3, 7, 9, 7, q("w")); c.rect(12, 8, 3, 1, q("w")); c.rect(14, 9, 1, 2, q("w")); c.rect(12, 11, 3, 1, q("w")); c.rect(3, 7, 9, 2, q("N")); c.rect(10, 9, 2, 5, q("c")); for x in [5, 8] { c.rect(x, 2, 1, 2, q("a")); c.rect(x + 1, 4, 1, 2, q("a")) }
        case .pen: for i in 0..<9 { c.rect(4 + i, 11 - i, 3, 2, q("y")); c.rect(5 + i, 12 - i, 2, 1, q("Y")) }; c.rect(3, 12, 2, 2, q("c")); c.rect(2, 14, 1, 1, q("k")); c.rect(12, 2, 3, 2, q("m"))
        case .clock: c.oval(8, 8.5, 6.3, 6.3, q("n")); c.oval(8, 8.5, 5, 5, q("w")); c.rect(8, 5, 1, 4, q("k")); c.rect(8, 8, 4, 1, q("r"))
        case .globe: c.oval(8, 8, 6.4, 6.4, q("b")); c.rect(4, 4, 4, 3, q("g")); c.rect(5, 7, 3, 2, q("g")); c.rect(10, 6, 4, 3, q("g")); c.rect(9, 10, 3, 3, q("g")); c.rect(4, 10, 2, 1, q("w")); c.rect(10, 4, 2, 1, q("w"))
        case .shield: c.rect(3, 3, 11, 6, q("b")); for j in 0..<6 { c.rect(3 + j, 9 + j, 11 - 2 * j, 1, q("b")) }; c.rect(8, 3, 1, 11, q("y")); c.rect(3, 6, 11, 1, q("y")); c.rect(4, 4, 3, 1, q("l"))
        case .sun: c.oval(8, 8, 3.8, 3.8, q("y")); for (x, y) in [(8, 1), (8, 14), (1, 8), (14, 8), (3, 3), (13, 3), (3, 13), (13, 13)] { c.rect(x, y, 2, 2, q("o")) }; c.rect(6, 6, 2, 1, q("w"))
        case .cart: c.rect(1, 3, 3, 1, q("A")); c.rect(4, 5, 11, 5, q("a")); c.rect(3, 3, 1, 8, q("A")); c.rect(4, 11, 10, 1, q("A")); for x in stride(from: 6, to: 15, by: 3) { c.rect(x, 5, 1, 5, q("A")) }; c.oval(6, 13.5, 1.2, 1.2, q("d")); c.oval(12, 13.5, 1.2, 1.2, q("d")); c.rect(6, 3, 3, 2, q("g")); c.rect(10, 3, 3, 2, q("r"))
        case .key: c.oval(5, 6, 3.6, 3.6, q("y")); c.oval(5, 6, 1.3, 1.3, q("k")); for i in 0..<7 { c.rect(7 + i, 8 + i * 4 / 5, 2, 2, q("Y")) }; c.rect(10, 12, 2, 2, q("Y")); c.rect(12, 13, 2, 2, q("Y"))
        case .hat: c.oval(8, 11, 7, 2.4, q("y")); c.rect(4, 5, 9, 6, q("y")); c.rect(4, 8, 9, 2, q("r")); c.rect(5, 5, 2, 2, q("w"))
        case .pants: c.rect(4, 2, 9, 5, q("b")); c.rect(4, 7, 4, 8, q("b")); c.rect(9, 7, 4, 8, q("b")); c.rect(4, 2, 9, 1, q("n")); c.rect(6, 4, 1, 9, q("l")); c.rect(12, 4, 1, 11, q("B"))
        case .glasses: for x in [4.0, 12.0] { c.oval(x, 8, 3.2, 3.2, q("d")); c.oval(x, 8, 2, 2, q("l")) }; c.rect(7, 7, 3, 1, q("d"))
        case .tree: c.rect(7, 10, 3, 5, q("n")); c.oval(8, 6, 5.6, 4.6, q("g")); c.oval(6.5, 4.8, 2.6, 1.8, q("y")); c.rect(5, 8, 7, 2, q("G"))
        default: break
        }
    }

    public func draw() -> PixelCanvas {
        var c = PixelCanvas(17, 17)
        if rows.isEmpty {
            shapes(&c); c.outline()
            if self == .bike { // thin lines, drawn after the outline so they stay thin
                let r = Icon.pal["r"]!, k = Icon.pal["k"]!
                c.line(4, 11, 7, 5, r); c.line(6, 6, 11, 6, r); c.line(11, 6, 8, 11, r); c.line(6, 6, 8, 11, r); c.line(11, 3, 12, 11, r); c.line(4, 11, 8, 11, r); c.rect(4, 4, 4, 1, k); c.rect(9, 2, 4, 1, k); c.rect(9, 3, 1, 1, k)
            }
            return c
        }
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

/// The land a trail crosses.
public enum TrailTheme: String, Codable, CaseIterable, Sendable, Identifiable {
    case meadow, blossom, autumn, snow, desert, beach, night, ember
    public var id: String { rawValue }
    public var title: String { switch self { case .night: "Starlight"; case .ember: "Ember hills"; default: rawValue.capitalized } }
    var season: Season? { switch self { case .meadow: .summer; case .blossom: .spring; case .autumn: .autumn; case .snow: .winter; default: nil } }
    /// Ground, its darker and lighter specks, then the path: plain, edge, walked.
    var land: (RGB, RGB, RGB, RGB, RGB, RGB)? {
        switch self {
        case .desert: (0xE8BE7C, 0xD6A562, 0xF4D69C, 0xC98F5A, 0xA06B42, 0xF7E3B8)
        case .beach: (0xF3DDA8, 0xE3C688, 0xFBEFC9, 0xD2A86C, 0xAE8450, 0xFFF6DA)
        case .night: (0x2C3560, 0x252C52, 0x3C4778, 0x5E6796, 0x1D2342, 0xA9B4E6)
        case .ember: (0x4A3038, 0x3B252D, 0x5F3F45, 0x7D5650, 0x291920, 0xF08A4A)
        default: nil
        }
    }
}

/// The shape of the path.
public enum TrailLayout: String, Codable, CaseIterable, Sendable, Identifiable {
    case winding, switchback, staircase, straight
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    var xs: [Int] {
        switch self {
        case .winding: [64, 128, 96, 60, 126, 100]
        case .switchback: [52, 140]
        case .staircase: [50, 78, 108, 138, 108, 78]
        case .straight: [84, 108]
        }
    }
}

/// The trail map: a tall scroll with one stop per chapter, first chapter at the bottom.
public enum TrailArt {
    public static let width = 192, step = 58, top = 50, bottom = 40
    public static func height(_ count: Int) -> Int { top + bottom + step * max(0, count - 1) }
    public static func stop(_ i: Int, of count: Int, _ layout: TrailLayout = .winding) -> (x: Int, y: Int) {
        (layout.xs[i % layout.xs.count], height(count) - bottom - i * step)
    }

    /// `reached` is how many chapters are done; the walked part of the path is brighter.
    public static func draw(_ area: Area, theme: TrailTheme? = nil, layout: TrailLayout = .winding, count: Int, reached: Int, bosses: Set<Int>, season now: Season) -> PixelCanvas {
        let season = theme?.season ?? now
        var look = HomesteadLook(season: season, light: .day); look.cabin = 1
        var p = Painter(look)
        let h = height(count), study = theme == nil && area == .study
        p.c = PixelCanvas(width, h)
        let land = theme?.land
        let g: (RGB, RGB, RGB) = land.map { ($0.0, $0.1, $0.2) } ?? (study ? (season == .winter ? (0xD5DDEE, 0xB9C5DF, 0xECF0FA) : (0x5F8A6A, 0x4C7259, 0x7BA680)) : p.ground)
        let path: (RGB, RGB, RGB) = land.map { ($0.3, $0.4, $0.5) } ?? p.dirt
        p.c.rect(0, 0, width, h, g.0)
        var r = Dice(count * 17 + area.rawValue.count + (theme?.rawValue.count ?? 0) * 31)
        for _ in 0..<(h * 4) { p.c.rect(r.int(width), r.int(h), 1 + r.int(2), 1, r.int(3) == 0 ? g.2 : g.1) }
        let pts = (0..<count).map { stop($0, of: count, layout) }
        backdrop(&p.c, theme, h, &r)
        // The path: a smooth curve through the stops
        func at(_ i: Int, _ f: Double) -> (Int, Int) {
            let a = pts[i], b = pts[i + 1], e = layout == .straight ? f : f * f * (3 - 2 * f)
            return (Int(Double(a.x) + Double(b.x - a.x) * e), Int(Double(a.y) + Double(b.y - a.y) * f))
        }
        for pass in 0..<2 { for i in 0..<max(0, count - 1) { for k in 0...96 {
            let (x, y) = at(i, Double(k) / 96), walked = i < reached
            if pass == 0 { p.c.oval(Double(x), Double(y), 7, 4, path.1) }
            else { p.c.oval(Double(x), Double(y), 5.4, 3, walked ? path.2 : path.0); if walked && k % 13 == 6 { p.c.rect(x - 1 + (k / 13 % 2) * 3, y, 2, 1, mix(path.1, 0x000000, 0.15)) } }
        } } }
        // Scenery stays clear of the path and the labels beside it
        for i in 0..<count {
            let s = pts[i], left = s.x > 90
            for k in 0..<3 {
                let edge = layout == .switchback ? 8 : 16
                let x = left ? 8 + r.int(edge) : 184 - r.int(edge), y = s.y - 8 + k * 17 - r.int(8)
                if y < 46 { continue }
                switch theme {
                case .desert: if k == 1 { rock(&p.c, x, y, snow: false) } else { cactus(&p.c, x, y, 12 + r.int(8)) }
                case .beach: if !left { if k == 1 { shell(&p.c, 154 + r.int(5), y, r.int(3)) } } else if k == 1 { shell(&p.c, x, y, r.int(3)) } else { palm(&p.c, x, y, 18 + r.int(8)) }
                case .night: if k != 1 { mushroom(&p.c, x, y, r.int(3)) } else { rock(&p.c, x, y, snow: false) }
                case .ember: if k == 1 { vent(&p.c, x, y) } else { rock(&p.c, x, y, snow: false) }
                default:
                    if theme == nil && area == .training && i >= 8 { rock(&p.c, x, y, snow: season == .winter || i > 10) }
                    else if study ? k != 1 : season == .winter { p.pine(x, y, 24 + r.int(10)) } else { p.tree(x, y, 9 + r.int(3), r.int(5)) }
                }
            }
            if i % 2 == 0, land == nil { p.bush(left ? 30 : 160, s.y + 22, i) }
        }
        // Stops
        for i in 0..<count {
            let (x, y) = pts[i], done = i < reached, now = i == reached, boss = bosses.contains(i)
            let rad = boss ? 11.0 : 8.0
            if theme == .night, done || now { p.c.oval(Double(x), Double(y) + 1, rad + 4, rad * 0.8 + 4, mix(g.0, done ? 0x9CF0A8 : 0xFFD977, 0.28)) }
            p.c.oval(Double(x), Double(y) + 3, rad + 1, rad * 0.8 + 1, Villager.ink)
            p.c.oval(Double(x), Double(y) + 2, rad, rad * 0.8, done ? 0x3E7538 : now ? 0xB84A20 : 0x6E625E)
            p.c.oval(Double(x), Double(y), rad, rad * 0.8, done ? 0x6DB356 : now ? 0xF28A3C : 0xB5A8A0)
            p.c.oval(Double(x) - 1, Double(y) - 1, rad * 0.6, rad * 0.42, done ? 0x8FCB74 : now ? 0xFFB057 : 0xCABFB6)
            if done && !boss { p.c.art(x - 4, y - 4, ["       k", "      k ", "k    k  ", " k  k   ", "  kk    "], ["k": 0xFFFFFF]) }
        }
        return p.c
    }

    /// Large shapes that sit under the path.
    private static func backdrop(_ c: inout PixelCanvas, _ theme: TrailTheme?, _ h: Int, _ r: inout Dice) {
        switch theme {
        case .desert: for y in stride(from: 20, to: h, by: 34) { for x in 0..<width { let d = Int(4 * sin(Double(x) / 22 + Double(y))); c.rect(x, y + d, 1, 2, 0xDDB06C); c.rect(x, y + d + 2, 1, 1, 0xF7DDA6) } }
        case .beach:
            for y in 0..<h { let w = 26 + Int(7 * sin(Double(y) / 19) + 4 * sin(Double(y) / 7)); for side in 0..<1 { let x = side == 0 ? width - w : 0; c.rect(x, y, w, 1, 0x4FA6C4); c.rect(x + 7, y, w - 7, 1, 0x3A8AB0); c.rect(x, y, 3, 1, 0xEAF7F7) } }
            for _ in 0..<(h / 9) { c.rect(width - 16 + r.int(12), r.int(h), 4, 1, 0x8FD0E0) }
        case .night: for _ in 0..<(h / 3) { let x = r.int(width), y = r.int(h), k = r.int(5); c.dot(x, y, k == 0 ? 0xFFE9A8 : 0x7C88C4); if k == 0 { c.dot(x + 1, y, 0xB9A46E); c.dot(x, y + 1, 0xB9A46E) } }
        case .ember: for _ in 0..<(h / 26) { var x = r.int(width), y = r.int(h); for _ in 0..<18 { c.rect(x, y, 2, 1, 0xE8622B); c.dot(x, y + 1, 0x8E3324); x += r.int(3) - 1; y += r.int(2) } }
        default: break
        }
    }
    static func cactus(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ h: Int) {
        var s = PixelCanvas(17, h + 2)
        s.rect(6, 1, 5, h, 0x4F8F55); s.rect(6, 1, 2, h, 0x73B06A); s.rect(1, h / 3, 3, 6, 0x4F8F55); s.rect(2, h / 3 + 4, 5, 3, 0x4F8F55); s.rect(13, h / 4, 3, 6, 0x4F8F55); s.rect(10, h / 4 + 4, 5, 3, 0x4F8F55); s.rect(7, 0, 3, 1, 0xF2789A); s.outline(Villager.ink)
        c.oval(Double(x), Double(y), 8, 2, 0xC99556); c.blit(s, x - 8, y - h)
    }
    static func palm(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ h: Int) {
        var s = PixelCanvas(27, h + 10)
        for j in 0..<h { s.rect(12 + j * j / (h * 6), 8 + j, 3, 1, j % 4 == 0 ? 0x7A4B30 : 0xA9733F) }
        for (dx, dy) in [(-11, 3), (-8, -4), (0, -6), (8, -4), (11, 3)] { for k in 0...10 { let f = Double(k) / 10; s.rect(13 + Int(Double(dx) * f), 8 + Int(Double(dy) * f + 5 * f * f), 3, 2, k % 2 == 0 ? 0x4C9A52 : 0x6DB85F) } }
        s.rect(11, 9, 2, 2, 0x6B4430); s.rect(15, 9, 2, 2, 0x6B4430); s.outline(Villager.ink)
        c.oval(Double(x), Double(y) + 1, 8, 2, 0xDCC084); c.blit(s, x - 13, y - h - 8)
    }
    static func shell(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ k: Int) {
        var s = PixelCanvas(11, 9); let q: RGB = [0xF6B8C8, 0xF7C948, 0xFFFFFF][k]
        s.oval(5, 5, 3.6, 2.8, q); s.rect(4, 7, 3, 1, q); for i in [3, 5, 7] { s.rect(i, 3, 1, 4, mix(q, 0x8A5532, 0.3)) }; s.outline(Villager.ink); c.blit(s, x - 5, y - 8)
    }
    static func mushroom(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ k: Int) {
        let glow: RGB = [0x7CE0D0, 0xC79AF0, 0xF2A1C0][k]
        c.oval(Double(x), Double(y) - 7, 13, 9, mix(0x2C3560, glow, 0.18))
        var s = PixelCanvas(19, 17); s.rect(8, 8, 3, 7, 0xE8E2F4); s.oval(9, 7, 7, 4.4, glow); s.rect(2, 8, 15, 1, mix(glow, 0x20264A, 0.35)); for (a, b) in [(6, 5), (10, 4), (13, 7)] { s.rect(a, b, 2, 1, 0xFFFFFF) }; s.outline(0x161B36); c.blit(s, x - 9, y - 15)
    }
    static func vent(_ c: inout PixelCanvas, _ x: Int, _ y: Int) {
        var s = PixelCanvas(19, 15); for j in 0..<9 { s.rect(9 - 3 - j * 5 / 9, 5 + j, 7 + j * 10 / 9, 1, j % 3 == 2 ? 0x5A3B42 : 0x6E4A50) }; s.rect(6, 4, 7, 2, 0xF7A03C); s.rect(7, 2, 2, 2, 0xF7C948); s.rect(10, 1, 2, 3, 0xF7C948); s.outline(0x20131A); c.blit(s, x - 9, y - 13)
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
