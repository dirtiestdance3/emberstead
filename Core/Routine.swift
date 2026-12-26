import Foundation

/// A whole routine as it appears in the routine file: what's on the schedule, the goals,
/// the real rewards and a few settings. The app and the file both turn into this.
public struct Routine: Hashable, Sendable {
    public var name = "My routine"
    public var starts: Day?
    public var bonus: [Area] = []
    public var resetHour = 4
    public var reminders = true
    public var items: [Block] = []
    public var goals: [Trail] = []
    /// Chapters you marked done by hand.
    public var done: Set<String> = []
    public var rewards: [RealReward] = []
    /// Where each number goal stands now, by step.
    public var now: [String: Double] = [:]

    public static let fileName = "Emberstead Routine.json"
    public static let format = "emberstead-routine"
    public static let version = 1

    public struct Problem: Error, Hashable, Sendable, CustomStringConvertible {
        public var line: Int?
        public var message: String
        public var description: String { line.map { "Line \($0): \(message)" } ?? message }
    }
    public struct Problems: Error { public var list: [Problem] }

    /// What's live in the app today.
    public init(_ journal: Journal, today: Day) {
        let info = journal.routine, p = journal.profile
        name = info.name; starts = info.starts
        bonus = p.focus; resetHour = p.resetHour; reminders = p.reminders
        items = Routine.live(journal, today: today).map { var b = $0; b.id = b.root; return b }
        goals = Story.trails(journal)
        done = Set(goals.flatMap(\.chapters).filter { $0.goal == .tap && journal.chapterDone($0.id) != nil }.map(\.id))
        rewards = Shop.rewards(journal)
        let logged = journal.readings()
        for c in goals.flatMap(\.chapters) { if case .amount(let start, _, _, _) = c.goal { now[c.id] = logged[c.id]?.last?.value ?? start } }
    }
    /// The current version of every block that still has days ahead of it.
    static func live(_ journal: Journal, today: Day) -> [Block] {
        var seen: [String: Int] = [:], out: [Block] = []
        for b in Plan.blocks(journal) where b.isLive(today) {
            if let i = seen[b.root] {
                if (b.from ?? Day(.min / 2)) >= (out[i].from ?? Day(.min / 2)) { out[i] = b }
            } else { seen[b.root] = out.count; out.append(b) }
        }
        return out
    }

    // MARK: - Writing

    static let areaNames: [Area: String] = [.training: "training", .study: "study", .career: "career", .home: "chores", .food: "meals",
                                            .rest: "rest", .social: "people", .play: "play", .work: "work"]
    static let dayNames = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
    static func date(_ d: Day) -> JSONText {
        let c = d.ymd; func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return .string("\(c.year)-\(two(c.month))-\(two(c.day))")
    }
    static func time(_ m: Int) -> JSONText { let c = clock(m); return .string(c.prefix(2) + ":" + c.suffix(2)) }

