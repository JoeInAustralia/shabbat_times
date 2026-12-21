import SwiftUI
import WidgetKit
import ShabbatTimesCore

@main
struct ShabbatTimesApp: App {
    var body: some Scene {
        WindowGroup { HomeView() }
    }
}

struct HomeView: View {
    @AppStorage("shabbatTimes.settings.v1") private var savedData = Data()
    @Environment(\.scenePhase) private var scenePhase
    @State private var editingSettings = false
    @State private var saveError = false

    @State private var selectingPlace = false
    @State private var preview: SavedPlace?
    @State private var live = false
    @State private var errorMessage = ""
    @StateObject private var capture = LocationCapture()

    private var settings: AppSettings { AppSettings.decode(savedData) }
    private var displayedPlace: SavedPlace? { live ? capture.result : (preview ?? settings.place) }
    private var displayedSettings: AppSettings {
        var value = settings
        value.place = displayedPlace
        return value
    }
    private var isPreview: Bool { live || preview != nil }
    private var canSave: Bool {
        displayedPlace != nil && (!live || capture.confirmed) &&
        (!settings.useElevation || displayedPlace?.elevation != nil)
    }
    private let accent = Color(red: 0.15, green: 0.43, blue: 0.44)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                locationControls
                if let configuration = try? displayedSettings.configuration {
                    TimelineView(.periodic(from: .now, by: 60)) { context in
                        ScheduleHome(settings: displayedSettings, configuration: configuration, now: context.date)
                    }
                    .id(scenePhase == .active)
                } else if displayedPlace == nil {
                    ContentUnavailableView(live ? "Getting current location" : "Set your location",
                        systemImage: "location",
                        description: Text(live ? capture.status : "Choose a city or use your current location."))
                } else {
                    ContentUnavailableView("Check your settings", systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle("Shabbat Times")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editingSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $editingSettings) {
                SettingsView(settings: settings) { updated in persist(updated) }
            }
            .sheet(isPresented: $selectingPlace) {
                PlacePicker(initial: displayedPlace ?? settings.place) { chosen in
                    live = false
                    capture.stop()
                    preview = chosen
                }
            }
            .alert("Settings could not be saved", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorMessage) }
            .onAppear { publishWidgetSettings() }
            .onChange(of: scenePhase) { _, phase in
                if live {
                    if phase == .active { capture.start() }
                    else if phase == .background { capture.stop() }
                }
                if phase == .active {
                    WidgetCenter.shared.reloadTimelines(ofKind: WidgetSettingsStore.widgetKind)
                }
            }
            .tint(accent)
        }
    }

    private var locationControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let place = displayedPlace {
                Text((live ? "Current location: " : isPreview ? "Preview: " : "Saved location: ") + place.displayName)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Current location", systemImage: "location") {
                    preview = nil
                    live = true
                    capture.start()
                }
                Button("Select location", systemImage: "mappin.and.ellipse") { selectingPlace = true }
            }
            .buttonStyle(.bordered)
            .font(.subheadline)
            if live && !capture.status.isEmpty {
                Text(capture.status).font(.caption).foregroundStyle(.secondary)
            }
            if settings.useElevation, displayedPlace != nil, displayedPlace?.elevation == nil {
                Text("Elevation unavailable. Enter an elevation or turn off elevation correction in Settings.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if isPreview {
                HStack {
                    Button("Save") {
                        var updated = settings
                        updated.place = displayedPlace
                        if persist(updated) { cancelPreview() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
                    Button("Cancel", action: cancelPreview).buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private func cancelPreview() {
        live = false
        capture.stop()
        preview = nil
    }

    @discardableResult
    private func persist(_ updated: AppSettings) -> Bool {
        do {
            _ = try updated.timingPreferences
            if let place = updated.place {
                _ = try updated.configuration
                if updated.useElevation && place.elevation == nil { throw CalculationError.missingElevation }
            }
            savedData = try updated.encoded()
            publishWidgetSettings()
            return true
        } catch {
            errorMessage = "Check location, elevation and calculation preferences."
            saveError = true
            return false
        }
    }
    private func publishWidgetSettings() {
        if WidgetSettingsStore.publish(savedData) {
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSettingsStore.widgetKind)
        }
    }
}

struct ScheduleHome: View {
    let settings: AppSettings
    let configuration: ScheduleConfiguration
    let now: Date

    private var location: CalculationLocation { configuration.location }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                locationHeader
                if let snapshot = try? ScheduleService(configuration: configuration).currentOrNext(at: now) {
                    periodCard(snapshot)
                } else {
                    Label("Schedule unavailable. Check location and dates.", systemImage: "exclamationmark.triangle")
                }
                seasonalCards
            }
            .padding(20)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var locationHeader: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text((configuration.observance == .israel ? "Israel" : "Diaspora") + " · " + location.timeZone.identifier)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if location.source == .measured {
                Text("* Measured location").font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func periodCard(_ snapshot: ScheduleSnapshot) -> some View {
        let period = snapshot.scheduledPeriod
        let phase: String = switch snapshot.phase {
        case .upcoming: "Upcoming"
        case .inProgress: "Current period"
        case .timingUnavailable: "Timing unavailable"
        }
        return VStack(alignment: .leading, spacing: 14) {
            Text(phase).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            Text(periodTitle(period.period.days))
                .font(.system(.title, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            let parashot = period.period.days.flatMap(\.parashot)
            if !parashot.isEmpty { Text(parashot.joined(separator: " – ")).font(.headline) }
            ForEach(Array(period.events.enumerated()), id: \.offset) { index, event in
                Divider()
                eventRow(event)
            }
            if period.events.contains(where: { $0.time.instant == nil }) {
                Text("Some times cannot be calculated at this location. Consult local rabbinic guidance.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func eventRow(_ item: TimedHolyDayEvent) -> some View {
        let event = item.event
        let time = item.time.instant
        let elapsed = time.map { $0 < now } ?? false
        return VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    eventDetails(item)
                    Spacer(minLength: 12)
                    timeLabel(item)
                }
                VStack(alignment: .leading, spacing: 6) {
                    eventDetails(item)
                    timeLabel(item)
                }
            }
            if event.requiresExistingFlame {
                Text("From an existing flame").font(.caption).foregroundStyle(.secondary)
            }
            if event.includesShabbatToFestivalHavdalah {
                Text("Havdalah with festival Kiddush").font(.caption).foregroundStyle(.secondary)
            }
            if elapsed { Text("Time passed").font(.caption).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }

    private func eventDetails(_ item: TimedHolyDayEvent) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.event.kind == .finalHavdalah ? "Havdalah" : "Candle lighting")
                .font(.headline)
            let civil = item.time.instant.flatMap { try? CivilDate(containing: $0, in: location.timeZone) }
                ?? item.event.civilDate
            Text(dateText(civil)).font(.subheadline).foregroundStyle(.secondary)
            if item.event.kind != .finalHavdalah {
                Text(dayTitle(item.event.enteringDay)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func timeLabel(_ item: TimedHolyDayEvent) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let time = item.time.instant {
                if item.event.kind == .lightingAfterNightfall || item.event.kind == .finalHavdalah {
                    Text("After").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("By").font(.caption).foregroundStyle(.secondary)
                }
                Text(timeText(time))
                    .font(.title2.weight(.semibold)).monospacedDigit()
            } else {
                Text("Unavailable").font(.subheadline.weight(.semibold))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder private var seasonalCards: some View {
        if settings.showOmer, let state = try? OmerDisplay().state(at: now, location: location),
           let count = state.count {
            seasonalCard("Sefirat HaOmer",
                state.wording == .lastNight ? "Last night’s count was \(count.day)" :
                state.wording == .tonight ? "Tonight’s count will be \(count.day)" : "Omer count: \(count.day)",
                detail: "\(count.weeks) weeks, \(count.remainingDays) days")
        }
        if let today = try? CivilDate(containing: now, in: location.timeZone) {
            if settings.showChanukah, let chanukah = chanukahDisplay(today: today) {
                seasonalCard("Chanukah", chanukah, detail: "Excluding the shamash")
            }
            if settings.showRain,
               let start = try? SeasonalCalendar().rainRequestStart(inGregorianYear: today.year,
                   convention: FestivalPreference.automatic.resolve(at: location)),
               start.firstWeekdayMaariv == today {
                seasonalCard("V’tein Tal U’Matar", "Begin at Maariv tonight", detail: nil)
            }
        }
    }

    private func chanukahDisplay(today: CivilDate) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = location.timeZone
        let morning = calendar.component(.hour, from: now) < 12
        let evening: CivilDate
        if morning {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  let previous = try? CivilDate(containing: yesterday, in: location.timeZone) else { return nil }
            evening = previous
        } else { evening = today }
        guard let count = try? SeasonalCalendar().chanukahLights(onEvening: evening) else { return nil }
        return "\(count) \(count == 1 ? "light" : "lights") " + (morning ? "last night" : "tonight")
    }

    private func seasonalCard(_ title: String, _ text: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(text).font(.title3.weight(.medium))
            if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func periodTitle(_ days: [JewishCalendarDay]) -> String {
        var labels: [String] = []
        for day in days {
            if day.isShabbat && !labels.contains("Shabbat") { labels.append("Shabbat") }
            for festival in day.festivals where festival.isFullFestival {
                if !labels.contains(festival.festival.rawValue) { labels.append(festival.festival.rawValue) }
            }
        }
        return labels.joined(separator: " & ")
    }

    private func dayTitle(_ day: JewishCalendarDay) -> String {
        var names = day.isShabbat ? ["Shabbat"] : []
        for festival in day.festivals where festival.isFullFestival {
            names.append(festival.festival.rawValue + (festival.day > 1 ? " · Day \(festival.day)" : ""))
        }
        return names.joined(separator: " & ")
    }

    private func dateText(_ civil: CivilDate) -> String {
        guard let date = try? civil.interval(in: location.timeZone).start else {
            return "\(civil.day)/\(civil.month)/\(civil.year)"
        }
        let format = DateFormatter()
        format.timeZone = location.timeZone
        format.setLocalizedDateFormatFromTemplate("EEEE d MMM")
        return format.string(from: date)
    }

    private func timeText(_ time: Date) -> String {
        let format = DateFormatter()
        format.timeZone = location.timeZone
        format.timeStyle = .short
        format.dateStyle = .none
        return format.string(from: time)
    }
}
