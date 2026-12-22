import Foundation

/// The coach adapts: playful on a streak, warm when you slip, firm close to a goal.
public enum Coach {
    public enum Mood: String, Sendable { case playful, warm, firm, proud }

    public struct Line: Hashable, Sendable {
        public var mood: Mood
        public var text: String
        public init(mood: Mood, text: String) { self.mood = mood; self.text = text }
    }

    /// Days to the nearest dated boss within a week, if any.
    static func nearGoal(_ engine: Engine) -> (name: String, days: Int)? {
        engine.story().flatMap(\.chapters)
            .filter { $0.status != .done && $0.status != .passed && ($0.chapter.boss != nil || $0.isByHand) }
            .compactMap { c in c.date.map { (c.chapter.title, $0 - engine.today, c.chapter.boss == nil ? 2 : 7) } }
            .filter { $0.1 >= 0 && $0.1 <= $0.2 }.map { ($0.0, $0.1) }
            .min { $0.1 < $1.1 }
    }

    /// What the coach says when you open the app.
    public static func greeting(_ engine: Engine, _ g: GameState, minute: Int) -> Line {
        let s = g.todaySummary
        let name = g.profile.playerName.isEmpty ? "friend" : g.profile.playerName
        let missing = engine.missingRoles(s)
        func pick(_ mood: Mood, _ lines: [String], salt: Int = 0) -> Line {
            Line(mood: mood, text: lines[(engine.today.n + salt + minute / 180) % lines.count])
        }

        if s.allDone {
            return pick(.proud, ["Every quest, done. Go sit by the fire, \(name). You earned it.",
                                 "Clean sweep! I ran out of things to nag you about.",
                                 "That's the whole board. Tomorrow can wait."])
        }
        // Once today is safe, the coach points at what it's done for the place.
        if g.gloom > 0, s.status == .kept {
            return pick(.proud, ["See that? The color's coming back. Keep at your goals and the cottage will be itself again.",
                                 "The rows are standing up straighter already. Same again tomorrow, \(name).",
                                 "That's how it heals: one kept day after another."])
        }
        if g.gloom == 3 {
            return pick(.warm, ["The fire's out and the rows have gone grey, \(name). It comes back the way it left, a day at a time. Finish one quest and we'll light it again.",
                                "It's quiet here without you. The cottage needs you working on your goals again. Start with the smallest one.",
                                "I've kept a coal warm. Do today's minimum and we'll have a fire by tonight."])
        }
        if g.gloom == 2 {
            return pick(.warm, ["Good to see you, \(name). The cottage is fading, but nothing here is lost. Keep working on your goals and it'll come round.",
                                "The crops are wilting and the crows have noticed. A minimum day today turns it around.",
                                "No catching up needed. Just today, and just the minimum. The place gets better when you do."])
        }
        if g.gloom == 1, g.wilt == 0, let late = g.late.first {
            return pick(.firm, ["\(late.chapter.title) is past its date, and the place feels it. Finish it, or move the date on its trail.",
                                "A few goals are running late. Clear one and the cottage will brighten up."])
        }
        if g.wilt == 1 {
            return pick(.warm, ["Yesterday got away from us. Today only needs a minimum day.",
                                g.embers > 0 ? "The fire's low, not out. Three good days in a row relights \(g.embers) days of your streak."
                                             : "One missed day is weather, not climate. Start small.",
                                "Hey, \(name). Fresh page. What's the easiest quest on the board?"])
        }
        if let goal = nearGoal(engine) {
            let when = goal.days == 0 ? "is today" : goal.days == 1 ? "is tomorrow" : "is \(goal.days) days out"
            return pick(.firm, ["\(goal.name) \(when). Sleep, eat, do the plan. Nothing fancy.",
                                "\(goal.name) \(when). You've done the work. Protect it.",
                                "Eyes up. \(goal.name) \(when). Today's quests are the ones that count."])
        }
        if minute >= 19 * 60, !missing.isEmpty, s.status != .rested {
            let what = missing.count == 2 ? "Thirty minutes of moving and fifteen of study" : missing[0] == .training ? "Thirty minutes of moving" : "One 15-minute study session"
            return pick(.warm, ["\(what) keeps the streak alive. That's all tonight asks for.",
                                "Still time. \(what), then rest.",
                                "The minimum counts. \(what) and the fire stays lit."])
        }
        if s.status == .kept && minute >= 17 * 60 {
            return pick(.proud, ["Streak's safe. Anything else tonight is a bonus.",
                                 "Fire's lit for another day. Nicely done, \(name).",
                                 "The big stuff is handled. Finish the small stuff or put your feet up."])
        }
        if let starts = engine.routine.starts, engine.today < starts {
            let days = starts - engine.today
            return pick(.playful, ["\(days) day\(days == 1 ? "" : "s") until the new schedule. Think of this as the tutorial level.",
                                   "Prologue rules: a little moving, a little studying, a clean kitchen. We're building the habit, not the hero.",
                                   "The snow's in, the stove's warm, and there's an easy board today."])
        }
        if g.streak >= 3 {
            return pick(.playful, ["\(g.streak) days running. The chickens have started a fan club.",
                                   "\(g.streak) in a row. I'd say don't let it go to your head, but it looks good on you.",
                                   "The gym bag is in the car. It told me it missed you.",
                                   "Day \(g.streak + (s.status == .kept ? 0 : 1)) awaits. The boots are by the door."])
        }
        if minute < 11 * 60 {
            return pick(.playful, ["Morning, \(name). Water first, heroics second.",
                                   "The kettle's on. \(s.quests.count) quests on the board today.",
                                   "Up before the rooster. He's a little jealous."])
        }
        return pick(.warm, ["\(s.doneCount) of \(s.quests.count) done. One at a time.",
                            "What's next on the board, \(name)?",
                            "Small quests count. Knock one out while you're here."])
    }

