import Foundation
import CoreLocation
import SwiftUI
import WidgetKit
import ShabbatTimesCore

private struct Entry: TimelineEntry {
    let date: Date
    let schedule: WidgetScheduleEntry?
    let message: String
    let travel: TravelCheck?

    init(date: Date, schedule: WidgetScheduleEntry? = nil, message: String = "", travel: TravelCheck? = nil) {
        self.date = date
        self.schedule = schedule
        self.message = message
        self.travel = travel
    }
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, message: "Open Shabbat Times to set your location")
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let now = Date()
        completion(makeEntries(from: now, until: now.addingTimeInterval(1)).first
                   ?? Entry(date: now, message: "Open Shabbat Times to set your location"))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task { @MainActor in
            let settings = WidgetSettingsStore.read()
            let travel: TravelCheck?
            if let place = settings?.place {
                travel = await WidgetLocationCheck(place: place).check()
            } else { travel = nil }
            let now = Date()
            let horizon = now.addingTimeInterval(14 * 86_400)
            var entries = makeEntries(from: now, until: horizon, settings: settings, travel: travel)
            if entries.first?.schedule == nil {
                completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
                return
            }
            entries.append(Entry(date: horizon, message: "Open Shabbat Times to refresh"))
            // Retain the long offline schedule, but request a fresh location
            // check periodically. WidgetKit controls when this actually runs.
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
        }
    }

    private func makeEntries(from start: Date, until end: Date,
                             settings: AppSettings? = WidgetSettingsStore.read(),
                             travel: TravelCheck? = nil) -> [Entry] {
        guard let settings, settings.place != nil else {
            return [Entry(date: start, message: "Open Shabbat Times to set your location")]
        }
        do {
            let configuration = try settings.configuration
            let options = WidgetSeasonalOptions(chanukah: settings.showChanukah,
                                                omer: settings.showOmer, rain: settings.showRain)
            return try WidgetSchedule(configuration: configuration, options: options)
                .entries(from: start, until: end)
                .map {
                    let status = travel == .nearby && $0.date.timeIntervalSince(start) >= 24 * 3600
                        ? TravelCheck.unverified : travel
                    return Entry(date: $0.date, schedule: $0, travel: status)
                }
        } catch {
            return [Entry(date: start, message: "Open Shabbat Times to check your settings")]
        }
    }
}

/// A widget may be unable to obtain a fix even with permission. Never
/// request authorization here, block a timeline indefinitely, or save a fix.
@MainActor private final class WidgetLocationCheck: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let place: SavedPlace
    private var continuation: CheckedContinuation<TravelCheck, Never>?

    init(place: SavedPlace) {
        self.place = place
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func check() async -> TravelCheck {
        guard manager.isAuthorizedForWidgetUpdates else { return .unverified }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                self.finish(.unverified)
            }
        }
    }

    private func finish(_ result: TravelCheck) {
        guard let continuation else { return }
        self.continuation = nil
        manager.stopUpdatingLocation()
        continuation.resume(returning: result)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last, abs(fix.timestamp.timeIntervalSinceNow) < 600 else {
            finish(.unverified)
            return
        }
        let saved = CLLocation(latitude: place.latitude, longitude: place.longitude)
        finish(TravelCheck.classify(distanceMetres: fix.distance(from: saved),
                                    accuracyMetres: fix.horizontalAccuracy + max(0, place.horizontalAccuracy ?? 0)))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(.unverified)
    }
}

