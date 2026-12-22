import SwiftUI
import WidgetKit

struct HearthEntry: TimelineEntry { var date: Date; var snapshot: WidgetSnapshot? }

struct HearthProvider: TimelineProvider {
    func placeholder(in context: Context) -> HearthEntry { HearthEntry(date: .now, snapshot: sample) }
    func getSnapshot(in context: Context, completion: @escaping (HearthEntry) -> Void) { completion(HearthEntry(date: .now, snapshot: WidgetSnapshot.read() ?? sample)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<HearthEntry>) -> Void) {
        // One entry an hour keeps the light and the next quest right without the app running.
        let s = WidgetSnapshot.read()
        let entries = (0..<12).map { HearthEntry(date: Date().addingTimeInterval(Double($0) * 3600), snapshot: s) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
    var sample: WidgetSnapshot { let e = Engine(Journal(), today: Day(.now)); return WidgetSnapshot(e, e.state(), minute: 720) }
}

struct HearthWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: HearthEntry
    var minute: Int { let c = Calendar.current.dateComponents([.hour, .minute], from: entry.date); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }

    var body: some View {
        // A snapshot from an earlier day would show the wrong quests.
        if let s = entry.snapshot, s.day == Day(entry.date, resetHour: 4) {
            let next = s.next.first { ($0.start ?? .max) >= minute } ?? s.next.first
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) { Text("\(s.streak)").font(.custom("Jersey20-Regular", size: 30)); Text("day streak").font(.custom("Jersey10-Regular", size: 17)) }
                    Text("\(s.done) of \(s.total) quests").font(.custom("Jersey10-Regular", size: 18))
                    Spacer(minLength: 0)
                    if let next {
                        Text(next.start.map(clock) ?? "Next up").font(.custom("Jersey10-Regular", size: 16)).opacity(0.85)
                        Text(next.title).font(.custom("Jersey20-Regular", size: 19)).lineLimit(2).minimumScaleFactor(0.8)
                    } else { Text("All done. Rest up.").font(.custom("Jersey20-Regular", size: 19)) }
                }
                Spacer(minLength: 0)
                if family != .systemSmall { WidgetPixels(canvas: Villager.draw(s.coach, cheer: s.done == s.total)).frame(width: 78).frame(maxHeight: .infinity, alignment: .bottom) }
            }
            .foregroundStyle(Color(red: 1, green: 0.96, blue: 0.87))
            .containerBackground(for: .widget) {
                ZStack {
                    WidgetPixels(canvas: Homestead(s.look(minute: minute)).frame(4).cropped(0, 66, 192, family == .systemSmall ? 192 : 92)).scaledToFill()
                    LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0.28)], startPoint: .leading, endPoint: .trailing)
                }
            }
        } else {
            Text("Open Emberstead to see today's board.").font(.custom("Jersey10-Regular", size: 19)).foregroundStyle(Color(red: 1, green: 0.96, blue: 0.87))
                .containerBackground(for: .widget) { Color(red: 0.29, green: 0.21, blue: 0.31) }
        }
    }
}

struct WidgetPixels: View {
    var canvas: PixelCanvas
    var body: some View {
        if let image { Image(decorative: image, scale: 1).interpolation(.none).resizable().aspectRatio(contentMode: .fit) }
    }
    var image: CGImage? {
        let data = canvas.px.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: data as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: canvas.w, height: canvas.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: canvas.w * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

@main
struct HearthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Hearth", provider: HearthProvider()) { HearthWidgetView(entry: $0) }
            .configurationDisplayName("Hearth").description("Your streak and the next quest.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