    /// What the coach says when you come back to a homestead that has gone downhill.
    public static func setback(_ g: GameState) -> (title: String, text: String) {
        let name = g.profile.playerName.isEmpty ? "friend" : g.profile.playerName
        let late = g.late.first.map { " \($0.chapter.title) is late too: finish it, or move its date." } ?? ""
        switch g.gloom {
        case 1 where g.wilt == 0: return ("Some goals are slipping", "The place feels it when goals run late, \(name).\(late) Then keep going, and the cottage will brighten up.")
        case 1: return ("The field is drooping", "A day got away, \(name), and the cottage felt it. Nothing's lost. Do today's minimum and keep at your goals, and the color comes right back.\(late)")
        case 2: return ("The cottage is fading", "The crops are wilting and the crows have moved in. The only cure is you, working on your goals again. One good day starts it, and a few bring it all back.\(late)")
        default: return ("The fire went out", "It's cold in here, \(name). Everything can still grow back: your level and coins are safe. Finish one quest today, then another tomorrow, and we'll have this place well again.\(late)")
        }
    }

    /// What the coach says when a quest is checked off.
    public static func praise(_ block: Block, minimum: Bool, streak: Int, seed: Int) -> Line {
        if minimum {
            return Line(mood: .warm, text: ["A short day still counts. Proud of you for showing up.",
                                            "Minimum done, streak alive. That's discipline."][seed % 2])
        }
        let lines: [String]
        switch block.area {
        case .training: lines = ["Strong work. The field just perked up.", "That's another stone off the giant.", "Boots off. You earned dinner."]
        case .study: lines = ["The tower's lamp got a little brighter.", "Filed away for exam day.", "Brain gains. Those count too."]
        case .career: lines = ["Future you just sent a thank-you note.", "One more step toward the gate."]
        case .home: lines = ["Ahh, a tidy hearth.", "The place is looking lovely.", "Two minutes now saved ten later."]
        case .food: lines = ["Smells great in here.", "Fed and ready. The chickens approve."]
        case .rest: lines = ["Rest is part of the plan.", "Good. Sleep is the anchor."]
        default: lines = ["Nicely done.", "That one matters too."]
        }
        return Line(mood: streak >= 3 ? .playful : .proud, text: lines[abs(seed) % lines.count])
    }

    public struct Celebration: Identifiable, Hashable, Sendable {
        public enum Kind: Hashable, Sendable { case level(Int), streak(Int), rekindled(Int), restored, perfect, bounty(String), chapter(String), boss(String)
            /// The whole goal, by its id. The biggest moment there is.
            case goal(String) }
        public var kind: Kind
        public var title: String
        public var text: String
        public var coins: Int
        public var id: String { "\(kind)" }
    }