    /// Everything in a fixed order, so the same routine always makes the same file.
    public var json: JSONText {
        func strings(_ a: [String]) -> JSONText { .array(a.map { .string($0) }) }
        func n(_ v: Int) -> JSONText { .number(Double(v)) }
        func item(_ b: Block) -> JSONText {
            var f: [JSONText.Field] = []
            func put(_ k: String, _ v: JSONText?) { if let v { f.append(.init(k, v)) } }
            put("id", .string(b.id)); put("title", .string(b.title)); put("area", .string(Routine.areaNames[b.area]!)); put("icon", b.icon.map { .string($0) })
            if !b.isQuest { put("quest", .bool(false)) }
            switch b.repeats {
            case .weekly(let d):
                let d = Set(d)
                put("days", d.count == 7 ? .string("every day") : d == [1, 2, 3, 4, 5] ? .string("weekdays") : d == [6, 7] ? .string("weekends") : strings(d.sorted().map { Routine.dayNames[$0 - 1] }))
            case .once(let d): put("date", Routine.date(d))
            case .everyOtherWeek(let a): put("everyDays", n(14)); put("startingOn", Routine.date(a))
            case .interval(let k, let a): put("everyDays", n(k)); put("startingOn", Routine.date(a))
            case .monthly(let d): put("monthlyOn", n(d))
            case .firstOfMonth(let w): put("firstOfMonth", .string(Routine.dayNames[w - 1]))
            case .someday: put("someday", .bool(true))
            }
            put("time", b.start.map(Routine.time)); put("ends", b.end.map(Routine.time))
            if b.isQuest { put("effort", .string(b.effort.rawValue)) }
            if b.role != nil { put("keepsStreak", .bool(true)) }
            if !b.detail.isEmpty { put("notes", .string(b.detail)) }
            if !b.steps.isEmpty { put("steps", strings(b.steps)) }
            if b.target > 1 { put("rounds", n(b.target)) }
            // Left out, these two are filled in for study when the file is read. So say when there are none.
            if b.minutes > 0 || b.isQuest && (b.area == .study || b.role != nil) { put("minutes", n(b.minutes)) }
            if b.miles > 0 { put("miles", .number(b.miles)) }
            switch b.health {
            case .run(let m)?: put("health", .object([.init("run", .number(m))]))
            case .strength(let m)?: put("health", .object([.init("strength", n(m))]))
            case .bedtime(let m)?: put("health", .object([.init("bedtime", Routine.time(m))]))
            case nil: break
            }
            if !b.tag.isEmpty || b.area == .study { put("tag", .string(b.tag)) }
            if b.flagged == true { put("flag", .bool(true)) }
            put("priority", b.priority.map { .string($0.rawValue) }); put("goal", b.goal.map { .string($0) }); put("remind", b.alert.map(n)); put("link", b.link.map { .string($0) })
            if let p = b.place {
                let g: [JSONText.Field] = [.init("name", .string(p.name)), .init("latitude", .number(p.latitude)), .init("longitude", .number(p.longitude)), .init("radius", .number(p.radius)), .init("when", .string(p.leaving ? "leaving" : "arriving"))]
                put("place", .object(g))
            }
            put("from", b.from.map(Routine.date)); put("until", b.until.map(Routine.date))
            if !b.skip.isEmpty { put("skip", .array(Set(b.skip).sorted().map(Routine.date))) }
            return .object(f)
        }
        func goal(_ t: Trail) -> JSONText {
            var f: [JSONText.Field] = [.init("id", .string(t.id)), .init("title", .string(t.title)), .init("subtitle", .string(t.subtitle)), .init("area", .string(Routine.areaNames[t.area]!))]
            // Only what's written goes in the file.
            func put(_ k: String, _ s: String?) { if let s, !s.isEmpty { f.append(.init(k, .string(s))) } }
            put("icon", t.icon); put("theme", t.theme?.rawValue); put("layout", t.layout?.rawValue)
            let w = t.woop?.tidy
            put("outcome", w?.outcome); put("obstacle", w?.obstacle); put("plan", w?.plan)
            if let d = t.starts { f.append(.init("starts", Routine.date(d))) }
            f.append(.init("steps", .array(t.chapters.map(step))))
            return .object(f)
        }
        func step(_ c: Chapter) -> JSONText {
            var f: [JSONText.Field] = [.init("id", .string(c.id)), .init("title", .string(c.title)), .init("summary", .string(c.summary))]
            if let d = c.date { f.append(.init("date", Routine.date(d))) }
            if let e = c.effort { f.append(.init("effort", .string(e.rawValue))) }
            func finish(_ tags: [String], _ what: [JSONText.Field], _ from: Day, _ to: Day = Story.far) {
                f.append(.init("finish", .object([.init("tags", strings(tags))] + what + [.init("from", Routine.date(from))] + (to == Story.far ? [] : [.init("to", Routine.date(to))]))))
            }
            switch c.goal {
            case .tap: f.append(.init("done", .bool(done.contains(c.id))))
            case .quests(let tags, let count, let from, let to): finish(tags, [.init("times", n(count))], from, to)
            case .total(let m, let tags, let amount, let from, let to): finish(tags, [.init(m.rawValue, .number(amount))], from, to)
            case .streak(let tags, let days, let from): finish(tags, [.init("daysInARow", n(days))], from)
            case .weeks(let tags, let per, let weeks, let from): finish(tags, [.init("timesPerWeek", n(per)), .init("weeks", n(weeks))], from)
            case .amount(let start, let target, let unit, let from):
                f.append(.init("amount", .object([.init("start", .number(start)), .init("target", .number(target)), .init("unit", .string(unit)), .init("now", .number(now[c.id] ?? start)), .init("from", Routine.date(from))])))
            }
            if let b = c.boss {
                var g: [JSONText.Field] = [.init("name", .string(b.name)), .init("taunt", .string(b.taunt)), .init("art", .string(b.sprite)), .init("from", Routine.date(b.from))]
                if b.tags.isEmpty { if b.needed > 0 { g.append(.init("studyHours", .number(b.needed / 60))) } }
                else { g += [.init("tags", strings(b.tags)), .init("times", .number(b.needed)), .init("unit", .string(b.unit))] }
                f.append(.init("boss", .object(g)))
            }
            return .object(f)
        }
        return .object([
            .init("name", .string(name)),
            .init("starts", starts.map(Routine.date) ?? .null),
            .init("settings", .object([.init("bonusAreas", strings(bonus.map { Routine.areaNames[$0]! })), .init("dayStartsAt", Routine.time(resetHour * 60)), .init("reminders", .bool(reminders))])),
            .init("items", .array(items.map(item))),
            .init("goals", .array(goals.map(goal))),
            .init("rewards", .array(rewards.map { .object([.init("id", .string($0.id)), .init("title", .string($0.title)), .init("size", .string($0.size.rawValue))]) })),
        ])
    }

    static let about = "Edit this file, save it, and Emberstead updates. The guide next to it explains every field. Leave \"stamp\" alone."
    private static let blank = "\"stamp\": \"\""
    /// The complete file. The stamp is a fingerprint of the rest, which is how the app
    /// can tell its own copy from one you edited.
    public var file: String {
        guard case .object(let f) = json else { return "" }
        let t = JSONText.object([.init("format", .string(Routine.format)), .init("version", .number(Double(Routine.version))),
                                 .init("about", .string(Routine.about)), .init("stamp", .string(""))] + f).text
        return t.replacingFirst(Routine.blank, with: "\"stamp\": \"\(fingerprint(t))\"")
    }
    /// The file without its stamp. Put in place of the live file, it loads as an edit, so
    /// an earlier version can be restored just by copying it back.
    public var copy: String { file.replacingFirst("\"stamp\": \"\(Routine.stamp(in: file)!.value)\"", with: Routine.blank) }
    /// The stamp written in a file, and whether the file is exactly as the app left it.
    static func stamp(in text: String) -> (value: String, untouched: Bool)? {
        guard let a = text.range(of: "\"stamp\": \"") else { return nil }
        let rest = text[a.upperBound...]
        guard let q = rest.firstIndex(of: "\"") else { return nil }
        let value = String(rest[..<q])
        return (value, fingerprint(text.replacingFirst("\"stamp\": \"\(value)\"", with: blank)) == value)
    }

    // MARK: - Reading

    /// Reads a routine file. Sections that are left out come back nil in `has` and stay as
    /// they are in the app. `base` helps find the ids of quests that lost theirs.
    public static func read(_ text: String, base: JSONText? = nil, today: Day) throws -> JSONText {
        let raw: (value: JSONText, lines: [String: Int])
        do { raw = try JSONText.read(text) }
        catch let e as JSONText.Failure { throw Problems(list: [Problem(line: e.line, message: e.message)]) }
        var c = Check(lines: raw.lines, today: today)
        let r = c.routine(raw.value, base: base)
        if !c.problems.isEmpty { throw Problems(list: c.problems.sorted { ($0.line ?? 0) < ($1.line ?? 0) }) }
        // Written back out in the standard form, with only the sections the file had.
        guard case .object(let all) = r.json, case .object(let had) = raw.value else { return r.json }
        let keys = Set(had.map(\.key))
        return .object(all.compactMap { f in
            guard keys.contains(f.key) else { return nil }
            if f.key == "settings", case .object(let s) = f.value, case .object(let g)? = raw.value["settings"] {
                return .init("settings", .object(s.filter { x in g.contains { $0.key == x.key } }))
            }
            return f
        })
    }
    /// Turns the standard form back into a routine.
    init(standard j: JSONText, today: Day) throws {
        var c = Check(lines: [:], today: today)
        self = c.routine(j, base: nil)
        if !c.problems.isEmpty { throw Problems(list: c.problems) }
    }

