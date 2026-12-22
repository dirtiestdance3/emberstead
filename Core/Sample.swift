import Foundation

/// A made-up person's year, for demos, screenshots and tests. Nobody's real schedule is in
/// the app: a new homestead starts from `Starter` or from a routine file.
public enum Sample {
    public static let start = Day(2027, 1, 4)
    public static let raceDay = Day(2027, 3, 13), rideDay = Day(2027, 6, 12)

    static let runs: [(a: Double, b: Double, long: Double)] = [(1, 1.5, 2), (1.5, 1.5, 2.5), (2, 2, 3), (2, 2.5, 3), (2.5, 2.5, 3.5), (2.5, 3, 4), (3, 3, 4.5), (3, 3.5, 5), (2.5, 3, 4), (2, 1.5, 0)]

    /// The sample routine as journal entries, the way a loaded file would leave it.
    public static func journal() -> Journal {
        var j = Journal(), t: Int64 = 0
        func add(_ k: Entry.Kind) { t += 1; j.add(Entry(id: "sample\(t)", at: t, kind: k)) }
        for b in blocks { add(.block(b, deleted: false)) }
        for g in trails { add(.trail(g, deleted: false)) }
        add(.routine(RoutineInfo(name: "Sample routine", starts: start, order: blocks.map(\.id), goalOrder: trails.map(\.id))))
        return j
    }

    public static let blocks: [Block] = weekdays + training + evenings + weekend

    static let work = Repeat.weekly([1, 2, 3, 4, 5]), schoolNights = Repeat.weekly([1, 2, 3, 4, 7])
    static let weekdays: [Block] = [
        Block(id: "day.rise", title: "Up at 0645", detail: "Open the curtains.", start: 405, end: 410, area: .rest, repeats: work, from: start, tag: "rise"),
        Block(id: "day.stretch", title: "Morning stretch", start: 410, end: 420, area: .training, repeats: work, from: start, minutes: 5, tag: "mobility"),
        Block(id: "day.breakfast", title: "Breakfast", start: 420, end: 450, area: .food, isQuest: false, repeats: work, from: start),
        Block(id: "day.work", title: "Work", start: 540, end: 1020, area: .work, isQuest: false, repeats: work, from: start),
        Block(id: "day.learn", title: "Learn something new", detail: "Fifteen minutes each.", start: 540, end: 1020, area: .study, effort: .medium, repeats: work, from: start, target: 3, minutes: 45, role: .study, tag: "study"),
        Block(id: "day.dinner", title: "Dinner and dishes", start: 1125, end: 1170, area: .home, repeats: work, from: start, minutes: 10, tag: "kitchen"),
        Block(id: "day.call", title: "Call a friend", start: 1275, end: 1290, area: .social, repeats: work, from: start, tag: "call"),
        Block(id: "day.wind", title: "Wind down", detail: "Tea and a book.", start: 1320, end: 1350, area: .home, repeats: .weekly([1, 2, 3, 4]), from: start, tag: "wind"),
        Block(id: "day.bed", title: "Lights out by 2230", start: 1350, area: .rest, repeats: schoolNights, from: start, health: .bedtime(by: 1365), tag: "bed"),
        Block(id: "late.bed", title: "Lights out by 2345", start: 1425, area: .rest, repeats: .weekly([5, 6]), from: start, health: .bedtime(by: 1435), tag: "bed"),
    ]

    static let training: [Block] = {
        func gym(_ id: String, _ title: String, _ day: Int, _ steps: [String]) -> Block {
            Block(id: id, title: title, start: 1050, end: 1115, area: .training, effort: .hard, repeats: .weekly([day]), from: start, steps: ["Warm up"] + steps, minutes: 60, role: .training, health: .strength(minutes: 30), tag: "gym")
        }
        var out = [gym("gym.mon", "Gym: legs", 1, ["Squats", "Lunges", "Calf raises"]), gym("gym.wed", "Gym: arms and chest", 3, ["Push-ups", "Rows", "Overhead press"]), gym("gym.fri", "Gym: back", 5, ["Pull-ups", "Deadlifts", "Planks"])]
        for (i, w) in runs.enumerated() {
            let mon = start + i * 7
            func run(_ id: String, _ kind: String, _ mi: Double, _ day: Day, _ at: Int, _ tag: String) -> Block {
                Block(id: "run.\(i + 1).\(id)", title: "\(kind): \(Plan.miles(mi))", start: at, end: at + 60, area: .training, effort: .hard, repeats: .once(day), minutes: 45, miles: mi, role: .training, health: .run(miles: mi), tag: tag)
            }
            out.append(run("a", "Quick run", w.a, mon + 1, 1050, "run")); out.append(run("b", "Easy run", w.b, mon + 3, 1050, "run"))
            if w.long > 0 { out.append(run("long", "Long run", w.long, mon + 5, 570, "longrun")) }
        }
        let after = raceDay + 2
        out += [
            Block(id: "race", title: "Race day: 10K", start: 540, end: 660, area: .training, effort: .hard, repeats: .once(raceDay), minutes: 75, miles: 6.2, role: .training, health: .run(miles: 6.2), tag: "race"),
            Block(id: "run.after", title: "Easy run", start: 1050, end: 1110, area: .training, effort: .hard, repeats: .weekly([2, 4]), from: after, minutes: 45, role: .training, health: .run(miles: 2), tag: "run"),
            Block(id: "ride.prep", title: "Bike ride", start: 570, end: 690, area: .training, effort: .hard, repeats: .weekly([6]), from: after, until: rideDay - 1, minutes: 90, role: .training, tag: "ride"),
            Block(id: "ride.day", title: "The big ride: 40 miles", start: 480, end: 840, area: .training, effort: .hard, repeats: .once(rideDay), minutes: 300, role: .training, tag: "bigride"),
            Block(id: "sat.after", title: "Run or ride", start: 570, end: 690, area: .training, effort: .hard, repeats: .weekly([6]), from: rideDay + 1, minutes: 90, role: .training, tag: "longrun"),
            Block(id: "core", title: "Core at home", start: 1115, end: 1125, area: .training, repeats: .weekly([2, 4]), from: start, minutes: 10, tag: "mobility"),
        ]
        return out
    }()