    /// Compares the game before and after a change and returns what's worth celebrating.
    public static func celebrations(before: Engine, _ b: GameState, after: Engine, _ a: GameState) -> [Celebration] {
        var out: [Celebration] = []
        let was = Set(before.story().flatMap(\.chapters).filter { $0.status == .done }.map(\.id))
        for g in after.story() { for c in g.chapters where c.status == .done && !was.contains(c.id) {
            let whole = g.horizon == .finished
            if let boss = c.chapter.boss {
                out.append(.init(kind: .boss(c.id), title: "\(boss.name) falls!", text: "\(c.chapter.title) is behind you. I always knew.", coins: c.chapter.coins))
            } else if !whole {
                out.append(.init(kind: .chapter(c.id), title: "Chapter complete", text: "\(c.chapter.title). The trail opens ahead.", coins: c.chapter.coins))
            }
        } }
        let reached = Set(before.story().filter { $0.horizon == .finished }.map(\.id))
        for g in after.story() where g.horizon == .finished && !reached.contains(g.id) {
            // A boss at the end has already said what it paid.
            let last = g.chapters.last { $0.status == .done && !was.contains($0.id) }
            out.append(.init(kind: .goal(g.id), title: "Goal reached!", text: "\(g.trail.title): done. Turn around and look how far you walked.", coins: last?.chapter.boss == nil ? last?.chapter.coins ?? 0 : 0))
        }
        for p in Engine.streakPrizes where a.bestStreak >= p.days && b.bestStreak < p.days {
            out.append(.init(kind: .streak(p.days), title: "\(p.days)-day streak!", text: "\(p.days) days of keeping your word to yourself.", coins: p.coins))
        }
        if b.embers > 0 && a.embers == 0 && a.streak > b.streak + 1 {
            out.append(.init(kind: .rekindled(a.streak), title: "Rekindled!", text: "Three good days brought back half your old streak. You're on \(a.streak).", coins: 0))
        }
        if b.gloom > 0 && a.gloom == 0 {
            out.append(.init(kind: .restored, title: "The color's back!", text: "Green rows, a proper fire, and not a crow in sight. You did that by showing up.", coins: 0))
        }
        if a.level.number > b.level.number {
            out.append(.init(kind: .level(a.level.number), title: "Level \(a.level.number)!", text: a.cabin > b.cabin ? "The cabin just got an upgrade. Go look!" : "\(a.level.title), and it suits you.", coins: 0))
        }
        let had = Set(before.bounties(weekOf: before.today).filter(\.done).map(\.id))
        for w in after.bounties(weekOf: after.today) where w.done && !had.contains(w.id) {
            out.append(.init(kind: .bounty(w.id), title: "Bounty: \(w.title)", text: "This week's target is met with time to spare.", coins: Bounty.coins))
        }
        if a.todaySummary.allDone && !b.todaySummary.allDone && a.todaySummary.day == b.todaySummary.day {
            out.append(.init(kind: .perfect, title: "Perfect day!", text: "Every quest on the board. Every one.", coins: Engine.perfectDay.coins))
        }
        return out
    }
}

/// A local reminder. Text never includes personal details.
public struct Reminder: Hashable, Identifiable, Sendable {
    public var id: String
    public var day: Day
    public var minute: Int
    public var title: String
    public var body: String
}

