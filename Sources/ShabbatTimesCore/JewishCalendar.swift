import Foundation

/// The festival calendar to use, independent of the device's locale.
public enum FestivalCalendar: String, Equatable, Sendable, Codable {
    case israel, diaspora
}

public enum FestivalPreference: String, Equatable, Sendable, Codable {
    case automatic, israel, diaspora

    public func resolve(at location: CalculationLocation) -> FestivalCalendar {
        switch self {
        case .israel: return .israel
        case .diaspora: return .diaspora
        case .automatic:
            if let country = location.countryCode {
                return country == "IL" ? .israel : .diaspora
            }
            // Fallback when no country was supplied by the location provider.
            return ["Asia/Jerusalem", "Asia/Tel_Aviv", "Israel"].contains(location.timeZone.identifier)
                ? .israel : .diaspora
        }
    }
}

public enum HebrewMonth: String, Equatable, Sendable {
    case tishrei, cheshvan, kislev, tevet, shevat, adarI, adar, adarII
    case nisan, iyar, sivan, tammuz, av, elul
}

public struct HebrewDate: Equatable, Sendable {
    public let year: Int
    public let month: HebrewMonth
    public let day: Int
}

public enum Festival: String, Equatable, Sendable {
    case roshHashanah = "Rosh Hashanah"
    case yomKippur = "Yom Kippur"
    case sukkot = "Sukkot"
    case sheminiAtzeret = "Shemini Atzeret"
    case simchatTorah = "Simchat Torah"
    case pesach = "Pesach"
    case shavuot = "Shavuot"
}

public struct FestivalDay: Equatable, Sendable {
    public let festival: Festival
    public let day: Int
    public let isFullFestival: Bool
}

public struct JewishCalendarDay: Equatable, Sendable {
    public let civilDate: CivilDate
    /// Hebrew date during the daytime of civilDate, not after its sunset.
    public let hebrewDate: HebrewDate
    public let isShabbat: Bool
    public let festivals: [FestivalDay]
    /// Empty for a festival reading or a weekday.
    public let parashot: [String]

    public var isHolyDay: Bool { isShabbat || festivals.contains { $0.isFullFestival } }
}

public struct JewishCalendar: Sendable {
    public init() {}

    public func day(on date: CivilDate, observance: FestivalCalendar) throws -> JewishCalendarDay {
        try day(number: Self.number(date), observance: observance)
    }

    public func hebrewDate(on date: CivilDate) throws -> HebrewDate {
        Self.hebrewDate(number: try Self.number(date))
    }

    public static func isLeapYear(_ year: Int) -> Bool {
        year > 0 && (7 * (year % 19) + 1) % 19 < 7
    }

    // UTC day indices are used solely for Gregorian date arithmetic;
    // they are NOT the local time of any astronomical occurrence.
    static let utc = TimeZone(secondsFromGMT: 0)!

    static func number(_ date: CivilDate) throws -> Int {
        Int(floor(try date.interval(in: utc).start.timeIntervalSince1970 / 86400))
    }

    static func civilDate(_ number: Int) throws -> CivilDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let parts = calendar.dateComponents([.year, .month, .day],
            from: Date(timeIntervalSince1970: Double(number) * 86400 + 43200))
        guard let y = parts.year, let m = parts.month, let d = parts.day else {
            throw CalculationError.invalidCivilDate
        }
        return try CivilDate(year: y, month: m, day: d)
    }

    // Sunday = 0. 1 January 1970 was Thursday.
    static func weekday(_ number: Int) -> Int { ((number + 4) % 7 + 7) % 7 }

    // Traditional mean lunation and postponements; see docs/jewish-calendar.md.
    private static func provisionalNewYear(_ year: Int) -> Int {
        let months = (235 * year - 234) / 19
        let parts = 12084 + 13753 * months
        let days = months * 29 + parts / 25920
        return days + ((3 * (days + 1)) % 7 < 3 ? 1 : 0)
    }

    private static func correctedNewYear(_ year: Int) -> Int {
        let current = provisionalNewYear(year)
        if provisionalNewYear(year + 1) - current == 356 { return current + 2 }
        if current - provisionalNewYear(year - 1) == 382 { return current + 1 }
        return current
    }

    static func newYear(_ year: Int) -> Int {
        // Anchor: 1 Tishrei 5784 = 16 September 2023 (Unix day 19616).
        19616 + correctedNewYear(year) - correctedNewYear(5784)
    }

    static func months(_ year: Int) -> [(HebrewMonth, Int)] {
        let length = newYear(year + 1) - newYear(year)
        var result: [(HebrewMonth, Int)] = [
            (.tishrei, 30), (.cheshvan, length % 10 == 5 ? 30 : 29),
            (.kislev, length % 10 == 3 ? 29 : 30), (.tevet, 29), (.shevat, 30)
        ]
        if isLeapYear(year) { result += [(.adarI, 30), (.adarII, 29)] }
        else { result += [(.adar, 29)] }
        return result + [(.nisan, 30), (.iyar, 29), (.sivan, 30), (.tammuz, 29), (.av, 30), (.elul, 29)]
    }

    static func hebrewDate(number: Int) -> HebrewDate {
        var year = 5784 + (number - 19616) / 366
        while number < newYear(year) { year -= 1 }
        while number >= newYear(year + 1) { year += 1 }
        var offset = number - newYear(year)
        for (month, length) in months(year) {
            if offset < length { return HebrewDate(year: year, month: month, day: offset + 1) }
            offset -= length
        }
        preconditionFailure("Inconsistent Hebrew month lengths")
    }

    static func festivals(_ date: HebrewDate, _ observance: FestivalCalendar) -> [FestivalDay] {
        let d = date.day
        let israel = observance == .israel
        func entry(_ name: Festival, _ day: Int, _ full: Bool = true) -> FestivalDay {
            FestivalDay(festival: name, day: day, isFullFestival: full)
        }
        switch date.month {
        case .tishrei:
            switch d {
            case 1...2: return [entry(.roshHashanah, d)]
            case 10: return [entry(.yomKippur, 1)]
            case 15...21: return [entry(.sukkot, d - 14, d == 15 || (!israel && d == 16))]
            case 22: return israel ? [entry(.sheminiAtzeret, 1), entry(.simchatTorah, 1)] : [entry(.sheminiAtzeret, 1)]
            case 23 where !israel: return [entry(.simchatTorah, 1)]
            default: return []
            }
        case .nisan:
            guard (15...(israel ? 21 : 22)).contains(d) else { return [] }
            return [entry(.pesach, d - 14, d == 15 || d == 21 || (!israel && (d == 16 || d == 22)))]
        case .sivan:
            return d == 6 || (!israel && d == 7) ? [entry(.shavuot, d - 5)] : []
        default: return []
        }
    }

    func day(number: Int, observance: FestivalCalendar) throws -> JewishCalendarDay {
        let hebrew = Self.hebrewDate(number: number)
        let shabbat = Self.weekday(number) == 6
        let festivals = Self.festivals(hebrew, observance)
        let portions = shabbat && festivals.isEmpty
            ? try TorahReading.portions(on: number, observance: observance) : []
        return JewishCalendarDay(civilDate: try Self.civilDate(number), hebrewDate: hebrew,
                                 isShabbat: shabbat, festivals: festivals, parashot: portions)
    }
}