    static let evenings: [Block] = [
        Block(id: "class", title: "Class night", start: 1180, end: 1270, area: .study, effort: .hard, repeats: .weekly([1, 4]), from: start, steps: ["Lecture", "Exercises", "Note one question"], minutes: 90, role: .study, tag: "class"),
        Block(id: "studio", title: "Side project", start: 1180, end: 1270, area: .study, effort: .medium, repeats: .weekly([2]), from: start, minutes: 90, tag: "class"),
        Block(id: "wed.tidy", title: "Midweek tidy", start: 1175, end: 1205, area: .home, effort: .medium, repeats: .weekly([3]), from: start, steps: ["Trash out", "Quick tidy", "Water the plants"], minutes: 30, tag: "chores"),
        Block(id: "fri.game", title: "Game night", start: 1200, end: 1380, area: .play, isQuest: false, repeats: .weekly([5]), from: start),
    ]

    static let weekend: [Block] = {
        var out: [Block] = [
            Block(id: "sat.stretch", title: "Stretch and shower", start: 700, end: 730, area: .training, repeats: .weekly([6]), from: start, minutes: 15, tag: "mobility"),
            Block(id: "sat.chores", title: "Saturday chores", start: 780, end: 840, area: .home, effort: .hard, repeats: .weekly([6]), from: start, steps: ["Laundry", "Vacuum", "Bathroom"], minutes: 60, tag: "chores", skip: [raceDay]),
            Block(id: "sat.sheets", title: "Change the sheets", start: 780, end: 840, area: .home, repeats: .everyOtherWeek(anchor: start + 5), from: start, minutes: 10, tag: "chores"),
            Block(id: "sat.deep", title: "Clean out the fridge", start: 840, end: 870, area: .home, effort: .medium, repeats: .firstOfMonth(weekday: 6), from: start, minutes: 30, tag: "chores"),
            Block(id: "sun.walk", title: "Walk in the park", start: 540, end: 600, area: .training, repeats: .weekly([7]), from: start, minutes: 20, role: .training, tag: "mobility"),
            Block(id: "sun.shop", title: "Groceries", start: 630, end: 690, area: .food, effort: .medium, repeats: .weekly([7]), from: start, minutes: 60, tag: "mealprep"),
            Block(id: "sun.cook", title: "Cook for the week", start: 690, end: 780, area: .food, effort: .hard, repeats: .weekly([7]), from: start, minutes: 90, tag: "mealprep"),
            Block(id: "sun.kitchen", title: "Clean the kitchen", start: 780, end: 810, area: .home, repeats: .weekly([7]), from: start, minutes: 20, tag: "kitchen"),
            Block(id: "sun.study", title: "Study block", start: 840, end: 960, area: .study, effort: .hard, repeats: .weekly([7]), from: start, minutes: 120, role: .study, tag: "study"),
            Block(id: "sun.review", title: "Weekly review", start: 1140, end: 1170, area: .career, effort: .medium, repeats: .weekly([7]), from: start, minutes: 30, tag: "review"),
            Block(id: "sun.ready", title: "Get Monday ready", start: 1170, end: 1200, area: .home, repeats: .weekly([7]), from: start, minutes: 20, tag: "wind"),
        ]
        for (i, c) in [("shop.site", "Work on the shop's website"), ("shop.make", "Make something to sell"), ("shop.photos", "Take product photos"), ("shop.hello", "Write to one customer")].enumerated() {
            out.append(Block(id: c.0, title: c.1, start: 990, end: 1050, area: .career, effort: .medium, repeats: .interval(days: 28, anchor: start + 6 + i * 7), from: start, minutes: 60, tag: c.0))
        }
        return out
    }()

    // MARK: Goals

    public static let trails: [Trail] = [road, tower, gate]

