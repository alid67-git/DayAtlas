import Foundation

/// Mirrors app/.../TrackMotion.kt pathLegs / SpeedStats inputs.
enum TrackMotion {
    static let pathNoiseFloorM = 15.0
    static let pathOscillationMaxMeters = 120.0
    static let pathOscillationDot = -0.3
    static let pathStationarySpeedKmh = 4.0
    static let pathCompareIntervalMs: Int64 = 60_000
    static let maxSegmentGapMs = RouteGaps.driveGapMs
    static let maxRealisticSpeedKmh = JumpFilter.maxSpeedKmh

    struct Segment: Equatable {
        let distanceMeters: Double
        let speedKmh: Double
        let dtMs: Int64
        let dLat: Double
        let dLon: Double
    }

    static func pathAnchors(_ points: [TrackPoint]) -> [TrackPoint] {
        guard points.count >= 3 else { return points }
        var out: [TrackPoint] = [points[0]]
        let lastIndex = points.count - 1
        for i in 1..<lastIndex {
            let p = points[i]
            let dt = p.timeMillis - out[out.count - 1].lastTimeMillis
            if dt >= pathCompareIntervalMs {
                out.append(p)
            }
        }
        let end = points[lastIndex]
        let last = out[out.count - 1]
        if last.timeMillis != end.timeMillis || last.lat != end.lat || last.lon != end.lon {
            out.append(end)
        }
        return out
    }

    static func pathSegment(prev: TrackPoint, cur: TrackPoint) -> Segment? {
        let dtMs = cur.timeMillis - prev.lastTimeMillis
        if dtMs <= 0 || dtMs > maxSegmentGapMs { return nil }
        let distM = Geo.haversineMeters(prev.lat, prev.lon, cur.lat, cur.lon)
        if distM < pathNoiseFloorM { return nil }
        if JumpFilter.isJump(previous: prev, candidate: cur) { return nil }
        let speedKmh = (distM / (Double(dtMs) / 1000.0)) * 3.6
        if speedKmh < pathStationarySpeedKmh || speedKmh > maxRealisticSpeedKmh { return nil }
        return Segment(
            distanceMeters: distM,
            speedKmh: speedKmh,
            dtMs: dtMs,
            dLat: cur.lat - prev.lat,
            dLon: cur.lon - prev.lon,
        )
    }

    static func pathLegs(_ points: [TrackPoint]) -> [Segment] {
        let anchors = pathAnchors(points)
        guard anchors.count >= 2 else { return [] }
        var out: [Segment] = []
        for i in 1..<anchors.count {
            guard let seg = pathSegment(prev: anchors[i - 1], cur: anchors[i]) else { continue }
            if let last = out.last, isCourtyardOscillation(last, seg) {
                out.removeLast()
                continue
            }
            out.append(seg)
        }
        return out
    }

    private static func isCourtyardOscillation(_ a: Segment, _ b: Segment) -> Bool {
        if a.distanceMeters > pathOscillationMaxMeters { return false }
        if b.distanceMeters > pathOscillationMaxMeters { return false }
        let aLen = hypot(a.dLat, a.dLon)
        let bLen = hypot(b.dLat, b.dLon)
        if aLen < 1e-12 || bLen < 1e-12 { return false }
        let dot = (a.dLat * b.dLat + a.dLon * b.dLon) / (aLen * bLen)
        return dot <= pathOscillationDot
    }
}
