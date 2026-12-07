import Foundation
import CoreLocation

/// Makes arrival circles smaller when they would overlap a neighboring property's circle.
/// It only ever shrinks a circle, and never below the minimum.
enum RadiusFitter {
    static let minimumRadius = 30.0

    /// Shrinks this property's circle and the circles of any neighbors it overlaps.
    /// Returns how many circles were changed.
    @discardableResult
    static func shrinkOverlaps(around property: Property, in all: [Property]) -> Int {
        var changed = 0
        if shrink(property, in: all) {
            changed += 1
        }
        guard let lat = property.latitude, let lon = property.longitude else { return changed }
        let here = CLLocation(latitude: lat, longitude: lon)
        for other in all where other !== property {
            guard let oLat = other.latitude, let oLon = other.longitude else { continue }
            let distance = here.distance(from: CLLocation(latitude: oLat, longitude: oLon))
            if distance < 1000 && shrink(other, in: all) {
                changed += 1
            }
        }
        return changed
    }

    /// Checks every property. Returns how many circles were changed.
    @discardableResult
    static func shrinkAllOverlaps(in all: [Property]) -> Int {
        var changed = 0
        for property in all {
            if shrink(property, in: all) {
                changed += 1
            }
        }
        return changed
    }

    /// If this circle overlaps another, keep it within 45% of the distance between the two properties.
    private static func shrink(_ property: Property, in all: [Property]) -> Bool {
        guard let lat = property.latitude, let lon = property.longitude else { return false }
        let here = CLLocation(latitude: lat, longitude: lon)

        var limit = property.radiusMeters
        for other in all where other !== property {
            guard let oLat = other.latitude, let oLon = other.longitude else { continue }
            let distance = here.distance(from: CLLocation(latitude: oLat, longitude: oLon))
            if distance < property.radiusMeters + other.radiusMeters {
                limit = min(limit, distance * 0.45)
            }
        }

        let rounded = (limit / 5).rounded(.down) * 5
        let newRadius = max(minimumRadius, rounded)
        if newRadius < property.radiusMeters - 0.5 {
            property.radiusMeters = newRadius
            return true
        }
        return false
    }
}
