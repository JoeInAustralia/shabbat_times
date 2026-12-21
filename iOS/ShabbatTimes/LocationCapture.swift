import Foundation
import CoreLocation
import Combine

/// Foreground-only location preview. Saving a fix is the caller's decision.
@MainActor final class LocationCapture: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var result: SavedPlace?
    @Published private(set) var status = ""
    @Published private(set) var busy = false
    @Published private(set) var confirmed = false
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var active = false
    private var updating = false
    private var session = UUID()
    private var namedFix: CLLocation?
    private var latestFix: CLLocation?
    private var placemark: CLPlacemark?
    private var lookupInProgress = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 100
    }

    func start() {
        stop()
        active = true
        busy = true
        status = "Getting location…"
        authorizeOrRequest()
    }

    func stop() {
        active = false
        updating = false
        session = UUID()
        manager.stopUpdatingLocation()
        geocoder.cancelGeocode()
        lookupInProgress = false
        namedFix = nil
        latestFix = nil
        placemark = nil
        result = nil
        confirmed = false
        busy = false
        status = ""
    }

    private func authorizeOrRequest() {
        guard active else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            if !updating { updating = true; manager.startUpdatingLocation() }
        default:
            manager.stopUpdatingLocation()
            updating = false
            result = nil
            confirmed = false
            busy = false
            status = "Location access unavailable."
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizeOrRequest()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard active else { return }
        confirmed = false
        busy = false
        status = "Current location unavailable."
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard active, let fix = locations.last, fix.horizontalAccuracy >= 0,
              abs(fix.timestamp.timeIntervalSinceNow) < 60 else { return }
        latestFix = fix
        updatePreview()
    }

    private func updatePreview() {
        guard active, let fix = latestFix else { return }
        // Reuse locality metadata nearby, but always calculate from the latest
        // coordinates. Avoid sending a reverse-geocoding request for every GPS fix.
        if let namedFix, let placemark,
           namedFix.distance(from: fix) < 500 {
            publish(fix, place: placemark)
            return
        }
        guard !lookupInProgress else { return }
        lookupInProgress = true
        confirmed = false
        busy = true
        status = "Looking up locality…"
        let token = session
        geocoder.reverseGeocodeLocation(fix) { [weak self] places, _ in
            Task { @MainActor in
                guard let self, self.active, self.session == token else { return }
                self.lookupInProgress = false
                self.namedFix = fix
                self.placemark = places?.first
                self.publish(fix, place: places?.first)
                if let latest = self.latestFix, latest.distance(from: fix) > 0 {
                    if let place = self.placemark, latest.distance(from: fix) < 500 {
                        self.publish(latest, place: place)
                    } else if latest.distance(from: fix) >= 500 {
                        self.updatePreview()
                    }
                }
            }
        }
    }

    private func publish(_ fix: CLLocation, place: CLPlacemark?) {
        let components = [place?.locality ?? place?.subLocality, place?.administrativeArea, place?.country]
            .compactMap { $0 }
        let name = components.reduce(into: [String]()) { items, part in
            if !items.contains(part) { items.append(part) }
        }.joined(separator: ", ")
        let zone = place?.timeZone?.identifier
        var captured = SavedPlace(name: name, latitude: fix.coordinate.latitude,
            longitude: fix.coordinate.longitude, timeZoneID: zone ?? TimeZone.current.identifier,
            countryCode: place?.isoCountryCode, elevation: fix.verticalAccuracy >= 0 ? fix.altitude : nil,
            measured: true, horizontalAccuracy: fix.horizontalAccuracy)
        if name.isEmpty { captured.name = captured.coordinateName }
        result = captured
        busy = false
        confirmed = zone != nil
        status = confirmed ? "" : "Time zone unconfirmed. Select coordinates and verify before saving."
    }
}
