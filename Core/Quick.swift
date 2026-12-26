import Foundation

/// A goal as someone would describe it: what, how you'll know, how hard, why and by when.
/// Those are the five parts of a SMART goal, and `build` turns them into a trail and quests.
public struct GoalDraft: Hashable, Sendable {
    /// How you'll know it's done.
    public enum Measure: Hashable, Sendable {
        case once
        case number(from: Double, to: Double, unit: String)
        case times(Int)
        case miles(Double)
        case hours(Double)
        case streak(Int)
        case weekly(times: Int, weeks: Int)
        /// Named steps, finished one by one.
        case steps([String])
    }
    public var title = ""
    public var why = ""
    /// The outcome, obstacle and plan. The goal itself is the wish.
    public var woop = Woop()
    public var measure = Measure.once
    public var effort = Effort.medium
    public var date: Day?
    public var area = Area.home
    public var icon: Icon = .star
    public var theme: TrailTheme?
    public var layout = TrailLayout.winding
    public var boss = false
    /// The quest that moves it forward: its name, days and time. Empty days means no quest.
    public var quest = ""
    public var days: Set<Int> = []
    public var time: Int?

    public init() {}

    /// Whether the goal is reached by doing quests, so it needs one on the board.
    public var needsQuest: Bool { switch measure { case .times, .miles, .hours, .streak, .weekly: true; default: false } }
    public var questName: String { quest.trimmingCharacters(in: .whitespaces).isEmpty ? title : quest.trimmingCharacters(in: .whitespaces) }

    /// S, M, A, R and T, each with what's there so far.
    public func smart(today: Day) -> [(letter: String, name: String, value: String, ready: Bool)] {
        let t = title.trimmingCharacters(in: .whitespaces)
        let known: Bool = switch measure {
        case .number(let a, let b, _): a != b
        case .steps(let s): s.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        default: true
        }
        return [("S", "Specific", t.isEmpty ? "What is it?" : t, !t.isEmpty), ("M", "Measurable", known ? measureText : "How will you know?", known),
                ("A", "Achievable", "\(effort.title)" + (load(today: today).map { ", \($0)" } ?? ""), !needsQuest || !days.isEmpty),
                ("R", "Relevant", why.isEmpty ? "Why it matters (optional)" : why, !why.isEmpty), ("T", "Time-bound", date.map { "\($0.short), \($0.year)" } ?? "No date", date != nil)]
    }
    /// W, O, O and P, each with what's there so far. Nothing here has to be filled in.
    public var woopParts: [(letter: String, name: String, value: String, ready: Bool)] {
        func part(_ letter: String, _ name: String, _ s: String, _ ask: String) -> (letter: String, name: String, value: String, ready: Bool) {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return (letter, name, t.isEmpty ? ask : t, !t.isEmpty)
        }
        return [part("W", "Wish", title, "What is it?"), part("O", "Outcome", woop.outcome, "How will it feel to get there? (optional)"),
                part("O", "Obstacle", woop.obstacle, "What could stop you? (optional)"), part("P", "Plan", woop.plan, "What will you do then? (optional)")]
    }
    public var measureText: String {
        switch measure {
        case .once: "Done when it's done"
        case .number(let a, let b, let u): "\(quantity(a, u)) to \(quantity(b, u))"
        case .times(let n): "\(n) times"
        case .miles(let n): "\(plain(n)) miles"
        case .hours(let n): "\(plain(n)) hours"
        case .streak(let n): "\(n) days in a row"
        case .weekly(let t, let w): "\(t) times a week for \(w) weeks"
        case .steps(let s): "\(s.count) steps"
        }
    }
    /// What it takes, in plain words.
    public func load(today: Day) -> String? {
        guard let date, date > today else { return nil }
        let weeks = max(1, Double(date - today) / 7)
        func per(_ n: Double, _ u: String) -> String { "about \(quantity(n >= 10 ? n.rounded(.up) : (n * 10).rounded(.up) / 10, u)) a week" }
        switch measure {
        case .number(let a, let b, let u): return per(abs(b - a) / weeks, u)
        case .times(let n): return per((Double(n) / weeks).rounded(.up), "times")
        case .miles(let n): return per(n / weeks, "miles")
        case .hours(let n): return per(n / weeks, "hours")
        default: return nil
        }
    }
    public var isReady: Bool { let s = smart(today: Day(0)); return s[0].ready && s[1].ready && (!needsQuest || !days.isEmpty) }