    static let road: Trail = {
        let names = ["First Frost", "Lantern Lane", "The Frozen Ford", "Crow's Bend", "Old Mill Hill", "The Tall Tree", "Quiet Woods", "Heron Bridge", "Last Light"]
        var ch = names.enumerated().map { i, n in
            Chapter(id: "road.\(i + 1)", title: n, summary: "Week \(i + 1) long run: \(Plan.miles(runs[i].long)).", date: start + i * 7 + 5, goal: .quests(tags: ["longrun"], count: 1, from: start + i * 7, to: start + i * 7 + 6))
        }
        ch.append(Chapter(id: "road.race", title: "Race Day", summary: "The lakeside 10K.", date: raceDay, goal: .quests(tags: ["race"], count: 1, from: raceDay, to: raceDay + 1),
                          boss: Boss(name: "The Six-Mile Giant", taunt: "Every training run chips a stone off him.", sprite: "giant", tags: ["run", "longrun"], from: start, needed: 29, unit: "runs")))
        let h = raceDay + 2
        ch += [
            Chapter(id: "ride.1", title: "Pumped Tires", summary: "Three Saturday rides.", date: Day(2027, 4, 3), goal: .quests(tags: ["ride"], count: 3, from: h, to: Story.far)),
            Chapter(id: "ride.2", title: "Over the Hill", summary: "Eight Saturday rides.", date: Day(2027, 5, 8), goal: .quests(tags: ["ride"], count: 8, from: h, to: Story.far)),
            Chapter(id: "ride.boss", title: "The Big Ride", summary: "Forty miles along the coast.", date: rideDay, goal: .quests(tags: ["bigride"], count: 1, from: h, to: Story.far),
                    boss: Boss(name: "The Mountain Warden", taunt: "He only respects tired legs.", sprite: "warden", tags: ["ride", "run"], from: h, needed: 30, unit: "sessions")),
        ]
        return Trail(id: "road", title: "The Long Road", subtitle: "A 10K, then a summer ride", area: .training, chapters: ch)
    }()

    static let tower: Trail = {
        func test(_ id: String, _ name: String, _ boss: String, _ sprite: String, _ from: Day, _ date: Day, _ hours: Double) -> Chapter {
            Chapter(id: id, title: name, summary: "Study for it, then take the test.", date: date, goal: .tap, boss: Boss(name: boss, taunt: "Study hours wear it down. The test finishes it.", sprite: sprite, tags: [], from: from, needed: hours * 60, unit: "study hours"))
        }
        return Trail(id: "tower", title: "The Signal Tower", subtitle: "Learn to build apps", area: .study, chapters: [
            test("code.first", "Basics test", "The Tangle", "tangle", Day(2026, 11, 2), Day(2026, 12, 20), 10),
            test("code.data", "Data test", "The Root Beast", "beast", start, Day(2027, 1, 24), 20),
            Chapter(id: "code.idea", title: "An idea worth building", summary: "Write it on one page.", date: Day(2027, 1, 31), goal: .tap),
            Chapter(id: "code.class", title: "Six good sessions", summary: "Six study quests in two weeks.", date: Day(2027, 2, 7), goal: .quests(tags: ["study", "class"], count: 6, from: Day(2027, 2, 1), to: Day(2027, 2, 14))),
            test("code.design", "Design test", "The Cloud Keeper", "cloud", Day(2027, 3, 1), Day(2027, 3, 28), 28),
            Chapter(id: "code.proto", title: "First version", summary: "Rough is fine.", date: Day(2027, 6, 27), goal: .tap),
            test("code.final", "Final test", "The Night Watcher", "watcher", Day(2027, 7, 5), Day(2027, 8, 15), 45),
            Chapter(id: "code.ship", title: "Ship it", summary: "Give it to five people.", date: Day(2027, 10, 17), goal: .tap),
        ])
    }()

    static let gate = Trail(id: "gate", title: "The Open Gate", subtitle: "A small shop of my own", area: .career, chapters: [
        Chapter(id: "gate.site", title: "The Shop Sign", summary: "Two website sessions.", date: Day(2027, 2, 7), goal: .quests(tags: ["shop.site"], count: 2, from: start, to: Story.far)),
        Chapter(id: "gate.make", title: "The Workbench", summary: "Two making sessions.", date: Day(2027, 2, 14), goal: .quests(tags: ["shop.make"], count: 2, from: start, to: Story.far)),
        Chapter(id: "gate.photos", title: "Good Light", summary: "Two photo sessions.", date: Day(2027, 2, 21), goal: .quests(tags: ["shop.photos"], count: 2, from: start, to: Story.far)),
        Chapter(id: "gate.boss", title: "Open for Business", summary: "The first ten sales.", date: nil, goal: .tap,
                boss: Boss(name: "The Gatekeeper", taunt: "Shows up for people who show up on Sundays.", sprite: "keeper", tags: ["shop.site", "shop.make", "shop.photos", "shop.hello"], from: start, needed: 16, unit: "shop hours")),
    ])
}
