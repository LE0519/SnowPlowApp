import Foundation
import CoreLocation

/// Gets one good GPS reading, for dropping a pin at the phone's current spot.
final class LocationFixer: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var best: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    /// Waits up to about 12 seconds for an accurate reading, then returns the best one it saw.
    @MainActor
    func currentFix() async -> CLLocation? {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
            // Give the person up to 30 seconds to answer the permission question.
            for _ in 0..<60 {
                if manager.authorizationStatus != .notDetermined { break }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }

        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            return nil
        }

        best = nil
        manager.startUpdatingLocation()
        for _ in 0..<24 {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if let current = best, current.horizontalAccuracy <= 12 {
                break
            }
        }
        manager.stopUpdatingLocation()
        return best
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for location in locations where location.horizontalAccuracy >= 0 {
            // Ignore an old reading the phone had saved from earlier.
            if location.timestamp.timeIntervalSinceNow < -10 { continue }
            if let current = best {
                if location.horizontalAccuracy < current.horizontalAccuracy {
                    best = location
                }
            } else {
                best = location
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Temporary problems are fine. The wait above simply ends with the best reading so far.
    }
}