    /// A goal like this usually wants a date around here.
    public func usualDate(_ today: Day) -> Day {
        switch measure {
        case .once: today + 7
        case .streak(let n): today + n + 4
        case .weekly(_, let w): today + w * 7 + 6
        case .steps(let s): today + 30 * max(2, s.count)
        default: today + 90
        }
    }

    public func build(id: String, today: Day) -> (goal: Trail, quests: [Block]) {
        let name = title.trimmingCharacters(in: .whitespaces), tag = "q-" + id.replacingOccurrences(of: ".", with: "-")
        let boss = boss ? Boss(name: "The \(name)", taunt: "Every bit of progress wears it down.", sprite: BossArt.all[name.count % BossArt.all.count], tags: [], from: today, needed: 0, unit: "") : nil
        func one(_ g: Chapter.Goal, _ title: String? = nil) -> [Chapter] { [Chapter(id: id + ".1", title: title ?? name, summary: why, date: date, goal: g, boss: boss, effort: effort)] }
        let steps: [Chapter]
        switch measure {
        case .once: steps = one(.tap)
        case .number(let a, let b, let u): steps = one(.amount(start: a, target: b, unit: u, from: today))
        case .times(let n): steps = one(.quests(tags: [tag], count: n, from: today, to: Story.far))
        case .miles(let n): steps = one(.total(.miles, tags: [tag], amount: n, from: today, to: Story.far))
        case .hours(let n): steps = one(.total(.hours, tags: [tag], amount: n, from: today, to: Story.far))
        case .streak(let n): steps = one(.streak(tags: [tag], days: n, from: today))
        case .weekly(let t, let w): steps = one(.weeks(tags: [tag], perWeek: t, weeks: w, from: today))
        case .steps(let list):
            let names = list.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }, end = date ?? usualDate(today)
            steps = names.enumerated().map { i, n in
                let last = i == names.count - 1
                return Chapter(id: "\(id).\(i + 1)", title: n, summary: "", date: today + max(1, (end - today) * (i + 1) / names.count), goal: .tap, boss: last ? boss : nil, effort: effort)
            }
        }
        var quests: [Block] = []
        if !days.isEmpty {
            let n = max(1, days.count)
            var b = Block(id: id + ".quest", title: questName, start: time, end: time.map { $0 + 30 }, area: area, effort: effort, repeats: .weekly(days.sorted()), from: today, tag: tag, icon: icon.rawValue)
            switch measure {
            // Enough each time to get there by the date, so pace and quests agree.
            case .miles(let m): b.miles = min(500, max(0.5, (m / max(1, sessions(n, today)) * 2).rounded(.up) / 2)); b.minutes = min(1440, Int(b.miles * 12))
            case .hours(let h): b.minutes = min(1440, max(10, Int((h * 60 / max(1, sessions(n, today)) / 5).rounded(.up)) * 5))
            default: if area == .study || area == .training { b.minutes = 30 }
            }
            if let t = time, b.minutes > 0 { b.end = t + b.minutes }
            quests = [b]
        }
        return (Trail(id: id, title: name, subtitle: why, area: area, chapters: steps, starts: today, icon: icon.rawValue, theme: theme, layout: layout, woop: woop.tidy), quests)
    }
    private func sessions(_ perWeek: Int, _ today: Day) -> Double { Double(perWeek) * Double((date ?? usualDate(today)) - today) / 7 }
}

/// Reads a plain sentence and works out the goal or quest in it.
public enum Quick {
    public enum Result: Hashable, Sendable { case quest(Block), goal(GoalDraft) }

    public static func read(_ text: String, today: Day) -> Result? {
        var r = Reader(text, today)
        return r.read()
    }

