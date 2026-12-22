import SwiftUI
import UniformTypeIdentifiers

/// You, your coach and the app: clothes, progress, settings.
struct YouSheet: View {
    enum Part: String { case wardrobe, progress, settings }
    @Environment(Game.self) private var game
    @Environment(Stage.self) private var stage
    @Environment(\.dismiss) private var dismiss
    @State private var part = Demo.argument("-you").flatMap(Part.init(rawValue:)) ?? .wardrobe

    var body: some View {
        Page(maxWidth: 680) {
            HStack(spacing: 10) {
                PixelSegments(options: [(.wardrobe, "Clothes"), (.progress, "Progress"), (.settings, "Settings")], selection: $part)
                Button("Close") { dismiss() }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction)
            }
            switch part {
            case .wardrobe: VStack(alignment: .leading, spacing: 16) { WardrobeView() }.dreamy()
            case .progress: ProgressPage()
            case .settings: SettingsView()
            }
        }
        .frame(minWidth: 340, idealWidth: 560, minHeight: 460, idealHeight: 740)
        // The tour and practice runs happen behind this sheet, so it steps aside.
        .onChange(of: stage.walk != nil) { _, on in if on { dismiss() } }
    }
}

/// Dress the coach or yourself: build, skin, hair, clothes, hats and accessories.
struct WardrobeView: View {
    enum Who: Hashable { case coach, player }
    @Environment(Game.self) private var game
    @State private var who: Who = .coach

    var look: Look { who == .coach ? game.profile.coach : game.profile.player }
    func change(_ f: (inout Look) -> Void) { game.update { p in if who == .coach { f(&p.coach) } else { f(&p.player) } } }

    var body: some View {
        PixelSegments(options: [(.coach, game.profile.coachName), (.player, "You")], selection: $who)
        VStack(spacing: 10) {
            TimelineView(.periodic(from: .now, by: 0.5)) { t in
                PixelImage(Villager.draw(look, frame: Int(t.date.timeIntervalSinceReferenceDate * 2)), label: who == .coach ? "Your coach" : "Your character")
            }
            .frame(height: 190)
            NameField(title: who == .coach ? "Coach's name" : "Your name", text: who == .coach ? game.profile.coachName : game.profile.playerName) { n in
                game.update { if who == .coach { $0.coachName = n.isEmpty ? "Bramble" : n } else { $0.playerName = n } }
            }
            .id(who)
        }
        .frame(maxWidth: .infinity).framed(Theme.inset)
        LookOptions(look: look, change: change)
        ForEach(ShopItem.Slot.allCases.filter { $0 != .decoration }) { slot in
            SectionTitle(slot.title)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if slot == .hat || slot == .extra {
                        tile(slot == .hat ? noHat : noExtra, "None", on: (slot == .hat ? look.hat : look.extra) == "none", locked: false) { change { if slot == .hat { $0.hat = "none" } else { $0.extra = "none" } } }
                    }
                    ForEach(Shop.items.filter { $0.slot == slot }) { i in
                        let on = look.wearing(i) == look, owned = game.owns(i)
                        tile(look.wearing(i), owned ? i.name : "\(i.cost) coins", on: on, locked: !owned) {
                            if owned { change { $0 = $0.wearing(i) } } else { game.notice = "\(i.name): \(i.cost) coins in the cottage shop." }
                        }
                        .accessibilityLabel(owned ? i.name : "\(i.name), locked, \(i.cost) coins")
                    }
                }
            }
        }
    }
    var noHat: Look { var l = look; l.hat = "none"; return l }
    var noExtra: Look { var l = look; l.extra = "none"; return l }
    func tile(_ l: Look, _ name: String, on: Bool, locked: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            VStack(spacing: 4) {
                PixelImage(Villager.draw(l)).frame(height: 76).opacity(locked ? 0.45 : 1).overlay(alignment: .bottomTrailing) { if locked { IconView(.lock, size: 20) } }
                Text(name).pixel(14, bold: on).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(width: 84).framed(on ? Theme.inset : Theme.card, border: on ? Theme.button : Theme.frame, padding: 8)
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct NameField: View {
    var title: String
    var text: String
    var save: (String) -> Void
    @State private var draft = ""
    @FocusState private var focused: Bool
    var body: some View {
        TextField(title, text: $draft).textFieldStyle(.plain).multilineTextAlignment(.center)
            .font(Theme.font(20, bold: true)).foregroundStyle(Theme.ink).focused($focused)
            .padding(10).frame(maxWidth: 260).background { PixelRect().fill(Theme.paper) }
            .onAppear { draft = text }
            .onSubmit { commit() }
            .onChange(of: focused) { _, now in if !now { commit() } }
            .accessibilityLabel(title)
    }
    func commit() { let n = String(draft.trimmingCharacters(in: .whitespaces).prefix(20)); if n != text { save(n) } }
}

struct LookOptions: View {
    var look: Look
    var change: ((inout Look) -> Void) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Gender").pixel(16, Theme.soft)
            PixelSegments(options: Build.allCases.map { ($0, $0.title) }, selection: Binding(get: { look.build }, set: { v in change { $0.build = v } }))
            Text("Skin").pixel(16, Theme.soft)
            swatches(Villager.skins.map(\.0), look.skin, "Skin tone") { i in change { $0.skin = i } }
            Text("Hair").pixel(16, Theme.soft)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 6)], spacing: 6) {
                ForEach(HairStyle.allCases) { h in
                    let on = look.hair == h
                    Button { change { $0.hair = h } } label: {
                        Text(h.title).pixel(16, bold: on, on ? Theme.cream : Theme.ink).frame(maxWidth: .infinity, minHeight: 44).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) }
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            swatches(Villager.hairs.map(\.0), look.hairColor, "Hair color") { i in change { $0.hairColor = i } }
        }
        .framed()
    }
    func swatches(_ colors: [RGB], _ on: Int, _ name: String, _ pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 4) {
            ForEach(colors.indices, id: \.self) { i in
                Button { pick(i) } label: {
                    ZStack { PixelRect(step: 2).fill(i == on ? Theme.button : Theme.edge); PixelRect(step: 2, inset: i == on ? 4 : 2).fill(Color(hex: colors[i])) }
                        .frame(maxWidth: 44, minHeight: 40).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("\(name) \(i + 1)").accessibilityAddTraits(i == on ? .isSelected : [])
            }
        }
    }
}

