import Foundation

/// Mirrors app/.../SpeedStats.kt.
enum SpeedStats {
    struct Stats: Equatable {
        let maxSpeedKmh: Double
        let avgSpeedKmh: Double
        let activeMillis: Int64

        static let empty = Stats(maxSpeedKmh: 0, avgSpeedKmh: 0, activeMillis: 0)
    }

    static func compute(_ points: [TrackPoint]) -> Stats {
        guard points.count >= 2 else { return .empty }
        var maxSpeed = 0.0
        var activeMillis: Int64 = 0
        var movingDistanceM = 0.0
        for seg in TrackMotion.pathLegs(points) {
            if seg.speedKmh > maxSpeed { maxSpeed = seg.speedKmh }
            activeMillis += seg.dtMs
            movingDistanceM += seg.distanceMeters
        }
        let avgSpeed: Double
        if activeMillis > 0 {
            avgSpeed = (movingDistanceM / (Double(activeMillis) / 1000.0)) * 3.6
        } else {
            avgSpeed = 0
        }
        return Stats(maxSpeedKmh: maxSpeed, avgSpeedKmh: avgSpeed, activeMillis: activeMillis)
    }

    static func formatSpeed(_ kmh: Double) -> String {
        if kmh <= 0 { return "—" }
        return String(format: "%.0f km/s", kmh).replacingOccurrences(of: "km/s", with: "km/h")
    }

    static func formatActive(_ millis: Int64) -> String {
        if millis <= 0 { return "—" }
        let totalMin = Int(millis / 60_000)
        let h = totalMin / 60
        let m = totalMin % 60
        if h > 0 { return "\(h) sa \(m) dk" }
        return "\(m) dk"
    }
}