    /// What kind of thing a sentence is about, from the words in it.
    static func subject(_ s: String) -> (area: Area, icon: Icon) {
        let words = Set(s.lowercased().split { !$0.isLetter }.map(String.init))
        for (keys, area, icon) in table where keys.contains(where: words.contains) { return (area, icon) }
        return (.home, .star)
    }
    static let table: [([String], Area, Icon)] = [
        (["swim", "swimming", "pool", "laps"], .training, .wave), (["bike", "biking", "cycle", "cycling", "ride"], .training, .bike),
        (["run", "running", "jog", "marathon", "5k", "10k", "race", "miles", "mile"], .training, .run), (["hike", "hiking", "climb", "climbing", "mountain", "summit"], .training, .mountain),
        (["gym", "lift", "lifting", "workout", "workouts", "exercise", "train", "training", "yoga", "stretch", "pushups", "squats", "plank", "walk", "walking", "steps"], .training, .training),
        (["weigh", "weight", "lb", "lbs", "pounds", "kg"], .training, .heart),
        (["save", "saving", "savings", "fund", "debt", "loan", "pay", "budget", "invest", "money", "bill", "bills", "rent", "taxes"], .home, .jar),
        (["code", "coding", "program", "programming", "app", "website", "python", "swift", "lab", "certification", "cert", "network", "security", "linux"], .study, .laptop),
        (["read", "reading", "book", "books", "study", "studying", "exam", "class", "course", "courses", "degree", "college", "learn", "spanish", "french", "german", "japanese", "language", "flashcards", "anki", "homework", "practice"], .study, .study),
        (["write", "writing", "journal", "journaling", "essay", "novel", "blog", "draft"], .study, .pen),
        (["job", "resume", "interview", "apply", "application", "career", "promotion", "linkedin", "portfolio"], .career, .career),
        (["guitar", "piano", "sing", "singing", "song", "songs", "music", "drums", "violin"], .play, .music), (["draw", "drawing", "paint", "painting", "sketch", "art"], .play, .paint), (["photo", "photos", "photography"], .play, .camera),
        (["trip", "travel", "vacation", "flight", "passport"], .play, .plane), (["game", "gaming", "play"], .play, .play),
        (["dog", "cat", "pet", "vet"], .home, .paw), (["garden", "plant", "plants"], .home, .sprout), (["car", "drive", "oil"], .home, .car),
        (["floss", "teeth", "dentist", "brush"], .rest, .tooth), (["vitamins", "vitamin", "medicine", "meds", "pill", "pills", "doctor"], .rest, .pill), (["water", "drink", "hydrate", "hydration"], .rest, .drop),
        (["sleep", "bed", "bedtime", "meditate", "meditation", "rest", "nap"], .rest, .rest), (["wake", "morning", "sunlight"], .rest, .sun),
        (["coffee", "caffeine"], .food, .coffee), (["groceries", "shopping", "shop"], .food, .cart), (["cook", "cooking", "meal", "meals", "eat", "dinner", "lunch", "breakfast", "sugar", "vegetables", "protein"], .food, .food),
        (["call", "mom", "dad", "friend", "friends", "family", "date", "visit", "text"], .social, .social), (["gift", "birthday", "present"], .social, .gift),
        (["clean", "cleaning", "tidy", "laundry", "vacuum", "dishes", "trash", "declutter", "organize", "bathroom", "kitchen"], .home, .home), (["move", "house", "garage", "home", "apartment", "repair", "fix"], .home, .house),
    ]

