import Foundation

/// Conventional annual reading cycle; festival readings supersede ordinary portions.
enum TorahReading {
    static let names = [
        "Bereshit", "Noach", "Lech Lecha", "Vayera", "Chayei Sarah", "Toldot",
        "Vayetzei", "Vayishlach", "Vayeshev", "Miketz", "Vayigash", "Vayechi",
        "Shemot", "Vaera", "Bo", "Beshalach", "Yitro", "Mishpatim", "Terumah",
        "Tetzaveh", "Ki Tisa", "Vayakhel", "Pekudei", "Vayikra", "Tzav", "Shmini",
        "Tazria", "Metzora", "Acharei Mot", "Kedoshim", "Emor", "Behar", "Bechukotai",
        "Bamidbar", "Naso", "Behaalotecha", "Shelach", "Korach", "Chukat", "Balak",
        "Pinchas", "Matot", "Masei", "Devarim", "Vaetchanan", "Eikev", "Reeh",
        "Shoftim", "Ki Tetze", "Ki Tavo", "Nitzavim", "Vayelech", "Haazinu"
    ]

    // First index of each double portion, by RH weekday and year length.
    // Sunday = 0, Monday = 1. See cited keviyah tables in the documentation.
    static func pairs(year: Int, observance: FestivalCalendar) throws -> Set<Int> {
        let rh = JewishCalendar.newYear(year)
        let length = JewishCalendar.newYear(year + 1) - rh
        let weekday = JewishCalendar.weekday(rh)
        var result: Set<Int>
        switch (weekday, length) {
        case (1, 353), (6, 355): result = [21, 26, 28, 31, 41, 50]
        case (1, 355), (2, 354): result = [21, 26, 28, 31, 38, 41, 50]
        case (4, 354), (6, 353): result = [21, 26, 28, 31, 41]
        case (4, 355): result = [26, 28, 31, 41]
        case (1, 383), (6, 385): result = [38, 41, 50]
        case (1, 385), (2, 384): result = [41]
        case (4, 383): result = []
        case (4, 385): result = [50]
        case (6, 383): result = [41, 50]
        default: throw CalculationError.invalidCalendarPattern
        }
        if observance == .israel {
            result.remove(38)
            let beforeNisan = JewishCalendar.months(year).prefix { $0.0 != .nisan }
            let pesach = rh + beforeNisan.reduce(0) { $0 + $1.1 } + 14
            if JewishCalendar.weekday(pesach) == 6 {
                result.remove(JewishCalendar.isLeapYear(year) ? 41 : 31)
            }
        }
        return result
    }

    static func portions(on number: Int, observance: FestivalCalendar) throws -> [String] {
        let hebrew = JewishCalendar.hebrewDate(number: number)
        let afterSimchatTorah = observance == .israel ? 22 : 23
        var year = hebrew.year
        if number < JewishCalendar.newYear(year) + afterSimchatTorah { year -= 1 }
        let paired = try pairs(year: year, observance: observance)
        var index = 0
        var shabbat = JewishCalendar.newYear(year) + afterSimchatTorah
        while JewishCalendar.weekday(shabbat) != 6 { shabbat += 1 }
        while shabbat <= number {
            let date = JewishCalendar.hebrewDate(number: shabbat)
            if JewishCalendar.festivals(date, observance).isEmpty {
                guard index < names.count else { throw CalculationError.invalidCalendarPattern }
                let count = paired.contains(index) ? 2 : 1
                guard index + count <= names.count else { throw CalculationError.invalidCalendarPattern }
                if shabbat == number { return Array(names[index..<index + count]) }
                index += count
            }
            shabbat += 7
        }
        return []
    }
}