    private struct Check {
        var lines: [String: Int], today: Day
        var problems: [Problem] = []
        var reset = 4

        mutating func bad(_ path: String, _ m: String) {
            var p = path
            while lines[p] == nil, let cut = p.lastIndex(where: { $0 == "." || $0 == "[" }) { p = String(p[..<cut]) }
            problems.append(Problem(line: lines[p] ?? lines[""], message: m))
        }
        mutating func fields(_ j: JSONText?, _ path: String, _ what: String, _ allowed: [String]) -> JSONText? {
            guard let j else { return nil }
            guard case .object(let f) = j else { bad(path, "\(what) should be a group in { }."); return nil }
            for x in f where !allowed.contains(x.key) {
                let near = allowed.min { Check.distance($0, x.key) < Check.distance($1, x.key) }!
                bad(path.isEmpty ? x.key : path + "." + x.key, "\(what) has no field called \"\(x.key)\"." + (Check.distance(near, x.key) <= 3 ? " Did you mean \"\(near)\"?" : ""))
            }
            return j
        }
        static func distance(_ a: String, _ b: String) -> Int {
            let a = Array(a.lowercased()), b = Array(b.lowercased()); var row = Array(0...b.count)
            for i in 0..<a.count { var last = row[0]; row[0] = i + 1; for k in 0..<b.count { let t = row[k + 1]; row[k + 1] = min(t + 1, row[k] + 1, last + (a[i] == b[k] ? 0 : 1)); last = t } }
            return row[b.count]
        }
        mutating func string(_ j: JSONText, _ k: String, _ p: String, need: Bool = false) -> String? {
            switch j[k] {
            case .string(let s)?:
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                if need && t.isEmpty { bad(p + "." + k, "\"\(k)\" is empty.") }
                return t
            case nil, .null?: if need { bad(p, "This needs a \"\(k)\".") }; return nil
            default: bad(p + "." + k, "\"\(k)\" should be text in quotes."); return nil
            }
        }
        mutating func number(_ j: JSONText, _ k: String, _ p: String, _ range: ClosedRange<Double>) -> Double? {
            switch j[k] {
            case .number(let d)?:
                if range.contains(d) { return d }
                bad(p + "." + k, "\"\(k)\" should be between \(plain(range.lowerBound)) and \(plain(range.upperBound))."); return nil
            case nil, .null?: return nil
            default: bad(p + "." + k, "\"\(k)\" should be a number without quotes."); return nil
            }
        }
        mutating func whole(_ j: JSONText, _ k: String, _ p: String, _ range: ClosedRange<Double>) -> Int? {
            guard let d = number(j, k, p, range) else { return nil }
            if d != d.rounded() { bad(p + "." + k, "\"\(k)\" should be a whole number."); return nil }
            return Int(d)
        }
        mutating func bool(_ j: JSONText, _ k: String, _ p: String) -> Bool? {
            switch j[k] {
            case .bool(let b)?: return b
            case nil, .null?: return nil
            default: bad(p + "." + k, "\"\(k)\" should be true or false, without quotes."); return nil
            }
        }
        mutating func list(_ j: JSONText, _ k: String, _ p: String) -> [JSONText]? {
            switch j[k] {
            case .array(let a)?: return a
            case nil, .null?: return nil
            default: bad(p + "." + k, "\"\(k)\" should be a list in [ ]."); return nil
            }
        }
        mutating func strings(_ j: JSONText, _ k: String, _ p: String) -> [String]? {
            if case .string(let s)? = j[k] { return [s] }
            guard let a = list(j, k, p) else { return nil }
            return a.enumerated().compactMap { i, v in
                if case .string(let s) = v { return s.trimmingCharacters(in: .whitespacesAndNewlines) }
                bad("\(p).\(k)[\(i)]", "Everything in \"\(k)\" should be text in quotes."); return nil
            }.filter { !$0.isEmpty }
        }
        mutating func icon(_ j: JSONText, _ p: String) -> String? {
            guard let s = string(j, "icon", p)?.lowercased() else { return nil }
            if Icon.choices.contains(where: { $0.rawValue == s }) { return s }
            bad(p + ".icon", "\"\(s)\" isn't an icon. Use one of: \(Icon.choices.map(\.rawValue).joined(separator: ", "))."); return nil
        }
        mutating func area(_ j: JSONText, _ k: String, _ p: String) -> Area? {
            guard let s = string(j, k, p, need: true) else { return nil }
            return area(named: s, p + "." + k)
        }
        mutating func area(named s: String, _ p: String) -> Area? {
            let l = s.lowercased()
            if let a = Routine.areaNames.first(where: { $0.value == l })?.key ?? Area(rawValue: l) { return a }
            bad(p, "\"\(s)\" isn't an area. Use one of: training, study, career, chores, meals, rest, people, play, work."); return nil
        }
        mutating func date(_ v: JSONText?, _ p: String) -> Day? {
            guard let v, v != .null else { return nil }
            if case .string(let s) = v {
                let n = s.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
                if n.count == 3, let y = n[0], let m = n[1], let d = n[2], (1900...2200).contains(y), (1...12).contains(m), (1...31).contains(d) {
                    let day = Day(y, m, d)
                    if day.month == m { return day }
                }
                bad(p, "\"\(s)\" isn't a date. Write it like \"2027-01-31\".")
            } else { bad(p, "A date should be in quotes, like \"2027-01-31\".") }
            return nil
        }
        /// "05:30", "0530", "5:30 PM". Minutes after midnight.
        mutating func clockTime(_ v: JSONText?, _ p: String) -> Int? {
            guard let v, v != .null else { return nil }
            var s = ""
            if case .string(let t) = v { s = t } else if case .number(let d) = v { s = "\(Int(d))" }
            var t = s.lowercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ".", with: "")
            var pm: Bool?
            if t.hasSuffix("pm") { pm = true; t = String(t.dropLast(2)) } else if t.hasSuffix("am") { pm = false; t = String(t.dropLast(2)) }
            var h: Int?, m: Int? = 0
            let parts = t.split(separator: ":", omittingEmptySubsequences: false)
            if parts.count == 2 { h = Int(parts[0]); m = parts[1].count == 2 ? Int(parts[1]) : nil }
            else if t.count <= 2, pm != nil { h = Int(t) }
            else if (3...4).contains(t.count), let n = Int(t) { h = n / 100; m = n % 100 }
            if let pm, let x = h { h = (1...12).contains(x) ? x % 12 + (pm ? 12 : 0) : nil }
            if let h, let m, (0..<24).contains(h), (0..<60).contains(m) { return h * 60 + m }
            bad(p, "\"\(s)\" isn't a time. Write it like \"17:45\"."); return nil
        }
        /// Times before the day starts belong to the end of the day before.
        mutating func dayTime(_ v: JSONText?, _ p: String) -> Int? {
            clockTime(v, p).map { $0 < reset * 60 ? $0 + 1440 : $0 }
        }

