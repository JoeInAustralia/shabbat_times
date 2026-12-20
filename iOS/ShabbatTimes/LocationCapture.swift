import Foundation
import CoreLocation
import Combine

/// Explicit one-shot device location, never continuous or background tracking.
@MainActor final class LocationCapture: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var result: SavedPlace?
    @Published private(set) var status = ""
    @Published private(set) var busy = false
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var requested = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func start() {
        guard !busy else { return }
        result = nil
        status = "Getting location…"
        busy = true
        requested = false
        authorizeOrRequest()
    }

    private func authorizeOrRequest() {
        guard busy else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            if !requested { requested = true; manager.requestLocation() }
        case .restricted, .denied:
            status = "Location access unavailable. Choose a city or enter coordinates instead."
            busy = false
        @unknown default:
            status = "Location unavailable."
            busy = false
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizeOrRequest()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard busy else { return }
        status = "Could not obtain a location. Try again or choose a city."
        busy = false
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard busy, let fix = locations.last, fix.horizontalAccuracy >= 0 else {
            status = "No valid location was received."
            busy = false
            return
        }
        let coordinate = fix.coordinate
        let elevation: Double? = fix.verticalAccuracy >= 0 ? fix.altitude : nil
        status = "Looking up the locality…"
        geocoder.reverseGeocodeLocation(fix) { [weak self] places, _ in
            Task { @MainActor in
                guard let self else { return }
                let place = places?.first
                // subLocality may be a ward or landmark, not a geographic subdivision.
                let components = [place?.locality ?? place?.subLocality, place?.administrativeArea, place?.country]
                    .compactMap { $0 }
                let name = components.reduce(into: [String]()) { items, part in
                    if !items.contains(part) { items.append(part) }
                }.joined(separator: ", ")
                let zone = place?.timeZone?.identifier
                self.result = SavedPlace(name: name.isEmpty ? "Measured location" : name,
                    latitude: coordinate.latitude, longitude: coordinate.longitude,
                    timeZoneID: zone ?? TimeZone.current.identifier, countryCode: place?.isoCountryCode,
                    elevation: elevation, measured: true, horizontalAccuracy: fix.horizontalAccuracy)
                self.status = zone == nil
                    ? "Locality or time zone could not be confirmed. Verify the name, time zone and country before saving."
                    : "Location captured. Review the details, then save."
                self.busy = false
            }
        }
    }
}
