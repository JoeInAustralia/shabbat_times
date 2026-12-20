import Foundation
import ShabbatTimesCore

private let usage = """
Usage: swift run solar-year YEAR NAME LATITUDE LONGITUDE TIME_ZONE [options]
  --country AU
  --lighting 18
  --degrees 8.5 OR --minutes 50
  --elevation 30       (metres; enables elevation correction)
  --observance automatic|israel|diaspora
Writes CSV to standard output. Redirect it to a file with > filename.csv.
"""

private enum ArgumentsError: Error { case invalid }

private func run(_ args: [String]) throws {
    guard args.count >= 5, let year = Int(args[0]), let latitude = Double(args[2]),
          let longitude = Double(args[3]) else { throw ArgumentsError.invalid }
    var country: String?
    var lighting = 18
    var nightfall = NightfallMethod.solarDepression(degrees: 8.5)
    var nightfallSpecified = false
    var elevation: Double?
    var observance = FestivalPreference.automatic
    var index = 5
    while index < args.count {
        guard index + 1 < args.count else { throw ArgumentsError.invalid }
        let value = args[index + 1]
        switch args[index] {
        case "--country": country = value
        case "--lighting":
            guard let number = Int(value) else { throw ArgumentsError.invalid }
            lighting = number
        case "--degrees":
            guard !nightfallSpecified, let number = Double(value) else { throw ArgumentsError.invalid }
            nightfall = .solarDepression(degrees: number)
            nightfallSpecified = true
        case "--minutes":
            guard !nightfallSpecified, let number = Int(value) else { throw ArgumentsError.invalid }
            nightfall = .minutesAfterSunset(number)
            nightfallSpecified = true
        case "--elevation":
            guard let number = Double(value) else { throw ArgumentsError.invalid }
            elevation = number
        case "--observance":
            guard let preference = FestivalPreference(rawValue: value) else { throw ArgumentsError.invalid }
            observance = preference
        default: throw ArgumentsError.invalid
        }
        index += 2
    }
    let location = try CalculationLocation(name: args[1], latitude: latitude, longitude: longitude,
        timeZoneIdentifier: args[4], elevationMetres: elevation, countryCode: country)
    let timing = try TimingPreferences(candleLightingMinutesBeforeSunset: lighting,
        nightfall: nightfall, useElevation: elevation != nil)
    let configuration = ScheduleConfiguration(location: location, timing: timing,
        festivalPreference: observance)
    let csv = try SolarYearDiagnostics().csv(year: year, configuration: configuration)
    FileHandle.standardOutput.write(Data(csv.utf8))
}

let args = Array(CommandLine.arguments.dropFirst())
if args == ["--help"] || args == ["-h"] {
    print(usage)
} else {
    do { try run(args) }
    catch {
        FileHandle.standardError.write(Data(("Error: \(error)\n" + usage + "\n").utf8))
        exit(1)
    }
}
