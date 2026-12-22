import Foundation

/// The app's own music, written as notes and played by a tiny 8-bit synthesizer: two pulse
/// voices, a stepped triangle for bass, a soft arpeggio and noise for drums. Nothing is
/// recorded or sampled, so the whole soundtrack is this file.
public struct Chiptune: Sendable {
    public enum Track: String, CaseIterable, Sendable {
        /// Slow and drifting, for the clouds, setting up and dreaming up goals.
        case clouds
        /// Bright and walking pace, for getting on with the day.
        case onward
        /// Low and sparse, for when the cottage has been let go.
        case embers
        public var title: String { switch self { case .clouds: "Above the Clouds"; case .onward: "Onward"; case .embers: "Low Embers" } }
    }

    public static let rate = 44_100

    struct Voice {
        enum Kind { case pulse(duty: Double), triangle }
        var kind: Kind, volume: Double
        /// Seconds to fade in and out, and how much of the note's end is left open.
        var attack = 0.006, release = 0.05, hold = 0.9
        var vibrato = 0.0, decay = 0.0
    }
    struct Hit { var at: Double, kind: Character }

    /// The finished loop, from -1 to 1. Its end runs straight into its beginning.
    public static func render(_ track: Track) -> [Float] {
        var mix: Mixer
        switch track {
        case .clouds, .embers:
            let low = track == .embers
            mix = Mixer(bpm: low ? 70 : 76, bars: 16)
            let chords = low ? ["A C E G", "F A C E", "D F A C", "E G B D", "A C E G", "D F A C", "E G B D", "A C E G",
                                "F A C E", "C E G B", "D F A C", "E G B D", "F A C E", "D F A C", "E G B D", "A C E G"] : ["C E G B", "A C E G", "F A C E", "G B D E", "E G B D", "A C E G", "D F A C", "G C D F",
                          "F A C E", "E G B D", "D F A C", "C E G B", "F A C E", "G B D G", "C E G B", "G C D G"]
            let melody = low ? """
            E5 4 C5 4 | A4 6 C5 2 | F5 4 E5 2 D5 2 | E5 8 | C5 4 E5 4 | D5 6 C5 2 | B4 4 G4 4 | A4 6 - 2 |
            A4 4 C5 4 | G5 6 E5 2 | F5 4 D5 4 | B4 8 | C5 4 A4 4 | D5 4 F5 2 E5 2 | B4 4 D5 4 | A4 6 - 2
            """ : """
            E5 4 G5 4 | C6 6 B5 2 | A5 4 G5 2 E5 2 | D5 8 | E5 4 G5 4 | A5 6 G5 2 | F5 4 E5 2 D5 2 | D5 4 - 4 |
            A5 4 C6 4 | B5 6 G5 2 | A5 4 F5 2 A5 2 | G5 8 | A5 2 C6 2 E6 4 | D6 4 B5 4 | C6 8 | G5 4 - 4
            """
            mix.line(melody, Voice(kind: .pulse(duty: 0.5), volume: 0.17, attack: 0.05, release: 0.35, hold: 0.96, vibrato: 0.004))
            // A slow, rocking arpeggio: up through the chord and back.
            for (i, c) in chords.enumerated() {
                let n = notes(c, from: 60)
                for (k, j) in [0, 1, 2, 3, 2, 3, 2, 1].enumerated() { mix.note(n[j], at: Double(i * 8 + k), length: 1, Voice(kind: .pulse(duty: 0.25), volume: 0.055, attack: 0.01, release: 0.25, hold: 0.9, decay: 3)) }
                let bass = n[0] - 24
                mix.note(bass, at: Double(i * 8), length: 5, Voice(kind: .triangle, volume: 0.26, attack: 0.03, release: 0.25, hold: 0.95))
                mix.note(bass + 7, at: Double(i * 8 + 5), length: 3, Voice(kind: .triangle, volume: 0.2, attack: 0.03, release: 0.25, hold: 0.95))
                // A high twinkle at the turn of every second bar.
                if i % 2 == 1, track == .clouds { mix.note(n[3] + 24, at: Double(i * 8 + 6), length: 1, Voice(kind: .pulse(duty: 0.125), volume: 0.03, release: 0.4, decay: 4)) }
            }
            mix.echo(delay: 1.5, amount: 0.38)
            mix.soften(cutoff: low ? 2400 : 3600)

        case .onward:
            mix = Mixer(bpm: 126, bars: 32)
            let a = "D5 2 G5 2 B5 3 A5 1 | A5 2 F#5 2 D5 4 | E5 2 G5 2 B5 2 A5 1 G5 1 | G5 2 E5 2 C5 2 E5 2 | D5 2 G5 2 B5 3 C6 1 | D6 2 A5 2 F#5 2 A5 2 |"
            let first = " G5 3 E5 1 G5 2 A5 2 | F#5 2 E5 1 F#5 1 A5 4 |", home = " C6 2 B5 2 A5 2 F#5 2 | G5 6 - 2 |"
            let b = "B5 3 A5 1 G5 2 E5 2 | G5 3 E5 1 C5 4 | D5 2 E5 1 G5 1 B5 4 | A5 2 B5 1 A5 1 F#5 4 | B5 3 A5 1 G5 2 B5 2 | C6 3 B5 1 A5 2 G5 2 | A5 2 C6 2 E6 3 D6 1 | D6 4 A5 2 F#5 2 |"
            mix.line(a + first + a + home + b + a + home, Voice(kind: .pulse(duty: 0.25), volume: 0.17, attack: 0.004, release: 0.06, hold: 0.86, vibrato: 0.003, decay: 0.8))
            // A second voice joins below the tune from the middle on.
            let low = "B4 4 G4 4 | E4 4 G4 4 | B4 4 D5 4 | F#4 4 A4 4 | G4 4 B4 4 | E4 4 G4 4 | E5 4 C5 4 | F#4 4 A4 4 | B4 4 D5 4 | F#4 4 A4 4 | G4 4 E4 4 | E4 4 G4 4 | B4 4 D5 4 | A4 4 F#4 4 | C5 4 A4 4 | B4 6 - 2"
            mix.line(low, from: 16, Voice(kind: .pulse(duty: 0.5), volume: 0.075, attack: 0.01, release: 0.08, hold: 0.9))
            let verse = ["G B D", "D F# A", "E G B", "C E G", "G B D", "D F# A", "C E G", "D F# A"], turn = ["G B D", "D F# A", "E G B", "C E G", "G B D", "D F# A", "C F# A", "G B D"], bridge = ["E G B", "C E G", "G B D", "D F# A", "E G B", "C E G", "A C E", "D F# A"]
            for (i, c) in (verse + turn + bridge + turn).enumerated() {
                let n = notes(c, from: 60), at = Double(i * 8), low = notes(c, from: 36)[0]
                for k in 0..<16 { mix.note(n[k % 3] + (k % 6 >= 3 ? 12 : 0), at: at + Double(k) / 2, length: 0.5, Voice(kind: .pulse(duty: 0.125), volume: k % 4 == 0 ? 0.045 : 0.03, release: 0.03, hold: 0.7, decay: 6)) }
                for (k, step) in [0, 12, 0, 12, 0, 12, 7, 12].enumerated() { mix.note(low + step, at: at + Double(k), length: 1, Voice(kind: .triangle, volume: 0.27, release: 0.03, hold: 0.72)) }
                let fill = i % 8 == 7
                for k in 0..<8 {
                    if k == 0 || k == 4 || (k == 7 && i % 2 == 1) { mix.hit("k", at: at + Double(k)) }
                    if k == 2 || k == 6 || (fill && k >= 5) { mix.hit("s", at: at + Double(k)) }
                    if i >= 8 || k % 2 == 1 { mix.hit("h", at: at + Double(k)) }
                }
            }
            mix.echo(delay: 1.5, amount: 0.18)
            mix.soften(cutoff: 6500)
        }
        return mix.finish()
    }

