import Foundation
import SwiftUI
import WidgetKit
import ShabbatTimesCore

private struct Entry: TimelineEntry {
    let date: Date
    let schedule: WidgetScheduleEntry?
    let message: String

    init(date: Date, schedule: WidgetScheduleEntry? = nil, message: String = "") {
        self.date = date
        self.schedule = schedule
        self.message = message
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
        let now = Date()
        let horizon = now.addingTimeInterval(14 * 86_400)
        var entries = makeEntries(from: now, until: horizon)
        if entries.first?.schedule == nil {
            completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
            return
        }
        // Ask for a replacement two days before expiry; if the OS delays it,
        // the last precomputed entry warns the user rather than showing old times.
        entries.append(Entry(date: horizon, message: "Open Shabbat Times to refresh"))
        completion(Timeline(entries: entries, policy: .after(horizon.addingTimeInterval(-2 * 86_400))))
    }

    private func makeEntries(from start: Date, until end: Date) -> [Entry] {
        guard let settings = WidgetSettingsStore.read(), settings.place != nil else {
            return [Entry(date: start, message: "Open Shabbat Times to set your location")]
        }
        do {
            let configuration = try settings.configuration
            let options = WidgetSeasonalOptions(chanukah: settings.showChanukah,
                                                omer: settings.showOmer, rain: settings.showRain)
            return try WidgetSchedule(configuration: configuration, options: options)
                .entries(from: start, until: end)
                .map { Entry(date: $0.date, schedule: $0) }
        } catch {
            return [Entry(date: start, message: "Open Shabbat Times to check your settings")]
        }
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
                // Prefer all event times; drop optional details first and show
                // an explicit count if a smaller or large-text widget cannot fit.
                ViewThatFits(in: .vertical) {
                    content(schedule, events: events, showNotes: true, showParsha: true)
                    content(schedule, events: events, showNotes: true, showParsha: false)
                    content(schedule, events: events, showNotes: false, showParsha: false)
                    content(schedule, events: Array(compactEvents.prefix(2)), showNotes: false, showParsha: false)
                    content(schedule, events: Array(compactEvents.prefix(1)), showNotes: false, showParsha: false)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Shabbat Times").font(.headline)
                    Text(entry.message).font(.caption)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) {
            Color(uiColor: .systemBackground)
        }
    }

    private func content(_ schedule: WidgetScheduleEntry, events: [TimedHolyDayEvent],
                         showNotes: Bool, showParsha: Bool) -> some View {
        let snapshot = schedule.snapshot
        let location = snapshot.configuration.location
        let total = snapshot.scheduledPeriod.events.count
        let parsha = snapshot.scheduledPeriod.period.days.flatMap(\.parashot)
        return VStack(alignment: .leading, spacing: family == .systemSmall ? 3 : 5) {
            Text(title(snapshot.scheduledPeriod.period.days))
                .font(.headline).lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            if showParsha, !parsha.isEmpty {
                Text(parsha.joined(separator: " – ")).font(.caption).lineLimit(1)
            }
            ForEach(Array(events.enumerated()), id: \.offset) { _, item in
                row(item, zone: location.timeZone, now: schedule.date)
            }
            if events.count < total {
                Text("+\(total - events.count) more in app").font(.caption2)
            }
            if showNotes {
                ForEach(Array(schedule.notes.enumerated()), id: \.offset) { _, note in
                    Text("\(note.title): \(note.text)")
                        .font(.caption).lineLimit(family == .systemSmall ? 1 : 2)
                }
            }
            if snapshot.phase == .timingUnavailable {
                Text("Consult local guidance").font(.caption2)
            }
            HStack(spacing: 3) {
                Image(systemName: "location").font(.caption2)
                Text(location.name).lineLimit(1).font(.caption2)
                if location.source == .measured { Text("*").font(.caption2) }
            }
            .accessibilityElement(children: .combine)
            Text("Update if travelling").font(.caption2)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ item: TimedHolyDayEvent, zone: TimeZone, now: Date) -> some View {
        let date = item.time.instant ?? (try? item.event.civilDate.interval(in: zone).start)
        let label: String = switch item.event.kind {
        case .lightingBeforeSunset: "Light by"
        case .lightingAfterNightfall: "Light after"
        case .finalHavdalah: "Havdalah"
        }
        let day = date.map { format($0, zone: zone, template: "EEE") } ?? ""
        let time = item.time.instant.map { format($0, zone: zone, template: "jm") } ?? "Unavailable"
        return HStack(spacing: 4) {
            Text("\(day) \(label)").lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            Text(time).fontWeight(.semibold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
        }
        .font(family == .systemSmall ? .caption2 : .subheadline)
        .foregroundStyle(item.time.instant.map { $0 < now } == true ? Color.secondary : Color.primary)
        .accessibilityElement(children: .combine)
        .accessibilityHint(item.event.requiresExistingFlame ? "From an existing flame" : "")
    }

    private func title(_ days: [JewishCalendarDay]) -> String {
        var labels: [String] = []
        for day in days {
            if day.isShabbat && !labels.contains("Shabbat") { labels.append("Shabbat") }
            for festival in day.festivals where festival.isFullFestival {
                let label = festival.festival.rawValue
                if !labels.contains(label) { labels.append(label) }
            }
        }
        return labels.joined(separator: " & ")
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