struct ProgressPage: View {
    @Environment(Game.self) private var game
    var body: some View {
        let g = game.state
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
            stat("\(g.streak)", "day streak", .flame); stat("\(g.bestStreak)", "best streak", .crown)
            stat("\(g.questsDone)", "quests done", .scroll); stat(String(format: "%.1f", g.totalMiles), "miles", .run)
            stat(String(format: "%.0f", Double(g.totalStudyMinutes) / 60), "study hours", .study); stat("\(g.restTokens)", "rest tokens", .token)
        }
        if g.embers > 0 { Text("Embers: three good days in a row brings back \(g.embers) days of your last streak. You have \(g.emberDays) so far.").pixel(17).framed(Theme.inset) }
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Last 5 weeks")
            let start = game.today.weekStart - 28
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach((0..<35).map { start + $0 }) { d in
                    let s = g.status[d] ?? (d > game.today ? .future : .before)
                    PixelRect(step: 2).fill(s == .kept ? Theme.leaf : s == .rested ? Theme.gold : s == .missed ? Theme.accent.opacity(0.45) : Theme.inset)
                        .frame(height: 26).overlay { Text("\(d.dayOfMonth)").pixel(13, s == .kept ? Theme.cream : Theme.soft) }
                        .accessibilityElement().accessibilityLabel(d.long).accessibilityValue(s.rawValue)
                }
            }
            Text("Green days kept the streak, gold days were rest.").pixel(15, Theme.soft)
        }
        .framed()
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Habit streaks", note: "days it was on the plan")
            ForEach(Area.earning) { a in
                HStack(spacing: 8) { IconView(Icon(a), size: 22); Text(a.title).pixel(17); Spacer(); Text("\(g.areaStreak[a] ?? 0)").pixel(18, bold: true) }
            }
        }
        .framed()
    }
    func stat(_ n: String, _ name: String, _ icon: Icon) -> some View {
        HStack(spacing: 10) { IconView(icon, size: 32); VStack(alignment: .leading, spacing: 0) { Text(n).pixel(24, bold: true); Text(name).pixel(15, Theme.soft) }; Spacer(minLength: 0) }.framed()
            .accessibilityElement(children: .combine)
    }
}

