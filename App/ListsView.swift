import SwiftUI

/// Tasks sorted into lists, the way Reminders does it: a few that fill themselves, and one for each goal.
struct ListsView: View {
    @Environment(Game.self) private var game
    var open: (TaskFilter) -> Void

    var body: some View {
        let board = game.board, going = game.state.story.filter { $0.horizon != .finished }
        let soon = going.filter { !GoalList.isLong($0) }, far = going.filter { GoalList.isLong($0) }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            tile(.scheduled, board)
            tile(.flagged, board)
            tile(.all, board)
            tile(.done, board)
        }
        if !soon.isEmpty { group("The next six months", soon, board) }
        if !far.isEmpty { group("Six months and beyond", far, board) }
        VStack(spacing: 8) { row(.other, board) }
        if going.isEmpty { Text("Every goal you add gets a list of its own here.").pixel(16, Theme.soft).fixedSize(horizontal: false, vertical: true) }
    }
    func group(_ title: String, _ goals: [GoalState], _ board: TaskBoard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).pixel(18, bold: true).accessibilityAddTraits(.isHeader)
            ForEach(goals) { g in row(.goal(g.id), board) }
        }
    }
    func tile(_ f: TaskFilter, _ board: TaskBoard) -> some View {
        let count = f == .done ? game.engine.finishedTasks().count : board.list(f).count
        return Button { open(f) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack { IconView(f.icon(game.state.story), size: 30); Spacer(); Text("\(count)").pixel(24, bold: true) }
                Text(f.title(game.state.story)).pixel(17, bold: true, Theme.soft).lineLimit(1).minimumScaleFactor(0.8)
            }
            .framed(padding: 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel(f.title(game.state.story)).accessibilityValue("\(count)")
    }
    func row(_ f: TaskFilter, _ board: TaskBoard) -> some View {
        let count = board.list(f).count
        return Button { open(f) } label: {
            HStack(spacing: 10) {
                IconView(f.icon(game.state.story), size: 26)
                Text(f.title(game.state.story)).pixel(18, bold: true).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Text("\(count)").pixel(17, Theme.soft)
                Text("›").pixel(20, bold: true, Theme.soft)
            }
            .frame(minHeight: 32).framed(padding: 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel(f.title(game.state.story)).accessibilityValue("\(count) to do")
    }
}

extension TaskFilter {
    var goalID: String? { if case .goal(let id) = self { id } else { nil } }
    func title(_ story: [GoalState]) -> String {
        switch self {
        case .scheduled: "Scheduled"
        case .all: "All"
        case .flagged: "Flagged"
        case .done: "Completed"
        case .other: "Everything else"
        case .goal(let id): story.first { $0.id == id }?.trail.title ?? "Goal"
        }
    }
    func icon(_ story: [GoalState]) -> Icon {
        switch self {
        case .scheduled: .calendar
        case .all: .scroll
        case .flagged: .flag
        case .done: .check
        case .other: .home
        case .goal(let id): story.first { $0.id == id }?.trail.face ?? .star
        }
    }
}

/// One list, with a line to add to it.
struct TaskListPage: View {
    @Environment(Game.self) private var game
    var filter: TaskFilter
    var close: () -> Void
    var openGoal: (String) -> Void

    var body: some View {
        let story = game.state.story
        HStack {
            Button(action: close) { HStack(spacing: 6) { Text("‹").pixel(20, bold: true); Text("Lists") } }.buttonStyle(.pixelQuiet).keyboardShortcut(.cancelAction).accessibilityLabel("Back to Lists")
            Spacer()
            if let id = filter.goalID { Button("See the goal") { openGoal(id) }.buttonStyle(.pixelQuiet) }
        }
        HStack(spacing: 10) {
            IconView(filter.icon(story), size: 34)
            Text(filter.title(story)).pixel(24, bold: true).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
        if filter == .done { finished } else { TaskGroups(filter: filter) }
    }
    @ViewBuilder var finished: some View {
        let done = game.engine.finishedTasks()
        Text(done.isEmpty ? "Nothing finished in the last 30 days." : "The last 30 days").pixel(16, Theme.soft)
        // Lazy, since a month of a full routine runs to hundreds.
        LazyVStack(spacing: 8) {
            ForEach(done) { t in
                HStack(spacing: 10) {
                    IconView(Icon(t.area), size: 22)
                    Text(t.title).pixel(17, Theme.soft).strikethrough(color: Theme.soft)
                    Spacer(minLength: 4)
                    Text(t.day == game.today ? "Today" : t.day == game.today - 1 ? "Yesterday" : t.day.short).pixel(15, Theme.soft)
                }
                .framed(Theme.inset, padding: 9)
            }
        }
    }
}

/// A list's tasks under headings, with a line to add more. Used on its own page and on a goal's.
struct TaskGroups: View {
    @Environment(Game.self) private var game
    var filter: TaskFilter
    @State private var open: OpenQuest?

    var body: some View {
        let board = game.board, groups = board.sections(filter), story = game.state.story
        QuickAdd(goal: filter.goalID, undated: filter != .scheduled, flag: filter == .flagged)
            .sheet(item: $open) { QuestDetail(block: $0.block, day: $0.day) }
        if groups.isEmpty { Text(filter == .flagged ? "Nothing flagged. Swipe a task left to flag it." : "Nothing here yet. Add the next small step above.").pixel(17, Theme.soft).fixedSize(horizontal: false, vertical: true) }
        ForEach(groups, id: \.title) { g in
            VStack(alignment: .leading, spacing: 8) {
                Text(g.title).pixel(16, bold: true, g.title == "Late" ? Theme.accent : Theme.soft).accessibilityAddTraits(.isHeader)
                ForEach(g.items) { t in TaskRow(task: t, goal: goal(of: t, board, story)) { open = OpenQuest(block: t.block, day: t.day ?? game.today) } }
            }
        }
    }
    /// On a goal's own list, there's no need to say which goal.
    func goal(of t: TaskItem, _ board: TaskBoard, _ story: [GoalState]) -> Trail? {
        guard filter.goalID == nil, let id = board.goalOf[t.id] else { return nil }
        return story.first { $0.id == id }?.trail
    }
}

/// One task in a list: tap the box to finish it, tap the rest for details, swipe left to flag, move or remove it.
struct TaskRow: View {
    @Environment(Game.self) private var game
    var task: TaskItem
    /// The goal whose list it's on, if that's worth showing.
    var goal: Trail?
    var open: () -> Void
    @State private var box = QuestRow.Box()
    @State private var slide = Slide()

    /// A repeating task can only be done on its day.
    var locked: Bool { !task.block.isSingle && (task.day.map { $0 > game.today } ?? false) }
    var actions: [SwipeAction] {
        let b = task.block
        var out = [SwipeAction(title: b.flagged == true ? "Unflag" : "Flag", icon: .flag, color: Color(hex: 0xC9862A)) { game.flag(b) }]
        if b.isSingle, task.day != game.today { out.append(.init(title: "Today", icon: .sun, color: Color(hex: 0x4D86B8)) { game.bringToToday(b) }) }
        out.append(.init(title: "Remove", icon: .rest, color: Color(hex: 0x7A5C9E)) { game.discard(b) })
        return out
    }
    var body: some View { SwipeRow(actions: actions, slide: slide) { row } }
    var row: some View {
        let b = task.block
        return HStack(spacing: 12) {
            CheckBox(state: task.quest) { if slide.isTap { game.finish(task, from: CGPoint(x: box.frame.midX, y: box.frame.midY)) } }.disabled(locked)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { box.frame = $0 }
            Button { if slide.isTap { open() } } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        TaskTitle(block: b)
                        if !meta.isEmpty { Text(meta).pixel(15, task.late ? Theme.accent : Theme.soft).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 0)
                    TaskMarks(block: b)
                    if let goal { IconView(goal.face, size: 20).opacity(0.9).accessibilityElement().accessibilityLabel("On the list for \(goal.title)") }
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityHint("Shows details")
        }
        .framed(padding: 8)
    }
    var meta: String {
        let b = task.block
        var parts: [String] = []
        if let d = task.day {
            let near = d == game.today || d == game.today + 1
            if task.late { parts.append(away(d - game.today)) } else if !near { parts.append(d - game.today < 7 ? d.weekdayName : d.short) }
            if b.start != nil { parts.append(b.timeText) }
        }
        if !b.isSingle { parts.append(b.repeats.words(game.today)) }
        if !b.steps.isEmpty { parts.append("\(b.steps.count) step\(b.steps.count == 1 ? "" : "s")") }
        return parts.joined(separator: " · ")
    }
}

/// The name, with its priority in front.
struct TaskTitle: View {
    var block: Block
    var done = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if let p = block.priority { Text(p.marks).pixel(19, bold: true, Theme.accent).accessibilityLabel("\(p.title) priority") }
            Text(block.title).pixel(19, bold: true, done ? Theme.soft : Theme.ink).strikethrough(done, color: Theme.soft)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Small signs for a flag, a reminder and a place.
struct TaskMarks: View {
    var block: Block
    var body: some View {
        HStack(spacing: 4) {
            if block.alert != nil { IconView(.bell, size: 16).accessibilityElement().accessibilityLabel("Reminder set") }
            if block.place != nil { IconView(.map, size: 16).accessibilityElement().accessibilityLabel("Reminder at a place") }
            if block.flagged == true { IconView(.flag, size: 18).accessibilityElement().accessibilityLabel("Flagged") }
        }
    }
}