private struct WidgetContent: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let schedule = entry.schedule {
                let events = schedule.snapshot.scheduledPeriod.events
                let pending = events.filter { ($0.time.instant ?? .distantFuture) >= schedule.date }
                let compactEvents = pending.isEmpty ? events : pending
                ViewThatFits(in: .vertical) {
                    content(schedule, events: events, showNotes: true, compact: false)
                    content(schedule, events: events, showNotes: true, compact: true)
                    content(schedule, events: events, showNotes: false, compact: true)
                    content(schedule, events: Array(compactEvents.prefix(2)), showNotes: false, compact: true)
                    content(schedule, events: Array(compactEvents.prefix(1)), showNotes: false, compact: true)
                }
            } else {
                Text(entry.message).font(.headline)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
    }

    private func content(_ schedule: WidgetScheduleEntry, events: [TimedHolyDayEvent],
                         showNotes: Bool, compact: Bool) -> some View {
        let snapshot = schedule.snapshot
        let location = snapshot.configuration.location
        let total = snapshot.scheduledPeriod.events.count
        let parsha = snapshot.scheduledPeriod.period.days.flatMap(\.parashot)
        let ordinaryShabbat = snapshot.scheduledPeriod.period.days.count == 1 &&
            snapshot.scheduledPeriod.period.days.first?.isShabbat == true &&
            snapshot.scheduledPeriod.period.days.first?.festivals.contains(where: { $0.isFullFestival }) == false
        let spacious = family == .systemLarge && !compact
        return VStack(alignment: .leading, spacing: spacious ? 12 : 3) {
            if ordinaryShabbat {
                Text((["Shabbat"] + parsha).joined(separator: " "))
                    .font(spacious ? .title2 : .headline).lineLimit(2)
            } else {
                Text("Candles").font(spacious ? .title2 : .headline)
            }
            if family == .systemMedium && events.count > 2 {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 4) {
                    ForEach(Array(events.enumerated()), id: \.offset) { _, item in
                        row(item, zone: location.timeZone, now: schedule.date, ordinary: ordinaryShabbat, compact: true)
                    }
                }
            } else {
                ForEach(Array(events.enumerated()), id: \.offset) { _, item in
                    row(item, zone: location.timeZone, now: schedule.date, ordinary: ordinaryShabbat, compact: compact)
                }
            }
            if events.count < total {
                Text("+\(total - events.count) more in app").font(.caption2)
            }
            if showNotes {
                ForEach(Array(schedule.notes.enumerated()), id: \.offset) { _, note in
                    Text("\(note.title): \(note.text)")
                        .font(spacious ? .body : .caption2).lineLimit(2)
                }
            }
            if snapshot.phase == .timingUnavailable {
                Text("Consult local guidance").font(.caption2)
            }
            HStack(spacing: 3) {
                Image(systemName: "location")
                Text(locationLabel(location)).lineLimit(1)
                if location.source == .measured { Text("*").fixedSize() }
            }
            .font(.caption2)
            .accessibilityElement(children: .combine)
            if entry.travel == .away {
                Label("Away from saved location", systemImage: "exclamationmark.triangle").font(.caption2)
            } else if entry.travel == .unverified {
                Text("Location not verified").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ item: TimedHolyDayEvent, zone: TimeZone, now: Date,
                     ordinary: Bool, compact: Bool) -> some View {
        let date = item.time.instant ?? (try? item.event.civilDate.interval(in: zone).start)
        let label: String
        if item.event.kind == .finalHavdalah {
            label = "Havdalah"
        } else if ordinary {
            label = "Light"
        } else {
            let day = item.event.enteringDay
            var names = day.isShabbat ? ["Shabbat"] : []
            names += day.festivals.filter(\.isFullFestival).map { "\($0.festival.rawValue) \($0.day)" }
            label = names.joined(separator: "/")
        }
        let day = date.map { format($0, zone: zone, template: "EEE") } ?? ""
        let qualifier = item.event.kind == .lightingBeforeSunset ? "by" : "after"
        let time = item.time.instant.map { format($0, zone: zone, template: "jm") }
        let font: Font = compact || family == .systemSmall ? .caption2 : family == .systemLarge ? .title3 : .subheadline
        return HStack(spacing: 3) {
            Text(label).lineLimit(2).minimumScaleFactor(0.85)
            Spacer(minLength: 1)
            Text(time.map { "\(qualifier) \($0), \(day)" } ?? "Unavailable")
                .fontWeight(.semibold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
        }
        .font(font)
        .foregroundStyle(item.time.instant.map { $0 < now } == true ? Color.secondary : Color.primary)
        .accessibilityElement(children: .combine)
        .accessibilityHint(item.event.requiresExistingFlame ? "From an existing flame" : "")
    }

    private func locationLabel(_ location: CalculationLocation) -> String {
        if location.name == "Measured location" || location.name.contains("°") || location.name.isEmpty {
            return String(format: "%.2f° %@ %.2f° %@", abs(location.latitude),
                          location.latitude < 0 ? "S" : "N", abs(location.longitude),
                          location.longitude < 0 ? "W" : "E")
        }
        if family == .systemSmall {
            return location.name.components(separatedBy: ",").first ?? location.name
        }
        return location.name
    }

    private func format(_ date: Date, zone: TimeZone, template: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}

@main
struct ShabbatTimesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSettingsStore.widgetKind, provider: Provider()) { entry in
            WidgetContent(entry: entry)
        }
        .configurationDisplayName("Shabbat & Yom Tov")
        .description("The next candle lighting and Havdalah times for your saved location.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
