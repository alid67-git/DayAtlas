import Foundation

/// Matches app/src/main/java/com/dayatlas/app/data/Geo.kt so both platforms
/// compute the same distance for the same points.
enum Geo {
    private static let earthRadiusM = 6_371_000.0
    /// Same-place pin collapse radius (Android Geo.SAME_PLACE_RADIUS_M).
    static let samePlaceRadiusM = 80.0

    static func haversineMeters(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2) +
            cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) *
            sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(1 - a))
        return earthRadiusM * c
    }

    /// Same legs as Android Geo.pathLengthMeters: teleports, long gaps, and
    /// the flight hop into a confirmed new place are not driven distance.
    static func pathLengthMeters(_ points: [TrackPoint]) -> Double {
        TrackMotion.pathLegs(points).reduce(0) { $0 + $1.distanceMeters }
    }
}