struct SettingsView: View {
    @Environment(Game.self) private var game
    @Environment(\.dismiss) private var dismiss
    @Environment(Stage.self) private var stage
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("fullOpening") private var fullOpening = false
    @AppStorage("sounds") private var sounds = true
    @State private var choosingFolder = false
    @State private var importing = false
    @State private var exporting = false
    @State private var folder: String?
    @State private var inCloud = true
    @State private var changes = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Practice run")
            Text("Play days forward on a copy of your homestead and watch your goals come home. Change anything along the way. Nothing here is touched.").pixel(16).fixedSize(horizontal: false, vertical: true)
            Button("Start a practice run") { dismiss(); stage.startPractice() }.buttonStyle(.pixel).disabled(stage.practice != nil)
            if reduced {
                SectionTitle("Opening")
                Toggle(isOn: $fullOpening) { Text("Fall from the clouds").pixel(17) }
                Text("Reduce Motion is on for this device, so the opening fades in instead. Turn this on to see the whole fall.").pixel(15, Theme.soft).fixedSize(horizontal: false, vertical: true)
            }
            SectionTitle("The tour")
            Button("Show me around again") { stage.showAround(game, goal: nil) }.buttonStyle(.pixelQuiet)
            SectionTitle("Music")
            Toggle(isOn: Binding(get: { stage.music.on }, set: { _ in stage.music.toggle() })) { Text("Play music").pixel(17) }
            Text("Calm while you set things up, brighter once you're under way.").pixel(15, Theme.soft)
            Toggle(isOn: $sounds) { Text("Play sounds").pixel(17) }
        }
        .framed()
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Reminders")
            Toggle(isOn: Binding(get: { game.profile.reminders }, set: { v in game.update { $0.reminders = v }; if v { Task { await game.askForReminders() } } })) { Text("Key moments").pixel(17) }
            Text("Up to 4 a day: morning, before training, a nudge in the evening if the minimum isn't done, and wind down. Quiet while you work and sleep.").pixel(15, Theme.soft)
            if game.healthAvailable {
                SectionTitle("Apple Health")
                if game.profile.health { Text("Runs, strength workouts and bedtimes fill in by themselves.").pixel(16); Button("Stop using Apple Health") { game.update { $0.health = false } }.buttonStyle(.pixelQuiet) }
                else { Button("Connect Apple Health") { Task { await game.connectHealth() } }.buttonStyle(.pixel) }
            }
        }
        .framed()
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Sync iPhone and Mac")
            Text(folder.map { "Syncing through the folder “\($0)”." } ?? "Pick the same iCloud Drive folder on each device. Changes travel between them on their own.").pixel(16).fixedSize(horizontal: false, vertical: true)
            if folder != nil, !inCloud {
                Text("This folder isn't in iCloud Drive, so your other devices can't see it. Choose a folder in iCloud Drive to connect them.").pixel(16, bold: true, Theme.accent).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(folder == nil ? "Choose folder" : "Change folder") { choosingFolder = true }.buttonStyle(.pixel)
                if folder != nil { Button("Stop syncing") { game.sync.forget(); folder = nil }.buttonStyle(.pixelQuiet) }
            }
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { r in
                if case .success(let url) = r { Task { await game.useSyncFolder(url); folder = game.sync.folderName; changes += 1 } }
            }
            HStack {
                Button("Save a backup") { exporting = true }.buttonStyle(.pixelQuiet)
                    .fileExporter(isPresented: $exporting, document: BackupFile(data: game.exportData()), contentType: .json, defaultFilename: "Emberstead backup") { _ in }
                Button("Load a backup") { importing = true }.buttonStyle(.pixelQuiet)
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
                        guard case .success(let url) = r else { return }
                        let open = url.startAccessingSecurityScopedResource(); defer { if open { url.stopAccessingSecurityScopedResource() } }
                        if let d = try? Data(contentsOf: url) { game.importBackup(d) }
                    }
            }
        }
        .framed()
        .onAppear { folder = game.sync.folderName }
        .task(id: "\(folder ?? "")\(changes)") { inCloud = await game.sync.isInCloud() ?? true }
        RoutineFileCard(folder: folder)
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Bonus XP")
            Text("These areas earn half again as much.").pixel(16, Theme.soft)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 6)], spacing: 6) {
                ForEach(Area.earning) { a in
                    let on = game.profile.focus.contains(a)
                    Button { game.update { p in if on { p.focus.removeAll { $0 == a } } else { p.focus.append(a) } } } label: {
                        HStack(spacing: 5) { IconView(Icon(a), size: 20); Text(a.title).pixel(16, bold: on, on ? Theme.cream : Theme.ink) }
                            .frame(maxWidth: .infinity, minHeight: 44).background { PixelRect(step: 2).fill(on ? Theme.button : Theme.inset) }
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            SectionTitle("Display")
            Toggle(isOn: Binding(get: { game.profile.readableText }, set: { v in game.update { $0.readableText = v } })) { Text("Easy-read text").pixel(17) }
            Stepper(value: Binding(get: { game.profile.resetHour }, set: { v in game.update { $0.resetHour = v } }), in: 0...10) { Text("A new day starts at \(clock(game.profile.resetHour * 60))").pixel(17) }
        }
        .framed()
        Text("Everything is stored on your devices. Emberstead has no account, no ads and no tracking.").pixel(15, Theme.soft)
    }
}

