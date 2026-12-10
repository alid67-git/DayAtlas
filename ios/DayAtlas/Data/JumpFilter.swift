import Foundation

/// Mirrors app/.../JumpFilter.kt — GPS teleport / spike detection.
enum JumpFilter {
    static let maxSpeedKmh = 120.0
    static let maxSegmentMeters = 30_000.0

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
}
