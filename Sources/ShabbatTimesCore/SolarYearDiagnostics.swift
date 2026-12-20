import Foundation

/// Developer-only export. Every row denotes the nominal local civil date;
/// full timestamps retain their actual date and UTC offset, even after midnight.
public struct SolarYearDiagnostics {
    public init() {}

    public func csv(year: Int, configuration: ScheduleConfiguration) throws -> String {
        // Leave a year at either end of the calendar's range for adjacent periods.
        guard (1901...2099).contains(year) else { throw CalculationError.invalidDateRange }
        let location = configuration.location
        let preferences = configuration.timing
        let first = try CivilDate(year: year, month: 1, day: 1)
        let last = try CivilDate(year: year, month: 12, day: 31)
        let nominalEvents = try HolyDaySchedule().periods(from: first, through: last,
            observance: configuration.observance).flatMap(\.events)
        let eventByDate = Dictionary(grouping: nominalEvents, by: { key($0.civilDate) })
        let rawFormat = ISO8601DateFormatter()
        rawFormat.timeZone = location.timeZone
        rawFormat.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let minuteFormat = ISO8601DateFormatter()
        minuteFormat.timeZone = location.timeZone
        minuteFormat.formatOptions = [.withInternetDateTime]
        func raw(_ date: Date?) -> String { date.map { rawFormat.string(from: $0) } ?? "" }
        func rounded(_ date: Date?, kind: HolyDayEventKind) -> String {
            date.map { minuteFormat.string(from: ScheduleService.displayInstant($0, kind: kind)) } ?? ""
        }
        func nearest(_ date: Date?) -> String {
            date.map {
                minuteFormat.string(from: Date(timeIntervalSince1970: ($0.timeIntervalSince1970 / 60).rounded() * 60))
            } ?? ""
        }
        let method: String
        let value: String
        switch preferences.nightfall {
        case .solarDepression(let degrees): method = "degrees"; value = String(degrees)
        case .minutesAfterSunset(let minutes): method = "minutes"; value = String(minutes)
        }
        let metadata = [location.name, String(location.latitude), String(location.longitude),
                        location.timeZone.identifier, location.countryCode ?? "",
                        location.elevationMetres.map { String($0) } ?? "",
                        String(preferences.useElevation), String(preferences.candleLightingMinutesBeforeSunset),
                        method, value, configuration.observance.rawValue]
        let header = ["date", "location", "latitude", "longitude", "time_zone", "country_code",
                      "elevation_m", "use_elevation", "lighting_minutes", "nightfall_method",
                      "nightfall_value", "observance", "sunrise_raw", "sunset_raw",
                      "lighting_candidate_raw", "nightfall_raw", "lighting_nearest_minute",
                      "nightfall_nearest_minute", "lighting_conservative", "nightfall_conservative",
                      "event_kind", "event_raw", "event_nearest_minute", "event_app_time", "unavailable_reason"]
        var lines = [row(header)]
        let calculator = SolarCalculator()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var cursor = try first.interval(in: calendar.timeZone).start
        let end = try last.interval(in: calendar.timeZone).end
        while cursor < end {
            let civil = try CivilDate(containing: cursor, in: calendar.timeZone)
            let day = key(civil)
            let event = eventByDate[day]?.first
            let solar: DailySolarTimes?
            do { solar = try calculator.times(on: civil, at: location, preferences: preferences) }
            catch CalculationError.invalidCivilDate { solar = nil } // e.g. a skipped local date
            let candle = solar?.beforeSunsetLighting
            let nightfall = solar?.nightfall
            let eventTime = event.flatMap { $0.kind == .lightingBeforeSunset ? candle : nightfall }
            let solarFields = [raw(solar?.sunrise), raw(solar?.sunset), raw(candle), raw(nightfall),
                               nearest(candle), nearest(nightfall), rounded(candle, kind: .lightingBeforeSunset),
                               rounded(nightfall, kind: .finalHavdalah)]
            let eventFields = [event?.kind.rawValue ?? "", raw(eventTime), nearest(eventTime),
                               event.map { rounded(eventTime, kind: $0.kind) } ?? "",
                               solar == nil ? "nonexistentLocalDate" : solar?.unavailableReason?.rawValue ?? ""]
            lines.append(row([day] + metadata + solarFields + eventFields))
            cursor = calendar.date(byAdding: .day, value: 1, to: cursor)!
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private func key(_ date: CivilDate) -> String {
        String(format: "%04d-%02d-%02d", date.year, date.month, date.day)
    }

    private func row(_ fields: [String]) -> String {
        fields.map { field in
            if field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r") {
                return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
            return field
        }.joined(separator: ",")
    }
}
