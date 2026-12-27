import Foundation

/// How quests are laid out and changed. The app has no plan of its own: everything on the
/// board comes from the journal, which is filled by you, a starter or a routine file.
public enum Plan {
    public static func miles(_ m: Double) -> String {
        m == m.rounded() ? "\(Int(m)) mi" : "\((m * 10).rounded() / 10) mi"
    }

    // MARK: Edits

    /// Every quest in the journal, in the routine's order.
    public static func blocks(_ journal: Journal) -> [Block] {
        var map: [String: Block] = [:]
        for e in journal.entries.values {
            if case .block(let b, let deleted) = e.kind { map[b.id] = deleted ? nil : b }
        }
        var rank: [String: Int] = [:]
        for id in journal.routine.order where rank[id] == nil { rank[id] = rank.count }
        return map.values.map { ($0, rank[$0.root] ?? .max) }.sorted { ($0.1, $0.0.id) < ($1.1, $1.0.id) }.map(\.0)
    }

    /// What to record so that a quest changes from `today` on while past days stay as they
    /// were. If it was already done today, that counts for the edited quest too.
    public static func edit(_ old: Block, to new: Block, journal: Journal, today: Day) -> [Entry.Kind] {
        let did = journal.progress(today, old.id).flatMap { $0.value > 0 ? $0 : nil }
        var next = new
        if next.isUndated { next.from = nil }
        else if case .once = next.repeats { next.from = new.from.map { max($0, today) } }
        else { next.from = max(new.from ?? today, today) }
        let isOnce = old.isSingle
        if case .once(let d) = old.repeats, d < today, next.repeats != old.repeats {
            // It was missed on its day, and that stays true. A new one takes over.
            var past = old
            past.ended = true; next.id = "\(old.root)@\(today.n)"
            return [.block(past, deleted: false), .block(next, deleted: false)]
        }

        if did != nil, !next.occurs(on: today) {
            // Done today, then moved to another day: today keeps it, the new version follows.
            var past = old
            past.until = min(old.until ?? today, today); past.ended = true
            next.id = "\(old.root)@\((today + 1).n)"
            if let f = next.from { next.from = max(f, today + 1) }
            return [.block(past, deleted: false), .block(next, deleted: false)]
        }
        if isOnce || old.from.map({ $0 >= today }) ?? false || old.id == "\(old.root)@\(today.n)" {
            next.id = old.id
            return [.block(next, deleted: false)] + ticks(old, to: next, journal: journal)
        }
        var past = old
        past.until = min(old.until ?? today - 1, today - 1)
        next.id = "\(old.root)@\(today.n)"
        var out: [Entry.Kind] = [.block(past, deleted: false), .block(next, deleted: false)]
        if let did {
            out.append(.progress(day: today, quest: old.id, value: 0, earned: did.earned))
            out.append(.progress(day: today, quest: next.id, value: did.value, earned: did.earned))
        }
        return out
    }
    /// A one-time task done today, whatever day it was for. Its checklist comes along.
    public static func doToday(_ old: Block, journal: Journal, today: Day) -> (block: Block, entries: [Entry.Kind]) {
        var b = old
        b.repeats = .once(today); b.from = nil; b.until = nil; b.skip = []
        return (b, [.block(b, deleted: false)] + ticks(old, to: b, journal: journal))
    }
    /// What's ticked on a one-time task's checklist, moved to its new day.
    private static func ticks(_ old: Block, to new: Block, journal: Journal) -> [Entry.Kind] {
        func day(_ b: Block) -> Day? { switch b.repeats { case .once(let d): d; case .someday: b.tickDay(Day(0)); default: nil } }
        guard old.steps == new.steps, let a = day(old), let b = day(new), a != b else { return [] }
        let done = journal.ticks(a, old.id)
        return done.isEmpty ? [] : [.ticks(day: b, quest: new.id, steps: done.sorted())]
    }
    public static func remove(_ old: Block, journal: Journal, today: Day) -> [Entry.Kind] {
        var past = old
        if let did = journal.progress(today, old.id), did.value > 0, old.occurs(on: today) {
            past.until = min(old.until ?? today, today); past.ended = true
            return [.block(past, deleted: false)]
        }
        if old.isUndated { return [.block(old, deleted: true)] }
        if case .once(let d) = old.repeats {
            if d >= today { return [.block(old, deleted: true)] }
            // Its day keeps it. It just stops being shown as late.
            past.ended = true
            return [.block(past, deleted: false)]
        }
        if let from = old.from, from >= today { return [.block(old, deleted: true)] }
        past.until = min(old.until ?? today - 1, today - 1)
        return [.block(past, deleted: false)]
    }
    /// A new quest, starting today at the earliest. If the id was used before, the past
    /// keeps the old one.
    public static func add(_ new: Block, journal: Journal, today: Day) -> Entry.Kind {
        var b = new
        if !b.isSingle { b.from = max(new.from ?? today, today) }
        if blocks(journal).contains(where: { $0.root == new.root }) { b.id = "\(new.root)@\(today.n)" }
        return .block(b, deleted: false)
    }
}
