import Foundation

/// Geometric solar position with the standard apparent-sunset correction.
/// No network, device time zone, or system clock is needed.
public struct SolarCalculator: Sendable {
    public init() {}

    public func times(on date: CivilDate, at location: CalculationLocation,
                      preferences: TimingPreferences = .standard) throws -> DailySolarTimes {
        let interval = try date.interval(in: location.timeZone)
        var depression = 0.833
        if preferences.useElevation {
            guard let elevation = location.elevationMetres else {
                throw CalculationError.missingElevation
            }
            // Ideal unobstructed spherical horizon; negative heights use sea level.
            let radius = 6_371_000.0
            depression += degrees(acos(radius / (radius + max(0, elevation))))
        }

        let altitude: (Date) -> Double = { instant in
            self.solarAltitude(at: instant, latitude: location.latitude, longitude: location.longitude)
        }
        let sunrise = descendingCrossing(from: interval.start, to: interval.end,
                                         target: depression, altitude: { -altitude($0) })
        guard let sunrise = sunrise, sunrise < interval.end,
              let sunset = descendingCrossing(
            from: interval.start, to: interval.end,
            target: -depression, altitude: altitude
        ), sunset < interval.end else {
            return DailySolarTimes(sunrise: nil, unavailableReason: .noSunriseOrSunset,
                                    sunset: nil, beforeSunsetLighting: nil, nightfall: nil)
        }

        let nightfall: Date?
        switch preferences.nightfall {
        case .minutesAfterSunset(let minutes):
            nightfall = sunset.addingTimeInterval(Double(minutes) * 60)
        case .solarDepression(let degrees):
            // Only the same descending branch, even across civil midnight.
            // The angular convention is relative to a level geometric horizon,
            // not the depressed visible horizon of an elevated observer.
            nightfall = descendingCrossing(
                from: sunset, to: sunset.addingTimeInterval(18 * 3600),
                target: -degrees, stopAtRise: true, altitude: altitude
            )
        }

        return DailySolarTimes(
            sunrise: sunrise,
            unavailableReason: nightfall == nil ? .nightfallNotReached : nil,
            sunset: sunset,
            beforeSunsetLighting: sunset.addingTimeInterval(
                -Double(preferences.candleLightingMinutesBeforeSunset) * 60
            ),
            nightfall: nightfall
        )
    }

    // Bracket the descending crossing, then bisect to sub-second resolution.
    // Sampling at one-minute intervals does not imply real-world sub-second accuracy.
    private func descendingCrossing(
        from start: Date, to end: Date, target: Double, stopAtRise: Bool = false,
        altitude: (Date) -> Double
    ) -> Date? {
        var previous = start
        var previousAltitude = altitude(previous)
        if stopAtRise && previousAltitude < target { return nil }
        while previous < end {
            let next = min(previous.addingTimeInterval(60), end)
            let nextAltitude = altitude(next)
            if previousAltitude >= target && nextAltitude <= target && nextAltitude < previousAltitude {
                var low = previous
                var high = next
                while high.timeIntervalSince(low) > 0.25 {
                    let middle = low.addingTimeInterval(high.timeIntervalSince(low) / 2)
                    if altitude(middle) > target { low = middle } else { high = middle }
                }
                return low.addingTimeInterval(high.timeIntervalSince(low) / 2)
            }
            if stopAtRise && nextAltitude > previousAltitude { return nil }
            previous = next
            previousAltitude = nextAltitude
        }
        return nil
    }

    private func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    private func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
    private func modulo(_ x: Double, _ modulus: Double) -> Double {
        let remainder = x.truncatingRemainder(dividingBy: modulus)
        return remainder < 0 ? remainder + modulus : remainder
    }

    // Meeus/NOAA solar coordinates and equation of time.
    private func solarAltitude(at date: Date, latitude: Double, longitude: Double) -> Double {
        let epoch = date.timeIntervalSince1970
        let t = (epoch / 86400 + 2440587.5 - 2451545.0) / 36525
        let l0 = radians(modulo(280.46646 + t * (36000.76983 + t * 0.0003032), 360))
        let m = radians(modulo(357.52911 + t * (35999.05029 - 0.0001537 * t), 360))
        let e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)

        let c1 = sin(m) * (1.914602 - t * (0.004817 + 0.000014 * t))
        let c2 = sin(2 * m) * (0.019993 - 0.000101 * t)
        let c3 = sin(3 * m) * 0.000289
        let omega = radians(125.04 - 1934.136 * t)
        let lambda = l0 + radians(c1 + c2 + c3 - 0.00569) - radians(0.00478) * sin(omega)
        let obliquitySeconds = 21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))
        let eps = radians(23 + (26 + obliquitySeconds / 60) / 60 + 0.00256 * cos(omega))
        let declination = asin(sin(eps) * sin(lambda))

        let halfTan = tan(eps / 2)
        let y = halfTan * halfTan
        let term1 = y * sin(2 * l0) - 2 * e * sin(m)
        let term2 = 4 * e * y * sin(m) * cos(2 * l0)
        let term3 = -0.5 * y * y * sin(4 * l0) - 1.25 * e * e * sin(2 * m)
        let equationOfTime = 4 * degrees(term1 + term2 + term3)
        let solarMinutes = modulo(epoch / 60 + equationOfTime + 4 * longitude, 1440)
        let hourAngle = radians(solarMinutes / 4 - 180)
        let lat = radians(latitude)
        let sineAltitude = sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(hourAngle)
        return degrees(asin(max(-1, min(1, sineAltitude))))
    }
}
