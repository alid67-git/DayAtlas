import Foundation

/// Nearest track point to a map tap (Android TrackPointLookup.kt).
enum TrackPointLookup {
    static let defaultMaxMeters = 80.0

    struct Hit: Equatable {
        let index: Int
        let point: TrackPoint
        let distanceMeters: Double
    }

    static func nearest(
        points: [TrackPoint],
        lat: Double,
        lon: Double,
        maxMeters: Double = defaultMaxMeters,
    ) -> Hit? {
        guard !points.isEmpty else { return nil }
        var bestIndex = -1
        var bestDist = Double.infinity
        for (i, p) in points.enumerated() {
            let d = Geo.haversineMeters(lat, lon, p.lat, p.lon)
            if d < bestDist {
                bestDist = d
                bestIndex = i
            }
        }
        guard bestIndex >= 0, bestDist <= maxMeters else { return nil }
        return Hit(index: bestIndex, point: points[bestIndex], distanceMeters: bestDist)
    }

    static func dwellCovering(dwells: [DwellStops.Stop], index: Int) -> DwellStops.Stop? {
        dwells.first { index >= $0.startIndex && index <= $0.endIndex }
    }
}