    private struct Reader {
        let today: Day
        var rest: String
        let original: String
        init(_ t: String, _ today: Day) {
            self.today = today
            original = t.replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ".!"))
            rest = original
        }

        /// Finds a pattern, takes it out of the sentence and returns its groups.
        mutating func take(_ pattern: String, keep: Bool = false) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let m = re.firstMatch(in: rest, range: NSRange(rest.startIndex..., in: rest)), let whole = Range(m.range, in: rest) else { return nil }
            let groups = (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: rest).map { String(rest[$0]).lowercased() } ?? "" }
            if !keep { rest.replaceSubrange(whole, with: " ") }
            return groups
        }
        static let small = ["a": 1, "an": 1, "one": 1, "once": 1, "two": 2, "twice": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "twelve": 12, "couple": 2, "few": 3]
        func number(_ s: String) -> Double? {
            var t = s.replacingOccurrences(of: ",", with: ""), k = 1.0
            if t.hasSuffix("k") { k = 1000; t.removeLast() }
            // Nothing anyone means is bigger than a billion.
            return (Double(t).map { $0 * k } ?? Reader.small[s].map(Double.init)).flatMap { $0 <= 1e9 ? $0 : nil }
        }
        static let n = "(\\d[\\d,]*(?:\\.\\d+)?k?|one|two|three|four|five|six|seven|eight|nine|ten|twelve)"
        static let count = "(\\d+|once|twice|one|two|three|four|five|six|seven)"

        // MARK: Dates

        static let months = "(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"
        static let week = "(mon(?:day)?|tue(?:s|sday)?|wed(?:s|nesday)?|thu(?:r|rs|rsday)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)"
        func month(_ s: String) -> Int { Day.monthNames.firstIndex { $0.lowercased().hasPrefix(s.prefix(3)) }! + 1 }
        func weekday(_ s: String) -> Int { Day.weekdayNames.firstIndex { $0.lowercased().hasPrefix(s.prefix(3)) }! + 1 }
        func next(_ weekday: Int) -> Day { let d = (weekday - today.weekday + 7) % 7; return today + (d == 0 ? 7 : d) }
        /// A month and day without a year means the next one coming up.
        func upcoming(_ m: Int, _ d: Int?, _ y: Int?) -> Day? {
            func make(_ y: Int) -> Day { let first = Day(y, m, 1); return d.map { first + min($0, first.nextMonthStart - first) - 1 } ?? first.nextMonthStart - 1 }
            if let d, d < 1 || d > 31 { return nil }
            if let y { return make(y < 100 ? 2000 + y : y) }
            return make(today.year) >= today ? make(today.year) : make(today.year + 1)
        }
        /// "by June 30", "in 3 weeks", "before Friday". Without `lead`, the words by themselves.
        mutating func date(_ lead: String) -> Day? {
            if let g = take(lead + Reader.months + "\\.? +(\\d{1,2})(?:st|nd|rd|th)?(?:,? +(\\d{4}))?\\b") { return upcoming(month(g[1]), Int(g[2]), Int(g[3])) }
            if let g = take(lead + "(\\d{1,2})/(\\d{1,2})(?:/(\\d{2,4}))?\\b"), let m = Int(g[1]), (1...12).contains(m) { return upcoming(m, Int(g[2]), Int(g[3])) }
            if let g = take(lead + "(?:the )?end of (?:the |this )?(week|month|year)\\b") { return g[1] == "week" ? today.weekStart + 6 : g[1] == "month" ? today.nextMonthStart - 1 : Day(today.year, 12, 31) }
            if let g = take(lead + "next (week|month|year)\\b") { return g[1] == "week" ? today.weekStart + 13 : g[1] == "month" ? today.nextMonthStart.nextMonthStart - 1 : Day(today.year + 1, 12, 31) }
            if let g = take(lead + "(today|tonight|tomorrow)\\b") { return g[1] == "tomorrow" ? today + 1 : today }
            if let g = take(lead + "(?:this |next )?" + Reader.week + "\\b") { return next(weekday(g[1])) }
            if lead.contains("by"), let g = take(lead + Reader.months + "(?: +(\\d{4}))?\\b") { return upcoming(month(g[1]), nil, Int(g[2])) }
            if lead.contains("by"), let g = take(lead + "(20\\d\\d)\\b"), let y = Int(g[1]) { return Day(y, 12, 31) }
            return nil
        }
        mutating func inTime() -> Day? {
            guard let g = take("\\b(?:in|within|over)(?: the)?(?: next)? " + Reader.n.replacingOccurrences(of: "one|", with: "a|an|one|") + " (day|week|month|year)s?\\b"), let k = number(g[1]) else { return nil }
            return today + min(36_500, Int(min(k, 36_500)) * ["day": 1, "week": 7, "month": 30, "year": 365][g[2]]!)
        }

        // MARK: Reading

        /// "at 7", "at 5:30pm", "at noon". Without am or pm, early hours are taken as evening only when that's likelier.
        mutating func time() -> Int? {
            if take("\\b(?:at )?noon\\b") != nil { return 720 }
            if let g = take("\\b(?:at |@ ?)(\\d{1,2})(?::(\\d{2}))? ?(am|pm|a\\.m\\.|p\\.m\\.)?\\b") ?? take("\\b(\\d{1,2})(?::(\\d{2}))? ?(am|pm)\\b"), let h = Int(g[1]), h < 24 {
                let m = Int(g[2]) ?? 0
                if g[3].hasPrefix("p") { return (h % 12 + 12) * 60 + m }
                if g[3].hasPrefix("a") { return h % 12 * 60 + m }
                return (h < 6 && h > 0 ? h + 12 : h) * 60 + m
            }
            if let g = take("\\bat (\\d{2})(\\d{2})\\b"), let h = Int(g[1]), let m = Int(g[2]), h < 24, m < 60 { return h * 60 + m }
            if take("\\b(?:every|each|in the) morning\\b", keep: true) != nil { return 420 }
            if take("\\b(?:every|each) (?:night|evening)\\b", keep: true) != nil { return 1260 }
            return nil
        }
        mutating func days() -> Set<Int> {
            if take("\\b(?:every ?day|daily|each day|(?:every|each) (?:morning|night|evening))\\b") != nil { return Set(1...7) }
            if take("\\b(?:on |every )?weekdays?\\b") != nil { return Set(1...5) }
            if take("\\b(?:on |every )?weekends?\\b") != nil { return [6, 7] }
            var out = Set<Int>()
            let list = Reader.week + "s?"
            // A run of days, or one day said as a habit: "every Monday", "Mondays".
            if let g = take("\\b(?:every |each |on )?" + list + "(?:(?:,? and |, ?| ?& ?|/| )" + list + ")+\\b") {
                for w in g[0].split(whereSeparator: { !$0.isLetter }) { if let i = Day.weekdayNames.firstIndex(where: { w.count >= 3 && $0.lowercased().hasPrefix(w.prefix(3)) }) { out.insert(i + 1) } }
                return out
            }
            if let g = take("\\b(?:every|each) " + Reader.week + "\\b") ?? take("\\b(?:on )?(mondays|tuesdays|wednesdays|thursdays|fridays|saturdays|sundays)\\b") { return [weekday(g[1])] }
            return out
        }
        static func spread(_ n: Int) -> Set<Int> { [[], [6], [2, 5], [1, 3, 5], [1, 2, 4, 6], [1, 2, 3, 4, 5], [1, 2, 3, 4, 5, 6], Set(1...7)][min(7, max(0, n))] }

        func clean(_ s: String) -> String {
            var t = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: " ,-:;"))
            for w in ["i want to ", "i would like to ", "i'd like to ", "i need to ", "my goal is to ", "goal: ", "to ", "start "] where t.lowercased().hasPrefix(w) { t = String(t.dropFirst(w.count)) }
            for w in [" for", " by", " at", " on", " a", " and", " to", " in", " every"] where t.lowercased().hasSuffix(w) { t = String(t.dropLast(w.count)) }
            return t.prefix(1).uppercased() + t.dropFirst()
        }

        mutating func read() -> Result? {
            guard original.contains(where: \.isLetter) else { return nil }
            var d = GoalDraft(), goal = false
            let about = Quick.subject(original); d.area = about.area; d.icon = about.icon
            if let g = take("\\b(?:because|so that|so i can|so we can) (.+)$") { d.why = g[1].prefix(1).uppercased() + g[1].dropFirst() }

            let due = date("\\b(?:by|before|until|due|due on) ") ?? inTime()
            if let due { d.date = due; goal = true }
            let named = clean(rest)

            // How it's measured, most telling words first. Sizes stay within what the routine file accepts.
            if let g = take("\\b(?:every ?day |daily )?(?:for )?" + Reader.n + "[ -]days?(?: in a row| straight| running| streak)\\b") ?? take("\\b(?:every ?day|daily) for " + Reader.n + " days\\b"), let n = number(g[1]), n >= 2 {
                d.measure = .streak(Int(min(n, 3650))); goal = true
            } else if let g = take("\\b(?:no|without|quit) .+ for " + Reader.n + " days\\b", keep: true), let n = number(g[1]), n >= 2 {
                _ = take(" for " + Reader.n + " days\\b"); d.measure = .streak(Int(min(n, 3650))); goal = true
            } else if let g = take("\\b" + Reader.count + "(?: times| days| x|x)? (?:a|per|each|every) week(?: for " + Reader.n + " (week|month)s?)?\\b"), let n = number(g[1]) {
                let weeks = number(g[2]).map { Int($0) * (g[3] == "month" ? 4 : 1) } ?? d.date.map { max(1, ($0 - today) / 7) } ?? 8
                d.measure = .weekly(times: Int(min(n, 50)), weeks: min(520, max(1, weeks))); d.days = Reader.spread(Int(n)); goal = true
            } else if let g = take("\\bfrom ([$€£]?)" + Reader.n + " ?(lbs?|pounds|kg|%)? to [$€£]?" + Reader.n + " ?(lbs?|pounds|kg|%)?", keep: true), let a = number(g[2]), let b = number(g[4]), a != b {
                d.measure = .number(from: a, to: b, unit: unit(g[1].isEmpty ? g[5].isEmpty ? g[3] : g[5] : g[1])); goal = true
            } else if let g = take("\\bpay (?:off|down) .*?([$€£])" + Reader.n, keep: true), let n = number(g[2]) {
                d.measure = .number(from: n, to: 0, unit: g[1]); goal = true
            } else if let g = take("([$€£]) ?" + Reader.n, keep: true), let n = number(g[2]), n > 0 {
                d.measure = .number(from: 0, to: n, unit: g[1]); goal = true
            } else if let g = take("\\blose " + Reader.n + " ?(lbs?|pounds|kg)\\b", keep: true), let n = number(g[1]) {
                d.measure = .number(from: 0, to: n, unit: unit(g[2]) + " lost"); goal = true
            } else if let g = take("\\b" + Reader.n + " (?:miles|mi)\\b", keep: true), let n = number(g[1]), goal || n >= 15 {
                d.measure = .miles(min(n, 100_000)); goal = true
            } else if let g = take("\\b" + Reader.n + " (?:hours|hrs)\\b", keep: true), let n = number(g[1]), goal || n >= 10 {
                d.measure = .hours(min(n, 100_000)); goal = true
            } else if let g = take("\\b" + Reader.n + " times\\b", keep: true), let n = number(g[1]) {
                d.measure = .times(Int(min(max(n, 1), 10_000))); goal = true
            } else if goal, let g = take("\\b" + Reader.n + " (books|chapters|pages|songs|workouts|lessons|videos|articles|courses|modules|recipes|paintings|drawings|sketches|poems|words|problems|percent|%)", keep: true), let n = number(g[1]), n > 1 {
                d.measure = .number(from: 0, to: n, unit: g[2] == "percent" ? "%" : g[2])
            } else if !goal, let g = take("\\b" + Reader.n + " (books|courses|recipes|songs|paintings)\\b", keep: true), let n = number(g[1]), n > 1 {
                d.measure = .number(from: 0, to: n, unit: g[2]); goal = true
            }

            let at = time(), chosen = days()
            if goal {
                if !chosen.isEmpty { d.days = chosen }
                d.time = at
                let act = clean(rest)
                switch d.measure {
                case .streak(let n): if d.days.isEmpty { d.days = Set(1...7) }; d.quest = act; d.title = "\(act), \(n) days in a row"
                case .weekly(let t, _): d.quest = act; d.title = "\(act) \(t == 1 ? "once" : t == 2 ? "twice" : "\(t) times") a week"
                case .miles, .hours, .times:
                    if d.days.isEmpty { d.days = [1, 3, 5] }
                    d.title = named
                    d.quest = clean(act.replacingOccurrences(of: "\\b" + Reader.n + " (miles|mi|hours|hrs|times)( of)?\\b", with: " ", options: [.regularExpression, .caseInsensitive]))
                    if d.quest.isEmpty { d.quest = named }
                default: d.title = chosen.isEmpty ? named : act; if !chosen.isEmpty { d.quest = act }
                }
                if d.date == nil { d.date = d.usualDate(today) }
                let away = (d.date ?? today) - today
                d.effort = d.measure == .once ? (away <= 14 ? .easy : away <= 60 ? .medium : .hard) : away <= 45 ? .medium : .hard
                return d.title.isEmpty ? nil : .goal(d)
            }

            // Otherwise it's something for the board: once, or on certain days.
            var rep = Repeat.once(today)
            if !chosen.isEmpty { rep = .weekly(chosen.sorted()) }
            else if take("\\bevery other week\\b") != nil { rep = .everyOtherWeek(anchor: today) }
            else if take("\\b(?:every month|monthly|each month)\\b") != nil { rep = .monthly(date: today.dayOfMonth) }
            else if take("\\b(?:every week|weekly|each week)\\b") != nil { rep = .weekly([today.weekday]) }
            else if let on = date("\\b(?:on )?") { rep = .once(on) }
            var minutes = 0
            if let g = take("\\bfor " + Reader.n + " ?(min(?:ute)?s?|hours?|hrs?)\\b"), let n = number(g[1]) { minutes = Int(min(1440, n * (g[2].hasPrefix("h") ? 60 : 1))) }
            let title = clean(rest)
            guard !title.isEmpty else { return nil }
            var b = Block(id: "", title: title, start: at, end: at.map { $0 + (minutes > 0 ? minutes : 30) }, area: about.area, effort: minutes >= 60 ? .hard : minutes >= 30 || about.area == .training ? .medium : .easy, repeats: rep, minutes: minutes, icon: about.icon == .star ? nil : about.icon.rawValue)
            if about.area == .training || about.area == .study { b.minutes = max(minutes, 30); b.role = about.area == .training ? .training : .study; if about.area == .study { b.tag = "study" } }
            if about.icon == .run { b.tag = "run"; var c = self; if let g = c.take("(\\d+(?:\\.\\d+)?) ?(?:miles?|mi)\\b"), let m = Double(g[1]) { b.miles = min(500, m) } }
            return .quest(b)
        }
        func unit(_ s: String) -> String { s.hasPrefix("lb") || s == "pounds" ? "lb" : s }
    }
}

