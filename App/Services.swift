import SwiftUI
import UserNotifications
import WidgetKit
#if os(iOS)
import CoreLocation
import HealthKit
#endif

/// The save file on this device.
final class SaveStore {
    static var encoder: JSONEncoder { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]; return e }
    private let url: URL?
    private(set) var problem: String?

    init(inMemory: Bool) {
        guard !inMemory else { url = nil; return }
        let dir = URL.applicationSupportDirectory.appending(path: "Emberstead", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appending(path: "journal.json")
    }
    func load() -> Journal {
        guard let url, let data = try? Data(contentsOf: url) else { return Journal() }
        if let j = try? JSONDecoder().decode(Journal.self, from: data) { return j }
        // Never write over a save that can't be read. Set it aside instead.
        let aside = url.deletingLastPathComponent().appending(path: "unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: aside)
        problem = "Your save couldn't be read, so it was set aside as \(aside.lastPathComponent)."
        return Journal()
    }
    /// What this device remembers about the routine file. Safe to lose.
    private var syncURL: URL? { url?.deletingLastPathComponent().appending(path: "routine-sync.json") }
    func loadRoutineSync() -> RoutineSync {
        syncURL.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(RoutineSync.self, from: $0) } ?? RoutineSync()
    }
    func save(_ s: RoutineSync) { if let u = syncURL, let d = try? JSONEncoder().encode(s) { try? d.write(to: u, options: .atomic) } }

    func save(_ j: Journal) {
        guard let url, let data = try? SaveStore.encoder.encode(j) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// Sync through a folder you pick, normally one in iCloud Drive. Each device writes only
/// its own file and reads everyone's, so there is nothing to conflict. This works without
/// a paid developer account.
final class SyncFolder: @unchecked Sendable {
    private let queue = DispatchQueue(label: "emberstead.sync")
    private let enabled: Bool
    private let key = "syncFolder"
    let device: String

    init(enabled: Bool) {
        self.enabled = enabled
        let d = UserDefaults.standard
        if let id = d.string(forKey: "deviceID") { device = id } else { device = String(UUID().uuidString.prefix(8)); d.set(device, forKey: "deviceID") }
    }
    var folderName: String? { UserDefaults.standard.string(forKey: key + "Name") }

    func choose(_ url: URL) -> Bool {
        let open = url.startAccessingSecurityScopedResource()
        defer { if open { url.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
        let data = try? url.bookmarkData(options: .withSecurityScope)
        #else
        let data = try? url.bookmarkData()
        #endif
        guard let data else { return false }
        UserDefaults.standard.set(data, forKey: key)
        UserDefaults.standard.set(url.lastPathComponent, forKey: key + "Name")
        return true
    }
    /// True if the folder reaches your other devices. Nil when no folder is chosen.
    func isInCloud() async -> Bool? {
        #if canImport(Darwin)
        return await inFolder { FileManager.default.isUbiquitousItem(at: $0) || $0.path.contains("/Mobile Documents/") || $0.path.contains("/CloudStorage/") }
        #else
        return true
        #endif
    }
    func forget() { UserDefaults.standard.removeObject(forKey: key); UserDefaults.standard.removeObject(forKey: key + "Name") }

    private func folder() -> URL? {
        guard enabled, let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        #if os(macOS)
        let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale)
        #else
        let url = try? URL(resolvingBookmarkData: data, relativeTo: nil, bookmarkDataIsStale: &stale)
        #endif
        if let url, stale { _ = choose(url) }
        return url
    }

    /// Runs something in the folder, off the main thread, with access to it open.
    private func inFolder<T: Sendable>(_ body: @escaping @Sendable (URL) -> T) async -> T? {
        await withCheckedContinuation { done in
            queue.async {
                guard let folder = self.folder() else { return done.resume(returning: nil) }
                let open = folder.startAccessingSecurityScopedResource()
                let out = body(folder)
                if open { folder.stopAccessingSecurityScopedResource() }
                done.resume(returning: out)
            }
        }
    }

    // MARK: The routine file

    enum RoutineRead: Sendable { case text(String), missing(othersHere: Bool), notReady }

    /// Tells a missing file from one iCloud hasn't delivered yet, so it's never overwritten by mistake.
    func readRoutine() async -> RoutineRead? {
        let own = "emberstead-\(device).json"
        return await inFolder { folder in
            let url = folder.appending(path: Routine.fileName)
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return .notReady }
            if names.contains(".\(Routine.fileName).icloud") { try? FileManager.default.startDownloadingUbiquitousItem(at: url); return .notReady }
            guard names.contains(Routine.fileName) else {
                return .missing(othersHere: names.contains { $0.contains("emberstead-") && !$0.contains(own) })
            }
            return SyncFolder.read(url).map { .text($0) } ?? .notReady
        }
    }
    private static func read(_ url: URL) -> String? {
        var error: NSError?, text: String?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { u in
            if let d = try? Data(contentsOf: u) { text = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .utf16) }
        }
        return text
    }
    /// Saves the file, unless it changed since `old` was read.
    func writeRoutine(_ text: String, replacing old: String?) async -> Bool {
        await inFolder { folder in
            var error: NSError?, ok = false
            NSFileCoordinator().coordinate(writingItemAt: folder.appending(path: Routine.fileName), options: .forReplacing, error: &error) { u in
                let now = try? String(contentsOf: u, encoding: .utf8)
                guard old == nil ? now == nil : now == nil || now == old else { return }
                ok = (try? Data(text.utf8).write(to: u, options: .atomic)) != nil
            }
            return ok
        } ?? false
    }
    /// Changes whenever the file does. Cheap enough to check every few seconds.
    func routineMark() async -> String? {
        await inFolder { folder in
            let a = try? FileManager.default.attributesOfItem(atPath: folder.appending(path: Routine.fileName).path)
            return a.map { "\(($0[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) \($0[.size] as? Int ?? 0)" } ?? "none"
        }
    }
    func routineURL() async -> URL? { await inFolder { $0.appending(path: Routine.fileName) } }

    /// Keeps the guide current, and the list of problems there only while there are any.
    func writeNotes(problems: [Routine.Problem]) async {
        _ = await inFolder { folder in
            let guide = folder.appending(path: "Emberstead Routine Guide.md"), list = folder.appending(path: "Emberstead Routine Problems.txt")
            if (try? String(contentsOf: guide, encoding: .utf8)) != RoutineGuide.text { try? Data(RoutineGuide.text.utf8).write(to: guide, options: .atomic) }
            if problems.isEmpty { try? FileManager.default.removeItem(at: list) }
            else {
                let t = "Emberstead couldn't load your last change to \(Routine.fileName).\nYour last good routine is still active. Fix these and save the file again:\n\n" + problems.map { "- \($0)" }.joined(separator: "\n") + "\n"
                if (try? String(contentsOf: list, encoding: .utf8)) != t { try? Data(t.utf8).write(to: list, options: .atomic) }
            }
        }
    }
    /// Puts a copy in "Earlier Routines" and keeps the newest 30.
    func keepCopy(_ text: String, note: String = "") async {
        _ = await inFolder { folder in
            let dir = folder.appending(path: "Earlier Routines", directoryHint: .isDirectory), f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HHmm ss"
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? Data(text.utf8).write(to: dir.appending(path: "\(f.string(from: Date()))\(note).json"), options: .atomic)
            let all = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter { $0.hasSuffix(".json") && $0.hasPrefix("20") }.sorted()
            for n in all.dropLast(30) { try? FileManager.default.removeItem(at: dir.appending(path: n)) }
        }
    }
    /// If two devices saved at the same moment, iCloud keeps the loser aside. Returns those texts and clears them.
    func takeConflicts() async -> [String] {
        #if canImport(Darwin)
        return await inFolder { folder in
            let url = folder.appending(path: Routine.fileName)
            let list = NSFileVersion.unresolvedConflictVersionsOfItem(at: url) ?? []
            let texts = list.compactMap { try? String(contentsOf: $0.url, encoding: .utf8) }
            for v in list { v.isResolved = true }
            if !list.isEmpty { try? NSFileVersion.removeOtherVersionsOfItem(at: url) }
            return texts
        } ?? []
        #else
        return []
        #endif
    }

    /// Writes this device's file and returns everything found in the folder, combined.
    func exchange(_ mine: Journal) async -> Journal? {
        await withCheckedContinuation { done in
            queue.async { done.resume(returning: self.exchangeNow(mine)) }
        }
    }
    private func exchangeNow(_ mine: Journal) -> Journal? {
        guard let folder = folder() else { return nil }
        let open = folder.startAccessingSecurityScopedResource()
        defer { if open { folder.stopAccessingSecurityScopedResource() } }
        let own = "emberstead-\(device).json"
        var all = mine
        for item in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            var name = item.lastPathComponent, url = item
            // iCloud lists a file it hasn't downloaded yet as ".name.icloud".
            if name.hasPrefix("."), name.hasSuffix(".icloud") {
                name = String(name.dropFirst().dropLast(7)); url = folder.appending(path: name)
                try? FileManager.default.startDownloadingUbiquitousItem(at: url)
                continue
            }
            guard name.hasPrefix("emberstead-"), name.hasSuffix(".json"), name != own else { continue }
            var error: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { u in
                if let data = try? Data(contentsOf: u), let j = try? JSONDecoder().decode(Journal.self, from: data) { all.merge(j) }
            }
        }
        if !all.entries.isEmpty, let data = try? SaveStore.encoder.encode(all) {
            let file = folder.appending(path: own)
            if (try? Data(contentsOf: file)) != data {
                var error: NSError?
                NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &error) { try? data.write(to: $0, options: .atomic) }
            }
        }
        return all
    }
}

