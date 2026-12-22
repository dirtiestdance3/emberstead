import Foundation
import EmbersteadCore

/// Writes the pixel art to PNG files: `swift run ArtPreview out/`
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "out")
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

/// Minimal PNG writer using uncompressed deflate blocks.
func png(_ c: PixelCanvas) -> Data {
    var table = [UInt32](repeating: 0, count: 256)
    for i in 0..<256 { var k = UInt32(i); for _ in 0..<8 { k = k & 1 == 1 ? 0xEDB8_8320 ^ (k >> 1) : k >> 1 }; table[i] = k }
    func be(_ v: UInt32) -> [UInt8] { [UInt8(v >> 24), UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)] }
    func chunk(_ t: String, _ d: [UInt8]) -> [UInt8] {
        let body = Array(t.utf8) + d
        var crc: UInt32 = 0xFFFF_FFFF
        for b in body { crc = table[Int((crc ^ UInt32(b)) & 255)] ^ (crc >> 8) }
        return be(UInt32(d.count)) + body + be(crc ^ 0xFFFF_FFFF)
    }
    var raw: [UInt8] = []; raw.reserveCapacity(c.h * (c.w * 4 + 1))
    for y in 0..<c.h { raw.append(0); for x in 0..<c.w { let p = c.px[y * c.w + x]; raw += [UInt8(p & 255), UInt8(p >> 8 & 255), UInt8(p >> 16 & 255), UInt8(p >> 24)] } }
    var z: [UInt8] = [0x78, 0x01]; var i = 0
    while i < raw.count {
        let n = min(65535, raw.count - i)
        z += [i + n == raw.count ? 1 : 0, UInt8(n & 255), UInt8(n >> 8), UInt8(~n & 255), UInt8((~n >> 8) & 255)] + raw[i..<(i + n)]; i += n
    }
    var a: UInt32 = 1, b: UInt32 = 0
    for v in raw { a = (a + UInt32(v)) % 65521; b = (b + a) % 65521 }
    z += be(b << 16 | a)
    return Data([137, 80, 78, 71, 13, 10, 26, 10] + chunk("IHDR", be(UInt32(c.w)) + be(UInt32(c.h)) + [8, 6, 0, 0, 0]) + chunk("IDAT", z) + chunk("IEND", []))
}
func save(_ c: PixelCanvas, _ name: String, _ k: Int = 1) throws { try png(c.scaled(k)).write(to: out.appendingPathComponent(name + ".png")) }

var sheet = PixelCanvas(28 * 8, 38 * 5, fill: 0xF8E6CB)
var n = 0
func put(_ l: Look, cheer: Bool = false, frame: Int = 0) { sheet.blit(Villager.draw(l, frame: frame, cheer: cheer), n % 8 * 28 + 1, n / 8 * 38 + 1); n += 1 }
for (i, h) in HairStyle.allCases.enumerated() { put(Look(build: Build.allCases[i % 3], skin: i % 6, hair: h, hairColor: i, top: "tee", bottom: "denim")) }
for (i, t) in Shop.items.filter({ $0.slot == .top }).enumerated() { put(Look(build: Build.allCases[i % 3], skin: i % 6, hair: HairStyle.allCases[i % 6], hairColor: (i + 3) % 8, top: t.value, bottom: ["denim", "brown", "black", "shorts", "plaid"][i % 5])) }
for (i, t) in Shop.items.filter({ $0.slot == .hat }).enumerated() { put(Look(build: Build.allCases[i % 3], skin: i % 6, hair: HairStyle.allCases[i % 6], hairColor: (i + 1) % 8, top: "vest", bottom: "brown", hat: t.value)) }
put(.defaultCoach)
for (i, t) in Shop.items.filter({ $0.slot == .extra }).enumerated() { put(Look(build: Build.allCases[i % 3], skin: i % 6, hair: HairStyle.allCases[i % 6], hairColor: (i + 5) % 8, top: "flannel", bottom: "denim", extra: t.value)) }
put(.defaultPlayer); put(.defaultPlayer, cheer: true); put(.defaultCoach, cheer: true)
try save(sheet, "villagers", 5)

func scene(_ season: Season, _ light: Light, _ n: Int, wilt: Int = 0, deco: Bool = false) -> PixelCanvas {
    var l = HomesteadLook(season: season, light: light)
    l.cabin = min(3, n * 3 / 4); l.wilt = wilt; l.streak = n * 6
    for a in Area.earning { l.growth[a] = n }
    if deco { l.decorations = Set(Shop.items.filter { $0.slot == .decoration }.map(\.value)) }
    return Homestead(l).frame(9, player: .defaultPlayer, coach: .defaultCoach)
}
var scenes = PixelCanvas(196 * 4, 292 * 2)
for (i, c) in [scene(.winter, .day, 0), scene(.winter, .night, 2), scene(.autumn, .dusk, 3), scene(.autumn, .day, 5, deco: true),
               scene(.spring, .dawn, 4), scene(.summer, .day, 5), scene(.summer, .night, 5, deco: true), scene(.winter, .dawn, 3, wilt: 3)].enumerated() {
    scenes.blit(c, i % 4 * 196, i / 4 * 292)
}
try save(scenes, "scenes", 2)