        /// Gives each entry an id: its own, the one the same title had before, or a new one.
        mutating func identify(_ list: [JSONText], _ path: String, base: [JSONText]) -> [String] {
            var used = Set<String>(), out = [String?](repeating: nil, count: list.count)
            for (i, j) in list.enumerated() {
                guard let id = string(j, "id", "\(path)[\(i)]"), !id.isEmpty else { continue }
                if id.contains("@") || id.contains("|") { bad("\(path)[\(i)].id", "An id can't contain @ or |.") }
                if !used.insert(id).inserted { bad("\(path)[\(i)].id", "The id \"\(id)\" is used twice. Give one a different id, or delete its \"id\" line.") }
                out[i] = id
            }
            for (i, j) in list.enumerated() where out[i] == nil {
                var title = ""; if case .string(let t)? = j["title"] { title = t }
                if let b = base.first(where: { $0["title"] == .string(title) && !used.contains($0.id ?? "") })?.id { out[i] = b; used.insert(b); continue }
                let slug = String(title.lowercased().unicodeScalars.map { ("a"..."z").contains($0) || ("0"..."9").contains($0) ? Character($0) : "-" })
                    .split(separator: "-").joined(separator: "-")
                let stem = slug.isEmpty ? "item" : String(slug.prefix(40))
                var id = stem, n = 2
                while used.contains(id) { id = "\(stem)-\(n)"; n += 1 }
                out[i] = id; used.insert(id)
            }
            return out.map { $0! }
        }

        mutating func routine(_ j: JSONText, base: JSONText?) -> Routine {
            var r = Routine()
            guard let j = fields(j, "", "The file", ["format", "version", "about", "$schema", "stamp", "name", "starts", "settings", "items", "goals", "rewards"]) else { return r }
            if let f = j["format"], f != .string(Routine.format) { bad("format", "This isn't an Emberstead routine. \"format\" should be \"\(Routine.format)\"."); return r }
            if case .number(let v)? = j["version"], v > Double(Routine.version) { bad("version", "This file was made by a newer Emberstead. Update the app first."); return r }
            if !["items", "goals", "rewards", "settings", "name", "starts"].contains(where: { j[$0] != nil }) { bad("", "There's no routine in this file. It needs an \"items\" list."); return r }
            r.name = string(j, "name", "") ?? r.name
            r.starts = date(j["starts"], "starts")
            if let s = fields(j["settings"], "settings", "\"settings\"", ["bonusAreas", "dayStartsAt", "reminders"]) {
                if let m = clockTime(s["dayStartsAt"], "settings.dayStartsAt") {
                    if m % 60 == 0, m <= 600 { r.resetHour = m / 60 } else { bad("settings.dayStartsAt", "\"dayStartsAt\" should be a full hour from \"00:00\" to \"10:00\".") }
                }
                r.bonus = (strings(s, "bonusAreas", "settings") ?? []).enumerated().compactMap { i, a in area(named: a, "settings.bonusAreas[\(i)]") }
                r.reminders = bool(s, "reminders", "settings") ?? true
            }
            reset = r.resetHour
            func before(_ k: String) -> [JSONText] { if case .array(let a)? = base?[k] { return a }; return [] }
            let items = list(j, "items", "") ?? [], ids = identify(items, "items", base: before("items"))
            for (i, x) in items.enumerated() { if let b = item(x, ids[i], "items[\(i)]") { r.items.append(b) } }
            let goals = list(j, "goals", "") ?? [], gids = identify(goals, "goals", base: before("goals"))
            var steps = Set<String>()
            for (i, x) in goals.enumerated() {
                let p = "goals[\(i)]", old = before("goals").first { $0.id == gids[i] }
                guard let x = fields(x, p, "A goal", ["id", "title", "subtitle", "area", "icon", "theme", "layout", "outcome", "obstacle", "plan", "starts", "steps"]) else { continue }
                var t = Trail(id: gids[i], title: string(x, "title", p, need: true) ?? "", subtitle: string(x, "subtitle", p) ?? "", area: area(x, "area", p) ?? .play, chapters: [], starts: date(x["starts"], p + ".starts"))
                t.icon = icon(x, p)
                t.woop = Woop(outcome: string(x, "outcome", p) ?? "", obstacle: string(x, "obstacle", p) ?? "", plan: string(x, "plan", p) ?? "").tidy
                if let s = string(x, "theme", p) { t.theme = TrailTheme(rawValue: s.lowercased()); if t.theme == nil { bad(p + ".theme", "\"\(s)\" isn't a theme. Use one of: \(TrailTheme.allCases.map(\.rawValue).joined(separator: ", ")).") } }
                if let s = string(x, "layout", p) { t.layout = TrailLayout(rawValue: s.lowercased()); if t.layout == nil { bad(p + ".layout", "\"\(s)\" isn't a layout. Use one of: \(TrailLayout.allCases.map(\.rawValue).joined(separator: ", ")).") } }
                let list = self.list(x, "steps", p) ?? []
                if list.isEmpty { bad(p, "A goal needs at least one step.") }
                var ob: [JSONText] = []; if case .array(let a)? = old?["steps"] { ob = a }
                let sids = identify(list, p + ".steps", base: ob)
                for (k, s) in list.enumerated() {
                    // Step ids are shared by all goals, so new ones carry the goal's id.
                    let own = s.id != nil || ob.contains { $0.id == sids[k] }
                    let id = own ? sids[k] : "\(t.id).\(sids[k])"
                    if !steps.insert(id).inserted { bad("\(p).steps[\(k)]", "The step id \"\(id)\" is used twice.") }
                    if let c = step(s, id, "\(p).steps[\(k)]", &r.done, &r.now) { t.chapters.append(c) }
                }
                r.goals.append(t)
            }
            let rewards = list(j, "rewards", "") ?? [], rids = identify(rewards, "rewards", base: before("rewards"))
            for (i, x) in rewards.enumerated() {
                let p = "rewards[\(i)]"
                guard let x = fields(x, p, "A reward", ["id", "title", "size", "coins"]) else { continue }
                // "coins" is how sizes were written at first.
                var size = whole(x, "coins", p, 1...1_000_000).map { Treat(cost: $0) } ?? .small
                if let s = string(x, "size", p) { if let t = Treat(rawValue: s.lowercased()) { size = t } else { bad(p + ".size", "\"\(s)\" isn't a size. Use small, medium or big.") } }
                r.rewards.append(RealReward(id: rids[i], title: string(x, "title", p, need: true) ?? "", size: size))
            }
            r.rewards.sort { ($0.cost, $0.id) < ($1.cost, $1.id) }
            return r
        }