@MainActor final class ReminderService {
    func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }
    /// The system keeps 64 at most, so places and the ones you set yourself go first.
    func schedule(_ yours: [Reminder], _ coach: [Reminder], places: [(id: String, title: String, place: Place)]) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        var room = 60
        #if os(iOS)
        for p in places.prefix(15) {
            let content = UNMutableNotificationContent()
            content.title = p.title; content.body = p.place.words; content.sound = .default
            let region = CLCircularRegion(center: CLLocationCoordinate2D(latitude: p.place.latitude, longitude: p.place.longitude), radius: p.place.radius, identifier: p.id)
            region.notifyOnEntry = !p.place.leaving; region.notifyOnExit = p.place.leaving
            center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: UNLocationNotificationTrigger(region: region, repeats: false)))
            room -= 1
        }
        #endif
        // At least the next day or two of the coach's still fit.
        let mine = Array(yours.prefix(room - 10))
        for r in mine + coach.prefix(room - mine.count) {
            let content = UNMutableNotificationContent()
            content.title = r.title; content.body = r.body; content.sound = .default
            let c = (r.day + r.minute / 1440).ymd
            let when = DateComponents(year: c.year, month: c.month, day: c.day, hour: r.minute / 60 % 24, minute: r.minute % 60)
            center.add(UNNotificationRequest(identifier: r.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }
}

/// Reads runs, strength workouts and bedtimes. It never writes to Apple Health.
@MainActor final class HealthService {
    #if os(iOS)
    private let store = HKHealthStore()
    private var types: Set<HKObjectType> { [HKObjectType.workoutType(), HKCategoryType(.sleepAnalysis), HKQuantityType(.distanceWalkingRunning)] }
    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestPermission() async -> Bool {
        do { try await store.requestAuthorization(toShare: [], read: types); return true } catch { return false }
    }
    func samples(resetHour: Int) async -> [HealthMatch.Sample] {
        let start = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
        let range = HKQuery.predicateForSamples(withStart: start, end: nil)
        var out: [HealthMatch.Sample] = []
        let workouts = HKSampleQueryDescriptor(predicates: [.workout(range)], sortDescriptors: [])
        for w in (try? await workouts.result(for: store)) ?? [] {
            let day = Day(w.startDate, resetHour: resetHour), minutes = Int(w.duration / 60)
            switch w.workoutActivityType {
            case .running:
                let miles = w.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(for: .mile()) ?? 0
                out.append(.run(day: day, miles: miles))
            case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining, .hiking, .stairClimbing, .crossTraining:
                out.append(.strength(day: day, minutes: minutes))
            default: break
            }
        }
        let sleep = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: range)], sortDescriptors: [])
        for s in (try? await sleep.result(for: store)) ?? [] where s.value != HKCategoryValueSleepAnalysis.awake.rawValue {
            // Only sleep that starts in the evening counts as a bedtime.
            let day = Day(s.startDate, resetHour: resetHour)
            let minute = Int(s.startDate.timeIntervalSince(day.date()) / 60)
            if minute >= 19 * 60 { out.append(.asleep(day: day, minute: minute)) }
        }
        return out
    }
    #else
    var isAvailable: Bool { false }
    func requestPermission() async -> Bool { false }
    func samples(resetHour: Int) async -> [HealthMatch.Sample] { [] }
    #endif
}

enum WidgetBridge {
    static func publish(_ e: Engine, _ g: GameState, minute: Int) {
        WidgetSnapshot(e, g, minute: minute).write()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