    /// The loop as a 16-bit mono WAV file.
    public static func wav(_ track: Track) -> Data {
        let s = render(track), bytes = s.count * 2
        var d = Data(capacity: bytes + 44)
        func u32(_ v: Int) { for k in 0..<4 { d.append(UInt8(v >> (8 * k) & 255)) } }
        func u16(_ v: Int) { d.append(UInt8(v & 255)); d.append(UInt8(v >> 8 & 255)) }
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + bytes); d.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(1); u32(rate); u32(rate * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(bytes)
        var pcm = [Int16](); pcm.reserveCapacity(s.count)
        for v in s { pcm.append(Int16(max(-1, min(1, v)) * 32_000).littleEndian) }
        pcm.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }
    /// Changes when the music does, so an old cached copy isn't played.
    public static let edition = 1

    // MARK: Notes

    static let names = ["C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11]
    static func pitch(_ s: Substring) -> Int? {
        guard let o = s.last?.wholeNumberValue, let n = names[String(s.dropLast())] else { return nil }
        return 12 * (o + 1) + n
    }
    /// The notes of a chord, each one above the last.
    static func notes(_ chord: String, from low: Int) -> [Int] {
        var out: [Int] = []
        for n in chord.split(separator: " ") {
            var p = low + names[String(n)]!
            while let l = out.last, p <= l { p += 12 }
            out.append(p)
        }
        return out
    }

    struct Mixer {
        /// Samples per eighth note.
        let eighth: Double
        var buf: [Double]
        init(bpm: Double, bars: Int) {
            eighth = 60 / bpm / 2 * Double(Chiptune.rate)
            buf = Array(repeating: 0, count: Int(eighth * Double(bars * 8)))
        }

        /// "E5 4 G5 4 |": a note and its length in eighths. A dash is a rest.
        mutating func line(_ text: String, from bar: Int = 0, _ v: Voice) {
            var at = Double(bar * 8)
            let t = text.split(whereSeparator: { $0 == " " || $0 == "|" || $0.isNewline })
            for i in stride(from: 0, to: t.count - 1, by: 2) {
                let n = Double(t[i + 1])!
                if let p = Chiptune.pitch(t[i]) { note(p, at: at, length: n, v) }
                at += n
            }
        }

        mutating func note(_ pitch: Int, at: Double, length: Double, _ v: Voice) {
            let f = 440 * pow(2, Double(pitch - 69) / 12), rate = Double(Chiptune.rate)
            let start = Int(at * eighth), body = length * eighth * v.hold, tail = v.release * rate, total = Int(body + tail), n = buf.count
            var phase = 0.0
            for i in 0..<total {
                let t = Double(i) / rate
                // Vibrato eases in on long notes, the way a player would.
                let bend = v.vibrato > 0 && t > 0.25 ? 1 + v.vibrato * min(1, (t - 0.25) * 3) * sin(2 * .pi * 5.2 * t) : 1
                let dt = f * bend / rate
                phase += dt; if phase >= 1 { phase -= 1 }
                var s: Double
                switch v.kind {
                case .pulse(let duty):
                    // Rounded corners at each jump keep high notes from sounding harsh.
                    s = (phase < duty ? 1 : -1) + Mixer.corner(phase, dt) - Mixer.corner((phase + 1 - duty).truncatingRemainder(dividingBy: 1), dt)
                    s -= 2 * duty - 1
                case .triangle:
                    let x = 4 * abs(phase - 0.5) - 1
                    s = (x * 7.5).rounded() / 7.5 // sixteen steps, like the old hardware
                }
                var e = min(1, t / v.attack)
                if v.decay > 0 { e *= 0.35 + 0.65 * exp(-v.decay * t) }
                if Double(i) > body { let r = 1 - (Double(i) - body) / tail; e *= r * r }
                buf[(start + i) % n] += s * e * v.volume
            }
        }
        static func corner(_ p: Double, _ dt: Double) -> Double {
            if p < dt { let x = p / dt; return x + x - x * x - 1 }
            if p > 1 - dt { let x = (p - 1) / dt; return x * x + x + x + 1 }
            return 0
        }

        mutating func hit(_ kind: Character, at: Double) {
            let rate = Double(Chiptune.rate), start = Int(at * eighth), n = buf.count
            var r = Dice(Int(at * 10) + Int(kind.asciiValue!)), held = 0.0, phase = 0.0
            let (len, vol): (Double, Double) = kind == "k" ? (0.13, 0.34) : kind == "s" ? (0.11, 0.13) : (0.035, 0.045)
            for i in 0..<Int(len * rate) {
                let t = Double(i) / rate, e = pow(1 - t / len, 2)
                if i % (kind == "h" ? 2 : 5) == 0 { held = r.unit() * 2 - 1 }
                var s = held
                if kind == "k" { phase += (45 + 110 * exp(-t * 34)) / rate; s = sin(2 * .pi * phase) }
                if kind == "s" { phase += 185 / rate; s = held * 0.8 + sin(2 * .pi * phase) * 0.4 * exp(-t * 30) }
                buf[(start + i) % n] += s * e * vol
            }
        }

        /// Repeats fading into the distance. It goes round the loop, so the end echoes into the start.
        mutating func echo(delay: Double, amount: Double) {
            let d = Int(delay * eighth), n = buf.count, dry = buf
            var gain = amount
            for k in 1...4 { for i in 0..<n { buf[(i + d * k) % n] += dry[i] * gain }; gain *= amount }
        }
        /// Takes the edge off the top, running twice round so the loop point is smooth.
        mutating func soften(cutoff: Double) {
            let a = 1 - exp(-2 * .pi * cutoff / Double(Chiptune.rate))
            var y = 0.0, z = 0.0
            for pass in 0..<2 { for i in buf.indices { y += a * (buf[i] - y); z += a * (y - z); if pass == 1 { buf[i] = z } } ; if pass == 0 { continue } }
        }
        func finish() -> [Float] {
            let mean = buf.reduce(0, +) / Double(buf.count), peak = buf.reduce(0) { max($0, abs($1 - mean)) }
            // Both tracks end up equally loud, and never close to clipping.
            let loud = (buf.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(buf.count)).squareRoot()
            let gain = min(0.82 / peak, 0.15 / loud)
            return buf.map { Float(($0 - mean) * gain) }
        }
    }
}
