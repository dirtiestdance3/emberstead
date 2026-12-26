import SwiftUI
#if os(iOS)
import CoreLocation
import MapKit

/// Finds places by name, or takes where you are now. What you type goes to Apple's map search, and nowhere else.
@MainActor @Observable final class PlaceFinder: NSObject, CLLocationManagerDelegate {
    struct Found: Identifiable { let id = UUID(); var place: Place; var address: String }
    private(set) var found: [Found] = []
    private(set) var note = ""
    private(set) var busy = false
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var use: ((Place) -> Void)?

    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyHundredMeters }

    private static let off = "Location is off for Emberstead. Turn it on in the Settings app, under Privacy & Security."
    /// A reminder at a place only works once the app may use your location.
    func allow() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: note = PlaceFinder.off
        default: break
        }
    }
    func search(_ text: String) async {
        let words = text.trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else { return }
        busy = true; note = ""; defer { busy = false }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = words
        if let here = manager.location?.coordinate { request.region = MKCoordinateRegion(center: here, latitudinalMeters: 40_000, longitudinalMeters: 40_000) }
        let items = (try? await MKLocalSearch(request: request).start())?.mapItems ?? []
        found = items.prefix(6).map { i in
            let c = i.placemark.coordinate
            return Found(place: Place(name: i.name ?? words, latitude: c.latitude, longitude: c.longitude), address: i.placemark.title ?? "")
        }
        if found.isEmpty { note = "Nothing found. Try adding the street or the town." }
    }
    func here(_ use: @escaping (Place) -> Void) {
        self.use = use; note = ""
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: note = PlaceFinder.off; self.use = nil
        default: busy = true; manager.requestLocation()
        }
    }
    func clear() { found = [] }

    private func decided() {
        guard use != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: break
        case .denied, .restricted: note = PlaceFinder.off; use = nil
        default: busy = true; manager.requestLocation()
        }
    }
    private func arrived(_ latitude: Double, _ longitude: Double) {
        busy = false
        use?(Place(name: "This spot", latitude: latitude, longitude: longitude)); use = nil
    }
    private func failed() { busy = false; if use != nil { note = "Couldn't find where you are. Try searching instead."; use = nil } }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { Task { @MainActor in self.decided() } }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        let latitude = c.latitude, longitude = c.longitude
        Task { @MainActor in self.arrived(latitude, longitude) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { Task { @MainActor in self.failed() } }
}

/// Picks the place for a reminder.
struct PlaceField: View {
    @Binding var place: Place?
    var repeating: Bool
    @State private var finder = PlaceFinder()
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let p = place {
                HStack(spacing: 8) {
                    IconView(.map, size: 22)
                    TextField("Name", text: Binding(get: { p.name }, set: { place?.name = $0 })).textFieldStyle(.plain).font(Theme.font(17, bold: true)).foregroundStyle(Theme.ink)
                    Button("Remove") { place = nil }.buttonStyle(.pixelQuiet).accessibilityLabel("Remove the place")
                }
                PixelSegments(options: [(false, "Arriving"), (true, "Leaving")], selection: Binding(get: { p.leaving }, set: { place?.leaving = $0 }))
                if repeating { Text("For something that repeats, open Emberstead on the day so the place is set.").pixel(15, Theme.soft).fixedSize(horizontal: false, vertical: true) }
            } else {
                EditorField("Remind me at a place") { TextField("Store, gym or address", text: $text).textFieldStyle(.plain).submitLabel(.search).onSubmit { Task { await finder.search(text) } } }
                HStack {
                    Button("Search") { Task { await finder.search(text) } }.buttonStyle(.pixelQuiet).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Where I am now") { finder.here { place = $0 } }.buttonStyle(.pixelQuiet)
                    if finder.busy { ProgressView() }
                }
                ForEach(finder.found) { f in
                    Button { place = f.place; finder.clear(); finder.allow() } label: {
                        VStack(alignment: .leading, spacing: 0) { Text(f.place.name).pixel(17, bold: true); Text(f.address).pixel(14, Theme.soft).multilineTextAlignment(.leading) }
                            .frame(maxWidth: .infinity, alignment: .leading).framed(Theme.inset, padding: 8).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            if !finder.note.isEmpty { Text(finder.note).pixel(15, Theme.accent).fixedSize(horizontal: false, vertical: true) }
        }
    }
}
#else
/// A Mac stays put, so places are picked on the iPhone. The Mac shows them and can take them off.
struct PlaceField: View {
    @Binding var place: Place?
    var repeating: Bool
    var body: some View {
        if let p = place {
            HStack(spacing: 8) { IconView(.map, size: 22); Text(p.words).pixel(17); Spacer(); Button("Remove") { place = nil }.buttonStyle(.pixelQuiet).accessibilityLabel("Remove the place") }
        } else { Text("Reminders at a place are set on your iPhone.").pixel(15, Theme.soft) }
    }
}
#endif