        mutating func repeats(_ x: JSONText, _ p: String) -> Repeat? {
            let kinds = ["days", "date", "everyDays", "monthlyOn", "firstOfMonth", "someday"].filter { x[$0] != nil && x[$0] != .null }
            guard kinds.count == 1 else {
                bad(kinds.isEmpty ? p : p + "." + kinds[1], kinds.isEmpty ? "This needs to say when it happens. Add \"days\", \"date\", \"everyDays\", \"monthlyOn\", \"firstOfMonth\" or \"someday\"."
                                     : "Use only one of \(kinds.map { "\"\($0)\"" }.joined(separator: " and ")).")
                return nil
            }
            if x["startingOn"] != nil, kinds[0] != "everyDays" { bad(p + ".startingOn", "\"startingOn\" only goes with \"everyDays\".") }
            switch kinds[0] {
            case "date": return date(x["date"], p + ".date").map { .once($0) }
            case "everyDays":
                let n = whole(x, "everyDays", p, 1...366)
                if x["startingOn"] == nil { bad(p, "\"everyDays\" also needs \"startingOn\" with a date to count from.") }
                guard let n, let a = date(x["startingOn"], p + ".startingOn") else { return nil }
                return n == 14 ? .everyOtherWeek(anchor: a) : .interval(days: n, anchor: a)
            case "someday":
                if bool(x, "someday", p) == true { return .someday }
                bad(p + ".someday", "\"someday\" can only be true. For something with a date, use \"date\" instead."); return nil
            case "monthlyOn": return whole(x, "monthlyOn", p, 1...31).map { .monthly(date: $0) }
            case "firstOfMonth":
                guard let s = string(x, "firstOfMonth", p) else { return nil }
                if let d = weekdays(s), d.count == 1 { return .firstOfMonth(weekday: d[0]) }
                bad(p + ".firstOfMonth", "\"\(s)\" isn't a day of the week. Write it like \"sat\"."); return nil
            default:
                var out = Set<Int>()
                for (i, s) in (strings(x, "days", p) ?? []).enumerated() {
                    if let d = weekdays(s) { out.formUnion(d) }
                    else { bad(p + ".days" + (x["days"].map { if case .array = $0 { true } else { false } } == true ? "[\(i)]" : ""), "\"\(s)\" isn't a day. Use mon, tue, wed, thu, fri, sat, sun, \"weekdays\", \"weekends\" or \"every day\".") }
                }
                if out.isEmpty { if problems.isEmpty { bad(p + ".days", "\"days\" is empty.") }; return nil }
                return .weekly(out.sorted())
            }
        }
        func weekdays(_ s: String) -> [Int]? {
            let l = s.lowercased().trimmingCharacters(in: .whitespaces)
            switch l {
            case "every day", "everyday", "daily", "all": return Array(1...7)
            case "weekdays", "weekday": return Array(1...5)
            case "weekends", "weekend": return [6, 7]
            default:
                guard l.count >= 3 else { return nil }
                let hits = Day.weekdayNames.indices.filter { Day.weekdayNames[$0].lowercased().hasPrefix(l) }
                return hits.count == 1 ? [hits[0] + 1] : nil
            }
        }

        mutating func item(_ j: JSONText, _ id: String, _ p: String) -> Block? {
            guard let x = fields(j, p, "An item", ["id", "title", "area", "icon", "quest", "days", "date", "everyDays", "startingOn", "monthlyOn", "firstOfMonth", "someday",
                                                  "time", "ends", "effort", "keepsStreak", "notes", "steps", "rounds", "minutes", "miles", "health", "tag", "from", "until", "skip",
                                                  "flag", "priority", "goal", "remind", "place", "link"]) else { return nil }
            let title = string(x, "title", p, need: true), area = area(x, "area", p), rep = repeats(x, p)
            let quest = bool(x, "quest", p) ?? true
            let start = dayTime(x["time"], p + ".time")
            var end = clockTime(x["ends"], p + ".ends")
            if let e = end {
                if let start { let s = start % 1440; end = start + (e > s ? e - s : e - s + 1440) } else if x["time"] == nil { bad(p + ".ends", "\"ends\" needs a \"time\" to start from.") }
            }
            var effort = Effort.easy
            if let s = string(x, "effort", p) { if let e = Effort(named: s) { effort = e } else { bad(p + ".effort", "\"\(s)\" isn't an effort. Use easy, medium or hard.") } }
            var role: Role?
            if bool(x, "keepsStreak", p) == true, let area {
                role = area == .training ? .training : area == .study ? .study : nil
                if role == nil { bad(p + ".keepsStreak", "\"keepsStreak\" only works for training and study.") }
                else if !quest { bad(p + ".keepsStreak", "Something with \"quest\": false can't keep the streak.") }
            }
            var health: HealthLink?
            if let h = fields(x["health"], p + ".health", "\"health\"", ["run", "strength", "bedtime"]) {
                if let m = number(h, "run", p + ".health", 0.1...200) { health = .run(miles: m) }
                else if let m = whole(h, "strength", p + ".health", 1...600) { health = .strength(minutes: m) }
                else if let m = dayTime(h["bedtime"], p + ".health.bedtime") { health = .bedtime(by: m) }
            }
            let from = date(x["from"], p + ".from"), until = date(x["until"], p + ".until")
            if let from, let until, until < from { bad(p + ".until", "\"until\" is before \"from\".") }
            let skip = (strings(x, "skip", p) ?? []).enumerated().compactMap { i, s in date(.string(s), p + ".skip[\(i)]") }
            let rounds = whole(x, "rounds", p, 1...20) ?? 1
            var minutes = whole(x, "minutes", p, 0...1440)
            // Study hours and the short version of a workout both need a length.
            if minutes == nil, quest, role != nil || area == .study { minutes = start.flatMap { s in end.map { min(480, $0 - s) } } ?? 30 }
            let miles = number(x, "miles", p, 0...500) ?? 0, tag = string(x, "tag", p) ?? (area == .study ? "study" : ""), notes = string(x, "notes", p) ?? "", steps = strings(x, "steps", p) ?? []
            guard let title, let area, let rep else { return nil }
            var b = Block(id: id, title: title, detail: notes, start: start, end: end, area: area, isQuest: quest, effort: effort, repeats: rep, from: from, until: until,
                         steps: steps, target: rounds, minutes: minutes ?? 0, miles: miles, role: role, health: health, tag: tag, skip: Set(skip).sorted(), icon: icon(x, p))
            if bool(x, "flag", p) == true { b.flagged = true }
            if let s = string(x, "priority", p) { b.priority = Priority(rawValue: s.lowercased()); if b.priority == nil { bad(p + ".priority", "\"\(s)\" isn't a priority. Use low, medium or high.") } }
            b.goal = string(x, "goal", p).flatMap { $0.isEmpty ? nil : $0 }; b.link = string(x, "link", p).flatMap { $0.isEmpty ? nil : $0 }
            b.alert = whole(x, "remind", p, 0...Double(Alert.longest)); b.place = place(x["place"], p + ".place")
            return b
        }

        mutating func place(_ j: JSONText?, _ p: String) -> Place? {
            guard let j, j != .null, let x = fields(j, p, "\"place\"", ["name", "latitude", "longitude", "radius", "when"]) else { return nil }
            let name = string(x, "name", p, need: true), lat = number(x, "latitude", p, -90...90), lon = number(x, "longitude", p, -180...180)
            let radius = number(x, "radius", p, 50...5000) ?? 150, when = string(x, "when", p)?.lowercased() ?? "arriving"
            if !["arriving", "leaving"].contains(when) { bad(p + ".when", "\"when\" should be \"arriving\" or \"leaving\".") }
            guard let name, let lat, let lon else {
                if name != nil, x["latitude"] == nil || x["longitude"] == nil { bad(p, "A place needs a \"latitude\" and a \"longitude\".") }
                return nil
            }
            return Place(name: name, latitude: lat, longitude: lon, radius: radius, leaving: when == "leaving")
        }

        mutating func step(_ j: JSONText, _ id: String, _ p: String, _ done: inout Set<String>, _ now: inout [String: Double]) -> Chapter? {
            guard let x = fields(j, p, "A step", ["id", "title", "summary", "date", "effort", "finish", "amount", "done", "boss"]) else { return nil }
            var goal = Chapter.Goal.tap
            if let f = fields(x["finish"], p + ".finish", "\"finish\"", ["tags", "times", "miles", "hours", "daysInARow", "timesPerWeek", "weeks", "from", "to"]) {
                let tags = strings(f, "tags", p + ".finish") ?? []
                if tags.isEmpty { bad(p + ".finish", "\"finish\" needs \"tags\": the tags of the items that count.") }
                let q = p + ".finish", from = date(f["from"], q + ".from") ?? today, to = date(f["to"], q + ".to") ?? Story.far
                let kinds = ["times", "miles", "hours", "daysInARow", "timesPerWeek"].filter { f[$0] != nil && f[$0] != .null }
                if kinds.count > 1 { bad(q + "." + kinds[1], "Use only one of \(kinds.map { "\"\($0)\"" }.joined(separator: " and ")).") }
                if to < from { bad(q + ".to", "\"to\" is before \"from\".") }
                if f["to"] != nil, ["daysInARow", "timesPerWeek"].contains(kinds.first) { bad(q + ".to", "\"to\" doesn't go with \"\(kinds[0])\". Give the step a \"date\" instead.") }
                if f["weeks"] != nil, kinds.first != "timesPerWeek" { bad(q + ".weeks", "\"weeks\" only goes with \"timesPerWeek\".") }
                switch kinds.first {
                case "miles"?: goal = .total(.miles, tags: tags, amount: number(f, "miles", q, 0.1...100_000) ?? 1, from: from, to: to)
                case "hours"?: goal = .total(.hours, tags: tags, amount: number(f, "hours", q, 0.1...100_000) ?? 1, from: from, to: to)
                case "daysInARow"?: goal = .streak(tags: tags, days: whole(f, "daysInARow", q, 2...3650) ?? 2, from: from)
                case "timesPerWeek"?:
                    if f["weeks"] == nil { bad(q, "\"timesPerWeek\" also needs \"weeks\": how many good weeks finish the step.") }
                    goal = .weeks(tags: tags, perWeek: whole(f, "timesPerWeek", q, 1...50) ?? 1, weeks: whole(f, "weeks", q, 1...520) ?? 1, from: from)
                default: goal = .quests(tags: tags, count: whole(f, "times", q, 1...10_000) ?? 1, from: from, to: to)
                }
                if x["done"] != nil { bad(p + ".done", "This step finishes by itself, so take out either \"done\" or \"finish\".") }
            }
            if let a = fields(x["amount"], p + ".amount", "\"amount\"", ["start", "target", "unit", "now", "from"]) {
                let q = p + ".amount", any = -1e12...1e12
                let start = number(a, "start", q, any) ?? 0, target = number(a, "target", q, any)
                if a["target"] == nil { bad(q, "\"amount\" needs a \"target\".") } else if target == start { bad(q + ".target", "\"target\" is the same as \"start\".") }
                if x["finish"] != nil || x["done"] != nil { bad(q, "A step with an \"amount\" finishes when you reach it, so take out \(x["finish"] != nil ? "\"finish\"" : "\"done\"").") }
                goal = .amount(start: start, target: target ?? 1, unit: string(a, "unit", q) ?? "", from: date(a["from"], q + ".from") ?? today)
                now[id] = number(a, "now", q, any) ?? start
            }
            var effort: Effort?
            if let s = string(x, "effort", p) { effort = Effort(named: s); if effort == nil { bad(p + ".effort", "\"\(s)\" isn't an effort. Use easy, medium or hard.") } }
            if bool(x, "done", p) == true { done.insert(id) }
            var boss: Boss?
            if let b = fields(x["boss"], p + ".boss", "\"boss\"", ["name", "taunt", "art", "from", "studyHours", "tags", "times", "unit"]) {
                let q = p + ".boss", name = string(b, "name", q, need: true) ?? ""
                var art = BossArt.all[Int(name.unicodeScalars.reduce(0) { ($0 &* 31 &+ $1.value) % 1009 }) % BossArt.all.count]
                if let a = string(b, "art", q) { if BossArt.all.contains(a) { art = a } else { bad(q + ".art", "\"\(a)\" isn't a boss drawing. Use one of: \(BossArt.all.joined(separator: ", ")).") } }
                let from = date(b["from"], q + ".from") ?? today, tags = strings(b, "tags", q) ?? []
                if let h = number(b, "studyHours", q, 0.5...10_000) {
                    if !tags.isEmpty { bad(q, "Use either \"studyHours\" or \"tags\" with \"times\", not both.") }
                    boss = Boss(name: name, taunt: string(b, "taunt", q) ?? "", sprite: art, tags: [], from: from, needed: h * 60, unit: "study hours")
                } else if !tags.isEmpty {
                    boss = Boss(name: name, taunt: string(b, "taunt", q) ?? "", sprite: art, tags: tags, from: from, needed: number(b, "times", q, 1...10_000) ?? 10, unit: string(b, "unit", q) ?? "quests")
                } else {
                    if b["times"] != nil { bad(q + ".times", "\"times\" needs \"tags\": the tags of the items that wear the boss down.") }
                    // The step's own progress does it, or for a plain step, the day itself.
                    boss = Boss(name: name, taunt: string(b, "taunt", q) ?? "", sprite: art, tags: [], from: from, needed: 0, unit: "")
                }
            }
            guard let title = string(x, "title", p, need: true) else { return nil }
            return Chapter(id: id, title: title, summary: string(x, "summary", p) ?? "", date: date(x["date"], p + ".date"), goal: goal, boss: boss, effort: effort)
        }
    }

    // MARK: - Applying

    public struct Summary: Hashable, Sendable {
        public var added: [String] = [], changed: [String] = [], removed: [String] = [], other = false
        /// How many items there were before.
        public var before = 0
        public var isEmpty: Bool { added.isEmpty && changed.isEmpty && removed.isEmpty && !other }
        /// Big enough that it's worth asking first.
        public var isBig: Bool { removed.count >= 5 && removed.count * 2 > before }
        public var text: String {
            var p: [String] = []
            if !added.isEmpty { p.append("\(added.count) added") }
            if !changed.isEmpty { p.append("\(changed.count) changed") }
            if !removed.isEmpty { p.append("\(removed.count) removed") }
            if other { p.append(p.isEmpty ? "settings changed" : "settings too") }
            return p.isEmpty ? "nothing changed" : p.joined(separator: ", ")
        }
    }

    /// What to record so the app ends up at `new`. Days before today are never touched.
    public static func changes(to new: Routine, journal: Journal, today: Day) -> (entries: [Entry.Kind], summary: Summary) {
        let old = Routine(journal, today: today)
        var out: [Entry.Kind] = [], sum = Summary(); sum.before = old.items.count
        let live = Dictionary(uniqueKeysWithValues: Routine.live(journal, today: today).map { ($0.root, $0) })
        let was = Dictionary(uniqueKeysWithValues: old.items.map { ($0.id, $0) })

        var kept: [String] = []
        for var b in new.items {
            // Something that is already running can't start again in the past.
            if let w = was[b.id]?.from, w <= today, b.from ?? today <= today { b.from = w }
            if let l = live[b.id], let w = was[b.id] {
                if !b.isLive(today) { continue }
                kept.append(b.id)
                if b == w { continue }
                b.id = l.id
                out += Plan.edit(l, to: b, journal: journal, today: today); sum.changed.append(b.title)
            } else if b.isLive(today) {
                kept.append(b.id)
                out.append(Plan.add(b, journal: journal, today: today)); sum.added.append(b.title)
            }
        }
        for w in old.items where !kept.contains(w.id) {
            out += Plan.remove(live[w.id]!, journal: journal, today: today); sum.removed.append(w.title)
        }

        let goalsWere = Dictionary(uniqueKeysWithValues: old.goals.map { ($0.id, $0) })
        for g in new.goals where goalsWere[g.id] != g {
            out.append(.trail(g, deleted: false))
            if goalsWere[g.id] == nil { sum.added.append(g.title) } else { sum.changed.append(g.title) }
        }
        for g in old.goals where !new.goals.contains(where: { $0.id == g.id }) { out.append(.trail(g, deleted: true)); sum.removed.append(g.title) }
        let steps = Set(new.goals.flatMap(\.chapters).map(\.id))
        for id in new.done.subtracting(old.done).sorted() { out.append(.chapter(id: id, done: true, day: today)); sum.other = true }
        for id in old.done.subtracting(new.done).sorted() where steps.contains(id) { out.append(.chapter(id: id, done: false, day: today)); sum.other = true }

        for (id, v) in new.now.sorted(by: { $0.key < $1.key }) where (old.now[id] ?? {
            if case .amount(let s, _, _, _)? = new.goals.flatMap(\.chapters).first(where: { $0.id == id })?.goal { return s } else { return v }
        }()) != v { out.append(.log(step: id, day: today, value: v)); sum.other = true }

        for r in new.rewards where !old.rewards.contains(r) { out.append(.reward(r, deleted: false)); sum.other = true }
        for r in old.rewards where !new.rewards.contains(where: { $0.id == r.id }) { out.append(.reward(r, deleted: true)); sum.other = true }

        var p = journal.profile
        p.focus = new.bonus; p.resetHour = new.resetHour; p.reminders = new.reminders
        if p != journal.profile { out.append(.profile(p)); sum.other = true }

        // How things would be listed after all that, and which chapters would be finished.
        let after = Routine.applying(out, to: journal)
        var info = journal.routine
        info.name = new.name; info.starts = new.starts
        if Routine.live(after, today: today).map(\.root) != kept { info.order = kept }
        if Story.trails(after).map(\.id) != new.goals.map(\.id) { info.goalOrder = new.goals.map(\.id) }
        if info != journal.routine {
            if out.isEmpty || info.name != journal.routine.name || info.starts != journal.routine.starts { sum.other = true }
            out.append(.routine(info))
        }

        let undone = old.done.subtracting(new.done).intersection(steps)
        return (out + keepsakes(out, journal: journal, today: today, except: undone), sum)
    }

    static func applying(_ kinds: [Entry.Kind], to journal: Journal) -> Journal {
        var j = journal
        for (i, k) in kinds.enumerated() { j.add(Entry(at: .max - Int64(kinds.count - i), kind: k)) }
        return j
    }
    /// Changing a routine never costs XP. Finished chapters, bounties and a perfect day that a change
    /// would remove or reopen are recorded as awards. `except` lists steps unticked on purpose.
    public static func keepsakes(_ change: [Entry.Kind], journal: Journal, today: Day, except: Set<String> = []) -> [Entry.Kind] {
        guard change.contains(where: { switch $0 { case .trail, .block: true; default: false } }) else { return [] }
        let was = Engine(journal, today: today), now = Engine(applying(change, to: journal), today: today)
        let chapters = Set(now.story().flatMap(\.chapters).filter { $0.status == .done }.map(\.id))
        var out: [Entry.Kind] = was.story().flatMap(\.chapters).filter { $0.status == .done && !chapters.contains($0.id) && !except.contains($0.id) }
            .map { .award(id: $0.id, title: $0.chapter.title, xp: $0.chapter.xp, coins: $0.chapter.coins) }
        if was.summary(today).allDone, !now.summary(today).allDone {
            out.append(.award(id: "perfect.\(today.n)", title: "Perfect day", xp: Engine.perfectDay.xp, coins: Engine.perfectDay.coins))
        }
        let bounties = Set(now.bounties(weekOf: today).filter(\.done).map(\.id))
        out += was.bounties(weekOf: today).filter { $0.done && !bounties.contains($0.id) }
            .map { .award(id: "bounty.\(today.weekStart.n).\($0.id)", title: $0.title, xp: Bounty.xp, coins: Bounty.coins) }
        return out
    }

    /// Combines a file's contents with the app's own, starting from the copy both came from.
    static func merged(base: JSONText?, file: JSONText, journal: Journal, today: Day) throws -> Routine {
        let app = Routine(journal, today: today).json
        // Sections missing from the file are left alone.
        func only(_ j: JSONText?) -> JSONText? {
            guard case .object(let f)? = j, case .object(let g) = file else { return j }
            return .object(f.filter { x in g.contains { $0.key == x.key } }.map { x in
                guard x.key == "settings", case .object(let s) = x.value, case .object(let t)? = file["settings"] else { return x }
                return .init("settings", .object(s.filter { y in t.contains { $0.key == y.key } }))
            })
        }
        func whole(_ j: JSONText) -> JSONText {
            guard case .object(let a) = app else { return j }
            return .object(a.map { f in
                guard let v = j[f.key] else { return f }
                if f.key == "settings", case .object(let s) = f.value { return .init("settings", .object(s.map { .init($0.key, v[$0.key] ?? $0.value) })) }
                return .init(f.key, v)
            })
        }
        let m = JSONText.merge(base: only(base), file: file, app: only(app)) ?? file
        if let r = try? Routine(standard: whole(m), today: today) { return r }
        // Both sides changed how the same item repeats. The file's version wins outright.
        return try Routine(standard: whole(file), today: today)
    }
    init() {}
}

extension String {
    func replacingFirst(_ a: String, with b: String) -> String {
        guard let r = range(of: a) else { return self }
        return replacingCharacters(in: r, with: b)
    }
}