var icons = PixelCanvas(20 * 10, 20 * 7, fill: 0xF8E6CB)
for (i, k) in Icon.allCases.enumerated() { icons.blit(k.draw(), i % 10 * 20 + 1, i / 10 * 20 + 1) }
try save(icons, "icons", 5)
let bossIDs = ["giant", "warden", "tangle", "beast", "cloud", "watcher", "locksmith", "keeper"]
var bosses = PixelCanvas(48 * 9, 48, fill: 0xF8E6CB)
for (i, b) in bossIDs.enumerated() { bosses.blit(BossArt.draw(b), i * 48 + 2, 2) }
bosses.blit(BossArt.draw("giant", defeated: true), 8 * 48 + 2, 2)
try save(bosses, "bosses", 3)
var maps = PixelCanvas(196 * 9, 350)
for (i, t) in ([nil] + TrailTheme.allCases.map { Optional($0) }).enumerated() {
    maps.blit(TrailArt.draw(.training, theme: t, layout: TrailLayout.allCases[i % 4], count: 5, reached: 2, bosses: [4], season: .winter), i * 196, 0)
}
try save(maps, "maps", 1)
try save(AppIconArt.draw(), "appicon", 16)
let hb = Homestead.banner
try save(scene(.winter, .night, 1).cropped(hb.x, hb.y, hb.w, hb.h), "banner", 5)
try save(scene(.autumn, .day, 4, deco: true), "zoom", 4)

// The opening, as a strip of moments: phone shape on top, a wide window below.
var strip = PixelCanvas(9 * 136, 288 + 3 * 150)
for (row, light) in [Light.day, .dusk, .night, .dawn].enumerated() {
    var l = HomesteadLook(season: [.summer, .autumn, .winter, .spring][row], light: light); l.cabin = [2, 1, 0, 3][row]
    let d = Descent(l), home = Homestead(l).frame(0, player: .defaultPlayer, coach: .defaultCoach)
    for i in 0..<(row == 0 ? 9 : 6) {
        let f = Double(i) / Double(row == 0 ? 8 : 5)
        if row == 0 { strip.blit(d.frame(fall: f, tick: f * 3, width: 132, height: 288, home: home), i * 136, 0) }
        else { strip.blit(d.frame(fall: f, tick: f * 3, width: 192, height: 146, home: home), i * 200, 288 + 4 + (row - 1) * 150) }
    }
}
try save(strip, "descent", 1)

for t in Chiptune.Track.allCases { try Chiptune.wav(t).write(to: out.appendingPathComponent("\(t.rawValue).wav")) }

// Bright to cold, in each season, with something growing in every plot.
var decline = PixelCanvas(4 * 196, 4 * 292)
for (row, season) in Season.allCases.enumerated() { for g in 0..<4 {
    var l = HomesteadLook(season: season, light: [.day, .dusk, .day, .night][row]); l.cabin = [2, 1, 3, 2][row]; l.streak = g == 0 ? 20 : 0; l.wilt = g
    for a in Area.earning { l.growth[a] = 4 }
    l.plots = [.init(crop: "crop.carrot", stage: 3, wet: false), .init(crop: "crop.pumpkin", stage: 2, wet: true), .init(crop: "crop.radish", stage: 1, wet: false), nil]
    decline.blit(Homestead(l).frame(9, player: .defaultPlayer, coach: .defaultCoach), g * 196, row * 292)
} }
try save(decline, "decline", 2)
var book = PixelCanvas(22 * 10, 44, fill: 0xFFF5DF)
for (i, f) in Cottage.finds.enumerated() { book.blit(FindArt.draw(f.id), i % 10 * 22 + 1, i / 10 * 22 + 1) }
try save(book, "book", 6)

// Reaching a goal, moment by moment: phone shape above, a wide window below.
var end = PixelCanvas(9 * 136, 292 + 150)
var trophy = HomesteadLook(season: .summer, light: .day); trophy.cabin = 2; trophy.streak = 20; trophy.monuments = ["jar", "run", "study", "heart", "trophy"]
for a in Area.earning { trophy.growth[a] = 4 }
var won = Sample.trails[0]; won.icon = "trophy"; won.theme = .blossom
let finale = Finale(won, look: trophy, season: .spring)
for (i, t) in [0.3, 1.6, 3.1, 4.0, 4.8, 5.5, 5.9, 6.8, 8.6].enumerated() {
    end.blit(finale.frame(t, width: 132, height: 288, player: .defaultPlayer, coach: .defaultCoach), i * 136, 0)
    if i % 2 == 0 { end.blit(finale.frame(t, width: 192, height: 146, player: .defaultPlayer, coach: .defaultCoach), i / 2 * 200, 294) }
}
try save(end, "finale", 1)
var yard = PixelCanvas(4 * 196, 288)
for i in 0..<4 { var l = trophy; l.season = Season.allCases[i]; l.cabin = i; l.light = [.day, .dusk, .day, .night][i]; yard.blit(Homestead(l).frame(5, player: .defaultPlayer, coach: .defaultCoach), i * 196, 0) }
try save(yard, "statues", 2)
for (i, s) in Chiptune.Sound.all.enumerated() { try Chiptune.wav(s).write(to: out.appendingPathComponent("sound\(i).wav")) }
