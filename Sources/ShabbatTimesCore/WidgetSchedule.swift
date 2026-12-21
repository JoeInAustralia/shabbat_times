import Foundation

/// Display-only data shared by widget sizes. All times and state changes use
/// the configured location, not the device's current time zone.
public struct WidgetSeasonalOptions: Equatable, Sendable {
    public let chanukah: Bool
    public let omer: Bool
    public let rain: Bool

    public init(chanukah: Bool = true, omer: Bool = true, rain: Bool = true) {
        self.chanukah = chanukah
        self.omer = omer
        self.rain = rain
    }
}

public struct WidgetSeasonalNote: Equatable, Sendable {
    public let title: String
    public let text: String
}

public struct WidgetScheduleEntry: Equatable, Sendable {
    public let date: Date
    public let snapshot: ScheduleSnapshot
    public let notes: [WidgetSeasonalNote]
}

public struct WidgetSchedule: Sendable {
    public let configuration: ScheduleConfiguration
    public let options: WidgetSeasonalOptions

    public init(configuration: ScheduleConfiguration, options: WidgetSeasonalOptions = .init()) {
        self.configuration = configuration
        self.options = options
    }

    /// Generate entries in advance so WidgetKit does not need to launch the
    /// extension at candle lighting or Havdalah. Dates include the boundary
    /// itself, not just an approximation in the device's current time zone.
    public func entries(from start: Date, until end: Date) throws -> [WidgetScheduleEntry] {
        guard start < end else { return [] }
        let service = ScheduleService(configuration: configuration)
        var entries: [WidgetScheduleEntry] = []
        var cursor = start
        while cursor < end {
            let snapshot = try service.currentOrNext(at: cursor)
            let seasonal = try seasonalState(at: cursor)
            entries.append(WidgetScheduleEntry(date: cursor, snapshot: snapshot, notes: seasonal.notes))
            let next = min(snapshot.nextRefresh, seasonal.nextRefresh)
            guard next > cursor else { throw CalculationError.invalidDateRange }
            cursor = next
        }
        return entries
    }

    private func seasonalState(at now: Date) throws -> (notes: [WidgetSeasonalNote], nextRefresh: Date) {
        let location = configuration.location
        let zone = location.timeZone
        let today = try CivilDate(containing: now, in: zone)
        let interval = try today.interval(in: zone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        guard let noon = calendar.date(from: DateComponents(year: today.year, month: today.month,
                day: today.day, hour: 12)) else { throw CalculationError.invalidCivilDate }
        var next = now < noon ? noon : interval.end
        var notes: [WidgetSeasonalNote] = []
        let seasonal = SeasonalCalendar()

        if options.omer {
            let state = try OmerDisplay().state(at: now, location: location)
            if state.nextRefresh > now { next = min(next, state.nextRefresh) }
            if let count = state.count {
                let text: String
                switch state.wording {
                case .tonight: text = "Tonight: count \(count.day)"
                case .lastNight: text = "Last night: \(count.day)"
                default: text = "Count \(count.day)"
                }
                notes.append(.init(title: "Omer", text: text))
            }
        }

        if options.chanukah {
            let evening: CivilDate
            if now < noon {
                evening = try CivilDate(containing: interval.start.addingTimeInterval(-1), in: zone)
            } else {
                evening = today
            }
            if let count = try seasonal.chanukahLights(onEvening: evening) {
                let label = count == 1 ? "light" : "lights"
                notes.append(.init(title: "Chanukah",
                    text: "\(count) \(label) " + (now < noon ? "last night" : "tonight")))
            }
        }

        if options.rain {
            let rain = try seasonal.rainRequestStart(inGregorianYear: today.year,
                convention: FestivalPreference.automatic.resolve(at: location))
            if rain.firstWeekdayMaariv == today {
                notes.append(.init(title: "V’tein Tal U’Matar", text: "Begin at Maariv tonight"))
            }
        }
        return (notes, next)
    }
}