/// Where the routine file is, whether it's in step with the app, and what's wrong if not.
struct RoutineFileCard: View {
    @Environment(Game.self) private var game
    var folder: String?
    @State private var loading = false
    @State private var saving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Routine file", note: game.engine.routine.name)
            if let folder {
                Text("Your whole routine is in “\(Routine.fileName)”, in the folder “\(folder)”. Edit it anywhere and the app follows. Edit in the app and the file follows.").pixel(16).fixedSize(horizontal: false, vertical: true)
                if let p = game.pendingRoutine, p.inFolder {
                    Text("The file now holds “\(p.name)”: \(p.summary.text). Load it?").pixel(17, bold: true, Theme.accent).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Load it") { Task { await game.acceptRoutine() } }.buttonStyle(.pixel)
                        Button("Keep mine") { Task { await game.declineRoutine() } }.buttonStyle(.pixelQuiet)
                    }
                } else if game.routineProblems.isEmpty {
                    if let t = game.routineChecked {
                        HStack(spacing: 8) { IconView(.check, size: 20); Text("In step with the app at \(clock(Game.minute(of: t)))").pixel(16, Theme.good) }.accessibilityElement(children: .combine)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("The file needs a fix. Your last good routine is still active.").pixel(17, bold: true, Theme.accent).fixedSize(horizontal: false, vertical: true)
                        ForEach(Array(game.routineProblems.prefix(6).enumerated()), id: \.offset) { _, p in Text(p.description).pixel(16).fixedSize(horizontal: false, vertical: true) }
                        if game.routineProblems.count > 6 { Text("And \(game.routineProblems.count - 6) more.").pixel(15, Theme.soft) }
                    }
                    .framed(Theme.inset)
                    Button("Use the app's version instead") { Task { await game.replaceRoutineFile() } }.buttonStyle(.pixelQuiet)
                }
                #if os(macOS)
                Button("Show in Finder") { Task { if let u = await game.sync.routineURL() { NSWorkspace.shared.activateFileViewerSelecting([u]) } } }.buttonStyle(.pixel)
                #endif
            } else {
                Text("Choose a sync folder above, and your whole routine appears there as one file you can edit from any device.").pixel(16).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Load a routine") { loading = true }.buttonStyle(.pixelQuiet)
                    .fileImporter(isPresented: $loading, allowedContentTypes: [.json, .plainText]) { r in if case .success(let u) = r { game.openRoutine(u) } }
                Button("Save a copy") { saving = true }.buttonStyle(.pixelQuiet)
                    .fileExporter(isPresented: $saving, document: BackupFile(data: game.routineCopy), contentType: .json, defaultFilename: game.engine.routine.name) { _ in }
            }
        }
        .framed()
    }
}

struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
