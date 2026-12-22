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

var icons = PixelCanvas(20 * 10, 20 * 3, fill: 0xF8E6CB)
for (i, k) in Icon.allCases.enumerated() { icons.blit(k.draw(), i % 10 * 20 + 1, i / 10 * 20 + 1) }
try save(icons, "icons", 5)
let bossIDs = ["giant", "warden", "tangle", "beast", "cloud", "watcher", "locksmith", "keeper"]
var bosses = PixelCanvas(48 * 9, 48, fill: 0xF8E6CB)
for (i, b) in bossIDs.enumerated() { bosses.blit(BossArt.draw(b), i * 48 + 2, 2) }
bosses.blit(BossArt.draw("giant", defeated: true), 8 * 48 + 2, 2)
try save(bosses, "bosses", 3)
var maps = PixelCanvas(196 * 3, 740)
for (i, t) in Story.trails.enumerated() {
    let b = Set(t.chapters.indices.filter { t.chapters[$0].boss != nil })
    maps.blit(TrailArt.draw(t.scenery, count: t.chapters.count, reached: 2 + i, bosses: b, season: i == 2 ? .autumn : .winter), i * 196, 0)
}
try save(maps, "maps", 2)
try save(AppIconArt.draw(), "appicon", 16)
let hb = Homestead.banner
try save(scene(.winter, .night, 1).cropped(hb.x, hb.y, hb.w, hb.h), "banner", 5)
try save(scene(.autumn, .day, 4, deco: true), "zoom", 4)
