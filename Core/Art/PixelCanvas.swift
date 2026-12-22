import Foundation

public typealias RGB = UInt32

/// A small software canvas. All the art is drawn into one of these and scaled up
/// without smoothing, so every device shows exactly the same pixels.
public struct PixelCanvas: Sendable {
    public let w: Int, h: Int
    /// 0xAABBGGRR, which is RGBA in memory.
    public var px: [UInt32]

    public init(_ w: Int, _ h: Int, fill: RGB? = nil) {
        self.w = w; self.h = h
        px = Array(repeating: fill.map(PixelCanvas.pack) ?? 0, count: w * h)
    }
    /// 0xRRGGBB to an opaque pixel.
    @inline(__always) public static func pack(_ c: RGB) -> UInt32 {
        0xFF00_0000 | (c & 0xFF) << 16 | (c & 0xFF00) | (c >> 16 & 0xFF)
    }
    @inline(__always) static func unpack(_ p: UInt32) -> (Int, Int, Int) { (Int(p & 0xFF), Int(p >> 8 & 0xFF), Int(p >> 16 & 0xFF)) }
    @inline(__always) static func pack(_ r: Int, _ g: Int, _ b: Int) -> UInt32 {
        0xFF00_0000 | UInt32(max(0, min(255, b))) << 16 | UInt32(max(0, min(255, g))) << 8 | UInt32(max(0, min(255, r)))
    }

    @inline(__always) public mutating func dot(_ x: Int, _ y: Int, _ c: RGB) {
        if x >= 0, y >= 0, x < w, y < h { px[y * w + x] = PixelCanvas.pack(c) }
    }
    public func has(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < w && y < h && px[y * w + x] >> 24 != 0 }
    public mutating func rect(_ x: Int, _ y: Int, _ ww: Int, _ hh: Int, _ c: RGB) {
        guard ww > 0, hh > 0 else { return }
        for j in y..<(y + hh) { for i in x..<(x + ww) { dot(i, j, c) } }
    }
    public mutating func clear(_ x: Int, _ y: Int, _ ww: Int = 1, _ hh: Int = 1) {
        for j in y..<(y + hh) { for i in x..<(x + ww) where i >= 0 && j >= 0 && i < w && j < h { px[j * w + i] = 0 } }
    }
    public mutating func oval(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: RGB) {
        guard rx > 0, ry > 0 else { return }
        for j in Int((cy - ry).rounded(.down))...Int((cy + ry).rounded(.up)) {
            for i in Int((cx - rx).rounded(.down))...Int((cx + rx).rounded(.up)) {
                let dx = (Double(i) - cx) / rx, dy = (Double(j) - cy) / ry
                if dx * dx + dy * dy <= 1 { dot(i, j, c) }
            }
        }
    }
    public mutating func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGB) {
        let n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in 0...n { dot(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, c) }
    }
    public mutating func blit(_ s: PixelCanvas, _ x: Int, _ y: Int, flip: Bool = false) {
        for j in 0..<s.h where y + j >= 0 && y + j < h {
            for i in 0..<s.w {
                let p = s.px[j * s.w + (flip ? s.w - 1 - i : i)]
                let tx = x + i
                if p >> 24 != 0, tx >= 0, tx < w { px[(y + j) * w + tx] = p }
            }
        }
    }
    /// Puts a dark edge around everything drawn so far.
    public mutating func outline(_ c: RGB = 0x3A2226) {
        let src = self
        for y in 0..<h { for x in 0..<w where !src.has(x, y) {
            if src.has(x - 1, y) || src.has(x + 1, y) || src.has(x, y - 1) || src.has(x, y + 1) { dot(x, y, c) }
        } }
    }
    public func cropped(_ x: Int, _ y: Int, _ ww: Int, _ hh: Int) -> PixelCanvas {
        var c = PixelCanvas(ww, hh)
        for j in 0..<hh { for i in 0..<ww where x + i < w && y + j < h && x + i >= 0 && y + j >= 0 { c.px[j * ww + i] = px[(y + j) * w + x + i] } }
        return c
    }
    public func scaled(_ k: Int) -> PixelCanvas {
        var c = PixelCanvas(w * k, h * k)
        for j in 0..<h * k { for i in 0..<w * k { c.px[j * w * k + i] = px[j / k * w + i / k] } }
        return c
    }
    /// Draws rows of characters, looking each one up in a palette. Spaces and dots are clear.
    public mutating func art(_ x: Int, _ y: Int, _ rows: [String], _ pal: [Character: RGB]) {
        for (j, r) in rows.enumerated() { for (i, ch) in r.enumerated() { if let c = pal[ch] { dot(x + i, y + j, c) } } }
    }
}

/// Repeatable randomness, so a tree looks the same in every frame.
struct Dice {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(bitPattern: Int64(seed)) &* 0x9E37_79B9_7F4A_7C15 ^ 0xD1B5_4A32_D192_ED03; _ = next(); _ = next() }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
    mutating func unit() -> Double { Double(next() % 10_000) / 10_000 }
}

func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
    func ch(_ s: UInt32) -> UInt32 {
        let x = Double(a >> s & 0xFF), y = Double(b >> s & 0xFF)
        return UInt32(max(0, min(255, (x + (y - x) * t).rounded()))) << s
    }
    return ch(16) | ch(8) | ch(0)
}
