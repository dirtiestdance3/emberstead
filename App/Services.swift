import SwiftUI
import UserNotifications
import WidgetKit
#if os(iOS)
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
        if let data = try? SaveStore.encoder.encode(all) {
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
    func schedule(_ list: [Reminder]) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        for r in list.prefix(60) {
            let content = UNMutableNotificationContent()
            content.title = r.title; content.body = r.body; content.sound = .default
            let c = r.day.ymd
            let when = DateComponents(year: c.year, month: c.month, day: c.day, hour: r.minute / 60, minute: r.minute % 60)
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