public enum Reminders {
    /// Key moments for the next week: morning, pre-training, a nudge if behind, wind down.
    /// Rebuilt whenever something is checked off, so a nudge disappears once it isn't needed.
    public static func plan(_ engine: Engine, minute now: Int, days: Int = 7) -> [Reminder] {
        guard engine.profile.reminders else { return [] }
        let coach = engine.profile.coachName
        var out: [Reminder] = []
        // Says only that something is due. What it is stays in the app.
        let steps = engine.story().flatMap(\.chapters).filter { !$0.finished && $0.isByHand }.compactMap(\.date)
        for i in 0..<days {
            let d = engine.today + i
            let s = engine.summary(d)
            if s.status == .rested || s.quests.isEmpty { continue }
            func add(_ kind: String, _ minute: Int, _ title: String, _ body: String) {
                if i == 0 && minute <= now { return }
                out.append(Reminder(id: "\(kind).\(d.n)", day: d, minute: minute, title: title, body: body))
            }
            let left = s.quests.filter { !$0.done }.count
            // Nothing goes off during a work block; it waits until the block is over.
            let work = s.timeline.compactMap { b in b.area == .work ? b.start.flatMap { a in b.end.map { a..<$0 } } : nil }
            func quiet(_ m: Int) -> Int { work.reduce(m) { $1.contains($0) ? $1.upperBound + 1 : $0 } }
            let first = s.timeline.first { $0.start != nil }
            if let first, let start = first.start {
                add("morning", first.area == .work ? max(0, start - 45) : quiet(start + 5), "Good morning from \(coach)", "\(s.quests.count) quests on the board. " + (steps.contains(d) ? "A goal step is due today." : "Water first."))
            } else if left > 0 {
                add("morning", 17 * 60, "\(coach) checked the board", "\(left) small quests today. Pick the easiest first.")
            }
            if let t = s.quests.first(where: { $0.block.role == .training && !$0.started && $0.block.start != nil })?.block, let at = t.start,
               at >= (first?.start ?? 0) + 60, !work.contains(where: { $0.contains(at) }) {
                if let end = work.map(\.upperBound).last(where: { $0 <= at && at - $0 <= 60 }) {
                    add("train", end + 1, "Straight to training", "\(t.title). The gear is already in the car.")
                } else { add("train", quiet(at - 15), "Almost time to move", "\(t.title) at \(clock(at)).") }
            }
            let bed = s.timeline.first { $0.tag == "bed" }?.start
            let missing = engine.missingRoles(s)
            let nudge = quiet(min(20 * 60, (bed ?? .max) - 90))
            if !missing.isEmpty, nudge < bed ?? 1440 {
                add("nudge", nudge, "The fire's getting low",
                    missing == [.study] ? "One 15-minute study session keeps your streak."
                    : missing == [.training] ? "Thirty minutes of moving keeps your streak."
                    : "A minimum day keeps your streak: 30 minutes of moving, 15 of study.")
            }
            if let bed { add("wind", bed - 30, "Time to wind down", "Screens off, bag packed. Lights out at \(clock(bed)).") }
        }
        return out
    }
}

/// Turns Apple Health samples into finished quests. Pure logic so it can be tested anywhere.
public enum HealthMatch {
    public enum Sample: Hashable, Sendable {
        case run(day: Day, miles: Double)
        case strength(day: Day, minutes: Int)
        /// `minute` counts from midnight of `day`; after midnight it passes 1440.
        case asleep(day: Day, minute: Int)
    }
    /// Quests to complete. Skips anything already touched, so undoing one by hand sticks.
    public static func completions(_ engine: Engine, _ samples: [Sample]) -> [(day: Day, block: Block)] {
        var out: [(Day, Block)] = []
        let days = Set(samples.map { s -> Day in
            switch s { case .run(let d, _), .strength(let d, _), .asleep(let d, _): d }
        })
        for d in days.sorted() where d >= engine.began && d <= engine.today {
            let miles = samples.reduce(0.0) { if case .run(d, let m) = $1 { $0 + m } else { $0 } }
            let lift = samples.reduce(0) { if case .strength(d, let m) = $1 { $0 + m } else { $0 } }
            let sleep = samples.compactMap { s -> Int? in if case .asleep(d, let m) = s { m } else { nil } }.min()
            for b in engine.scheduled(d) where b.isQuest && engine.journal.progress(d, b.id) == nil {
                switch b.health {
                case .run(let want)?: if miles >= want * 0.85 { out.append((d, b)) }
                case .strength(let want)?: if lift >= want { out.append((d, b)) }
                case .bedtime(let by)?: if let sleep, sleep <= by { out.append((d, b)) }
                case nil: break
                }
            }
        }
        return out
    }
}

public enum Season: String, CaseIterable, Sendable {
    case spring, summer, autumn, winter
    public init(_ day: Day) {
        switch day.month { case 3...5: self = .spring; case 6...8: self = .summer; case 9...11: self = .autumn; default: self = .winter }
    }
}

public enum Light: String, CaseIterable, Sendable {
    case dawn, day, dusk, night
    /// Follows roughly where the sun is for the season.
    public init(minute: Int, season: Season) {
        let minute = minute % 1440
        let (rise, set): (Int, Int) = switch season {
        case .winter: (450, 1035); case .spring: (400, 1185); case .summer: (365, 1255); case .autumn: (435, 1110)
        }
        switch minute {
        case (rise - 45)..<(rise + 50): self = .dawn
        case (rise + 50)..<(set - 55): self = .day
        case (set - 55)..<(set + 30): self = .dusk
        default: self = .night
        }
    }
}
