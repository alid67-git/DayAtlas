import Foundation

/// Mirrors app/.../JumpFilter.kt — GPS teleport / spike detection.
enum JumpFilter {
    static let maxSpeedKmh = 120.0
    static let maxSegmentMeters = 30_000.0

    struct Jump: Equatable, Identifiable {
        let index: Int
        let point: TrackPoint
        let distanceMeters: Double
        let speedKmh: Double
        let deltaMillis: Int64

        var id: Int { index }
    }

    static func isJump(previous: TrackPoint, candidate: TrackPoint) -> Bool {
        let distance = Geo.haversineMeters(previous.lat, previous.lon, candidate.lat, candidate.lon)
        if distance >= maxSegmentMeters { return true }
        let dt = candidate.timeMillis - previous.lastTimeMillis
        if dt <= 0 { return distance > 50.0 }
        let speedKmh = (distance / (Double(dt) / 1000.0)) * 3.6
        return speedKmh > maxSpeedKmh
    }

    static func shouldAccept(existing: [TrackPoint], candidate: TrackPoint) -> Bool {
        guard let previous = existing.last else { return true }
        return !isJump(previous: previous, candidate: candidate)
    }

    /// Anchors on last accepted point (same as Android) so one bad fix ≠ two rows.
    static func findJumps(_ points: [TrackPoint]) -> [Jump] {
        guard points.count >= 2 else { return [] }
        var out: [Jump] = []
        var anchorIndex = 0
        for i in 1..<points.count {
            let anchor = points[anchorIndex]
            let cur = points[i]
            // Confirmed new place becomes the anchor even when the hop is a hard jump.
            if !isJump(previous: anchor, candidate: cur) || cur.confirmedPlace {
                anchorIndex = i
                continue
            }
            let distance = Geo.haversineMeters(anchor.lat, anchor.lon, cur.lat, cur.lon)
            let dt = max(1, cur.timeMillis - anchor.lastTimeMillis)
            let speedKmh = (distance / (Double(dt) / 1000.0)) * 3.6
            out.append(
                Jump(
                    index: i,
                    point: cur,
                    distanceMeters: distance,
                    speedKmh: speedKmh,
                    deltaMillis: cur.timeMillis - anchor.lastTimeMillis,
                ),
            )
        }
        return out
    }
}