/// Plays days forward on a routine, for practice runs and tests. It does what a steady
/// person would: most quests, a fresh number now and then, and steps when they're due.
public enum Practice {
    /// What gets done on `day`. `care` is the share of quests finished, from 0 to 1.
    public static func play(_ day: Day, journal: Journal, care: Double = 0.9) -> [Entry.Kind] {
        let e = Engine(journal, today: day), story = e.story()
        var out: [Entry.Kind] = []
        // A streak worth keeping gets kept: those quests come before anything else.
        var kept = Set<String>()
        for c in story.flatMap(\.chapters) where !c.finished { if case .streak(let tags, _, _) = c.chapter.goal { kept.formUnion(tags) } }
        for (k, q) in e.summary(day).quests.enumerated() where !q.done {
            // Repeatable, and spread out rather than bunched.
            if kept.contains(q.block.tag) || Double((day.n * 31 + k * 17) % 100) / 100 < care { out.append(.progress(day: day, quest: q.block.id, value: 1, earned: e.worth(q.block))) }
        }
        for g in story {
            for c in g.chapters where !c.finished {
                switch c.chapter.goal {
                case .amount(let start, let target, let unit, let from):
                    // A little ahead of an even pace, logged twice a week.
                    guard day.weekday == 3 || day.weekday == 7 || c.date.map({ day >= $0 - 1 }) ?? false else { continue }
                    let end = c.date ?? from + 90, f = min(1, Double(day - from + 2) / Double(max(1, end - from)) * (0.9 + 0.2 * care))
                    var v = start + (target - start) * f
                    if f < 1, unit.contains("lb") == false || abs(target - start) > 20 { v = v.rounded(target > start ? .down : .up) }
                    if abs(v - start) > abs(c.have - start) { out.append(.log(step: c.id, day: day, value: (v * 10).rounded() / 10)) }
                case .tap:
                    // A step without a date gets done a couple of weeks after the dated ones.
                    let due = c.date.map { $0 - 1 } ?? (g.chapters.compactMap(\.date).max() ?? g.start + 60) + 14
                    if c.status == .current, day >= due { out.append(.chapter(id: c.id, done: true, day: day)) }
                default: break
                }
            }
        }
        return out
    }
}
