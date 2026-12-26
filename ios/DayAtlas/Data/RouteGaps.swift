import Foundation

/// Mirrors app/.../RouteGaps.kt — where the map polyline should break.
enum RouteGaps {
    static let gapMs: Int64 = 6 * 60_000
    /// Late 5-minute driving samples stay connected up to this silence.
    static let driveGapMs: Int64 = 15 * 60_000
    static let minBreakMeters = 800.0
    /// 120 km/h for 90 s is 3.0 km. The old 2 km cap split 1-minute highway
    /// samples, so the map kept the pins and dropped the line.
    static let maxContinuousMeters = 3_200.0
    static let denseSpikeMs: Int64 = 90_000
    static let breakSpeedKmh = JumpFilter.maxSpeedKmh

    static func shouldBreak(previous: TrackPoint, current: TrackPoint) -> Bool {
        let distance = Geo.haversineMeters(previous.lat, previous.lon, current.lat, current.lon)
        if distance < minBreakMeters { return false }
        if JumpFilter.isJump(previous: previous, candidate: current) { return true }
        let dt = current.timeMillis - previous.lastTimeMillis
        if dt > driveGapMs { return true }
        if dt > 0 && dt <= denseSpikeMs {
            if distance >= maxContinuousMeters { return true }
            let speedKmh = (distance / (Double(dt) / 1000.0)) * 3.6
            if speedKmh > breakSpeedKmh { return true }
        }
        return false
    }

    /// Start indexes of each contiguous polyline run (always includes 0 when non-empty).
    static func segmentStarts(_ points: [TrackPoint]) -> [Int] {
        guard !points.isEmpty else { return [] }
        var starts = [0]
        for i in 1..<points.count {
            if shouldBreak(previous: points[i - 1], current: points[i]) {
                starts.append(i)
            }
        }
        return starts
    }

    static func segments(_ points: [TrackPoint]) -> [[TrackPoint]] {
        let starts = segmentStarts(points)
        guard !starts.isEmpty else { return [] }
        var out: [[TrackPoint]] = []
        for (idx, start) in starts.enumerated() {
            let end = idx + 1 < starts.count ? starts[idx + 1] : points.count
            out.append(Array(points[start..<end]))
        }
        return out
    }
}
