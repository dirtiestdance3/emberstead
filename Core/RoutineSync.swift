import Foundation

/// Decides what to do when the routine in the app and the routine in the file differ.
/// Each device keeps one of these. It remembers recent copies of the file, so when the
/// file comes back edited it can tell your changes from the app's.
public struct RoutineSync: Codable, Sendable {
    struct Known: Codable, Sendable { var text: String; var seen: Int64 }
    var known: [String: Known] = [:]
    /// The app's own version when this last ran.
    var mine: String?

    public init() {}

    public enum Step: Sendable {
        /// The file and the app agree, or another device is about to catch up.
        case nothing
        /// Save this text as the file.
        case write(String)
        /// The file was edited: record these, then run again. `backup` is a copy of the version before.
        case apply([Entry.Kind], Routine.Summary, backup: String)
        /// The file replaces most of the routine. Ask, then run again with `approved`.
        case ask(Routine.Summary, name: String)
        case problems([Routine.Problem])
    }

    /// `text` is the file's contents, or nil if there is no file. `now` is in milliseconds.
    public mutating func step(_ text: String?, journal: Journal, today: Day, now: Int64, approved: Bool = false) -> Step {
        let routine = Routine(journal, today: today), current = routine.file
        let stamp = Routine.stamp(in: current)!.value
        let changed = mine != nil && mine != stamp
        guard let text else { remember(current, stamp, now); mine = stamp; return .write(current) }
        if text == current { remember(current, stamp, now); mine = stamp; return .nothing }

        let mark = Routine.stamp(in: text)
        if let mark, mark.untouched {
            // Written by the app, here or on another device. The save files carry the actual
            // changes between devices, so an unfamiliar copy means they are still on their way.
            let seen = known[mark.value]?.seen
            remember(text, mark.value, now)
            defer { mine = stamp }
            guard changed || (seen.map { now - $0 > 10 * 60_000 } ?? false) else { return .nothing }
            remember(current, stamp, now)
            return .write(current)
        }

        let base = (mark.flatMap { known[$0.value] } ?? mine.flatMap { known[$0] }).flatMap { try? Routine.read($0.text, today: today) } ?? routine.json
        do {
            let file = try Routine.read(text, base: base, today: today)
            let target = try Routine.merged(base: base, file: file, journal: journal, today: today)
            let (entries, summary) = Routine.changes(to: target, journal: journal, today: today)
            if entries.isEmpty { remember(current, stamp, now); mine = stamp; return .write(current) }
            if summary.isBig && !approved { return .ask(summary, name: target.name) }
            remember(current, stamp, now)
            return .apply(entries, summary, backup: routine.copy)
        } catch let p as Routine.Problems { return .problems(p.list) }
        catch { return .problems([.init(line: nil, message: "The file couldn't be read.")]) }
    }

    private mutating func remember(_ text: String, _ stamp: String, _ now: Int64) {
        if known[stamp] == nil { known[stamp] = Known(text: text, seen: now) }
        if known.count > 40 {
            let old = known.sorted { $0.value.seen < $1.value.seen }.prefix(known.count - 40).map(\.key)
            for k in old where k != stamp { known[k] = nil }
        }
    }

    /// What loading a routine from any file would do. The file replaces every section it has.
    public static func load(_ text: String, journal: Journal, today: Day) throws -> (entries: [Entry.Kind], summary: Routine.Summary, name: String) {
        let app = Routine(journal, today: today).json
        let file = try Routine.read(text, base: app, today: today)
        let target = try Routine.merged(base: app, file: file, journal: journal, today: today)
        let c = Routine.changes(to: target, journal: journal, today: today)
        return (c.entries, c.summary, target.name)
    }
}
