import Foundation

/// JSON that keeps its key order and knows which line everything came from. Reading is
/// forgiving: comments, trailing commas and curly quotes are fine, because people and
/// text editors produce them.
public indirect enum JSONText: Hashable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSONText]), object([Field])

    public struct Field: Hashable, Sendable {
        public var key: String, value: JSONText
        public init(_ key: String, _ value: JSONText) { self.key = key; self.value = value }
    }
    public subscript(_ key: String) -> JSONText? {
        if case .object(let f) = self { return f.last { $0.key == key }?.value }
        return nil
    }
    var id: String? { if case .string(let s)? = self["id"] { return s }; return nil }

    // MARK: Reading

    public struct Failure: Error, Hashable { public var line: Int; public var message: String }

    /// Returns the value and the line each path starts on, such as "items[2].time".
    public static func read(_ text: String) throws -> (value: JSONText, lines: [String: Int]) {
        var r = Reader(text)
        let v = try r.value("")
        r.space()
        if r.i < r.s.count { throw r.fail("There is extra text after the end of the file's last }.") }
        return (v, r.lines)
    }

    private struct Reader {
        var s: [Unicode.Scalar], i = 0, line = 1, lines: [String: Int] = [:], depth = 0
        init(_ t: String) { s = Array(t.unicodeScalars); if s.first == "\u{FEFF}" { i = 1 } }
        func fail(_ m: String) -> Failure { Failure(line: line, message: m) }
        var c: Unicode.Scalar? { i < s.count ? s[i] : nil }
        mutating func step() { if s[i] == "\n" { line += 1 }; i += 1 }
        mutating func space() {
            while let c {
                if c.properties.isWhitespace { step() }
                else if c == "/", i + 1 < s.count, s[i + 1] == "/" { while let c = self.c, c != "\n" { step() } }
                else if c == "/", i + 1 < s.count, s[i + 1] == "*" {
                    step(); step()
                    while i < s.count, !(s[i] == "*" && i + 1 < s.count && s[i + 1] == "/") { step() }
                    if i + 1 < s.count { step(); step() }
                } else { return }
            }
        }
        static let curly: Set<Unicode.Scalar> = ["\u{201C}", "\u{201D}", "\u{201E}"]
        mutating func value(_ path: String) throws -> JSONText {
            space(); lines[path] = line
            guard let c else { throw fail("The file ends too early. Check that every { has a } and every [ has a ].") }
            depth += 1; defer { depth -= 1 }
            if depth > 40 { throw fail("The file is nested too deeply.") }
            switch c {
            case "{": return try object(path)
            case "[": return try array(path)
            case "\"": return .string(try string())
            case _ where Reader.curly.contains(c): return .string(try string())
            default: return try word()
            }
        }
        mutating func object(_ path: String) throws -> JSONText {
            step(); var out: [Field] = []; let opened = line
            while true {
                space()
                guard let c else { line = opened; throw fail("The { on this line is never closed with a }.") }
                if c == "}" { step(); return .object(out) }
                if !out.isEmpty || c == "," {
                    if c == ",", !out.isEmpty { step(); space(); if self.c == "}" { step(); return .object(out) } }
                    else { throw fail(c == "," ? "There is an extra comma here." : "A comma is missing before this line.") }
                }
                guard let k = self.c, k == "\"" || Reader.curly.contains(k) else { throw fail("Expected a name in quotes, such as \"title\".") }
                let at = line, key = try string()
                space()
                guard self.c == ":" else { line = at; throw fail("Expected a : after \"\(key)\".") }
                step()
                if out.contains(where: { $0.key == key }) { line = at; throw fail("\"\(key)\" appears twice in the same place. Keep one.") }
                let sub = path.isEmpty ? key : path + "." + key
                out.append(Field(key, try value(sub))); lines[sub] = at
            }
        }
        mutating func array(_ path: String) throws -> JSONText {
            step(); var out: [JSONText] = []; let opened = line
            while true {
                space()
                guard let c else { line = opened; throw fail("The [ on this line is never closed with a ].") }
                if c == "]" { step(); return .array(out) }
                if !out.isEmpty || c == "," {
                    if c == ",", !out.isEmpty { step(); space(); if self.c == "]" { step(); return .array(out) } }
                    else { throw fail(c == "," ? "There is an extra comma here." : "A comma is missing before this line.") }
                }
                out.append(try value("\(path)[\(out.count)]"))
            }
        }
        mutating func string() throws -> String {
            let start = line, curly = c != "\""
            step(); var out = String.UnicodeScalarView()
            while let c {
                if curly ? Reader.curly.contains(c) || c == "\"" : c == "\"" { step(); return String(out) }
                if c == "\n" { line = start; throw fail("The text on this line is missing its closing quote.") }
                if c == "\\" {
                    step()
                    guard let e = self.c else { break }
                    switch e {
                    case "n": out.append("\n"); case "t": out.append("\t"); case "r": out.append("\r")
                    case "b": out.append("\u{8}"); case "f": out.append("\u{C}")
                    case "u":
                        func unit() throws -> UInt32 {
                            guard i + 4 < s.count, let v = UInt32(String(String.UnicodeScalarView(s[(i + 1)...(i + 4)])), radix: 16) else { throw fail("\\u must be followed by four letters or digits.") }
                            i += 4; return v
                        }
                        var v = try unit()
                        if (0xD800..<0xDC00).contains(v), i + 2 < s.count, s[i + 1] == "\\", s[i + 2] == "u" { i += 2; v = 0x10000 + (v - 0xD800) << 10 + (try unit() &- 0xDC00) }
                        out.append(Unicode.Scalar(v) ?? "\u{FFFD}")
                    default: out.append(e)
                    }
                    step(); continue
                }
                out.append(c); step()
            }
            line = start; throw fail("The text on this line is missing its closing quote.")
        }
        mutating func word() throws -> JSONText {
            var w = ""
            while let c, !c.properties.isWhitespace, !",]}:/".unicodeScalars.contains(c) { w.unicodeScalars.append(c); step() }
            switch w {
            case "true": return .bool(true); case "false": return .bool(false); case "null": return .null
            default:
                if let d = Double(w), d.isFinite { return .number(d) }
                throw fail(w.isEmpty ? "Something is missing here." : "\(w) needs quotes around it.")
            }
        }
    }

    // MARK: Writing

    public var text: String { write(0) + "\n" }

    static func quote(_ s: String) -> String {
        var o = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": o += "\\\""; case "\\": o += "\\\\"; case "\n": o += "\\n"; case "\t": o += "\\t"; case "\r": o += "\\r"
            case _ where u.value < 32: o += "\\u" + String(repeating: "0", count: 4 - String(u.value, radix: 16).count) + String(u.value, radix: 16)
            default: o.unicodeScalars.append(u)
            }
        }
        return o + "\""
    }
    private var inline: String? {
        switch self {
        case .null: return "null"
        case .bool(let b): return b ? "true" : "false"
        case .number(let d): return d == d.rounded() && abs(d) < 1e15 ? "\(Int(d))" : "\(d)"
        case .string(let s): return JSONText.quote(s)
        case .array(let a):
            let parts = a.map(\.inline); if parts.contains(nil) || a.contains(where: { if case .object = $0 { return true }; return false }) { return nil }
            return "[" + parts.map { $0! }.joined(separator: ", ") + "]"
        case .object(let f):
            let parts = f.map { x in x.value.inline.map { JSONText.quote(x.key) + ": " + $0 } }
            return parts.contains(nil) ? nil : f.isEmpty ? "{}" : "{ " + parts.map { $0! }.joined(separator: ", ") + " }"
        }
    }
    /// Lists and small groups stay on one line when they fit. Anything with an id gets its own block.
    private func write(_ depth: Int) -> String {
        if id == nil, let s = inline, s.count <= 96 { return s }
        let pad = String(repeating: "  ", count: depth + 1), end = "\n" + String(repeating: "  ", count: depth)
        switch self {
        case .array(let a): return a.isEmpty ? "[]" : "[\n" + a.map { pad + $0.write(depth + 1) }.joined(separator: ",\n") + end + "]"
        case .object(let f): return f.isEmpty ? "{}" : "{\n" + f.map { pad + JSONText.quote($0.key) + ": " + $0.value.write(depth + 1) }.joined(separator: ",\n") + end + "}"
        default: return inline ?? "null"
        }
    }

    // MARK: Merging

    /// Combines two edited copies of `base`. Things only one side touched keep that side's
    /// edit. If both changed the same thing, `file` wins.
    public static func merge(base: JSONText?, file: JSONText?, app: JSONText?) -> JSONText? {
        if file == base { return app }
        if app == base || app == file { return file }
        guard let file, let app else { return file }
        if case .object(let f) = file, case .object(let a) = app {
            var keys = a.map(\.key); for k in f.map(\.key) where !keys.contains(k) { keys.append(k) }
            return .object(keys.compactMap { k in merge(base: base?[k], file: file[k], app: app[k]).map { Field(k, $0) } })
        }
        if case .array(let f) = file, case .array(let a) = app, let fi = ids(f), let ai = ids(a) {
            var b: [JSONText] = []; if case .array(let x)? = base { b = x }
            let bi = ids(b) ?? []
            func find(_ list: [JSONText], _ id: String) -> JSONText? { list.first { $0.id == id } }
            // Use the file's order if it was rearranged there, otherwise the app's.
            let moved = fi.filter(bi.contains) != bi.filter(fi.contains)
            var order = moved ? fi : ai
            for id in moved ? ai : fi where !order.contains(id) { order.append(id) }
            return .array(order.compactMap { id in merge(base: find(b, id), file: find(f, id), app: find(a, id)) })
        }
        return file
    }
    private static func ids(_ a: [JSONText]) -> [String]? {
        let i = a.compactMap(\.id); return i.count == a.count ? i : nil
    }
}

/// FNV-1a, enough to tell whether a file changed since the app wrote it.
func fingerprint(_ s: String) -> String {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
    let t = String(h, radix: 16)
    return String(repeating: "0", count: 16 - t.count) + t
}
