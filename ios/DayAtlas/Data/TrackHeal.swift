import Foundation

/// Display-path cleanup (mirrors Android TrackHeal.kt).
/// Does not persist unless the caller explicitly rewrites the day file.
enum TrackHeal {
    static let minSpikeScoreM = 400.0
    static let softDetourRatio = 1.8

    static func withoutReconnectTeleports(_ points: [TrackPoint]) -> [TrackPoint] {
        if points.count < 2 { return points }
        if points.count == 2 {
            return shouldDrop(previous: points[0], candidate: points[1]) ? [points[0]] : points
        }
        var working = points
        var guardCount = working.count
        while working.count >= 3, guardCount > 0 {
            guardCount -= 1
            var bestIdx = -1
            var bestScore = 0.0
            for i in 1..<(working.count - 1) {
                let score = spikeScore(previous: working[i - 1], candidate: working[i], next: working[i + 1])
                if score > bestScore {
                    bestScore = score
                    bestIdx = i
                }
            }
            if bestIdx < 0 || bestScore < minSpikeScoreM { break }
            working.remove(at: bestIdx)
        }
        while working.count >= 2,
              shouldDrop(previous: working[working.count - 2], candidate: working[working.count - 1]) {
            working.removeLast()
        }
        return working
    }

    static func spikeScore(previous: TrackPoint, candidate: TrackPoint, next: TrackPoint) -> Double {
        if candidate.confirmedPlace { return 0 }
        let dPrev = Geo.haversineMeters(previous.lat, previous.lon, candidate.lat, candidate.lon)
        let dNext = Geo.haversineMeters(candidate.lat, candidate.lon, next.lat, next.lon)
        let dSkip = Geo.haversineMeters(previous.lat, previous.lon, next.lat, next.lon)
        if dPrev + dNext <= dSkip + 40.0 { return 0.0 }

        let detour = dPrev + dNext - dSkip

        if dPrev >= RouteGaps.minBreakMeters,
           dNext >= RouteGaps.minBreakMeters,
           dSkip < RouteGaps.minBreakMeters {
            return detour
        }

        if dSkip < RouteGaps.maxContinuousMeters * 1.5,
           detour > dSkip * softDetourRatio,
           max(dPrev, dNext) >= RouteGaps.minBreakMeters {
            return detour
        }

        if JumpFilter.isJump(previous: previous, candidate: candidate),
           dSkip < JumpFilter.maxSegmentMeters,
           !JumpFilter.isJump(previous: previous, candidate: next) {
            return dPrev + dNext
        }

        if RouteGaps.shouldBreak(previous: previous, current: candidate),
           dSkip < dPrev * 0.6,
           dNext >= RouteGaps.minBreakMeters * 0.5 {
            return detour
        }
        return 0.0
    }

    static func shouldDrop(previous: TrackPoint, candidate: TrackPoint) -> Bool {
        if candidate.confirmedPlace { return false }
        if JumpFilter.isJump(previous: previous, candidate: candidate) { return true }
        let distance = Geo.haversineMeters(previous.lat, previous.lon, candidate.lat, candidate.lon)
        if distance < RouteGaps.minBreakMeters { return false }
        let dt = candidate.timeMillis - previous.lastTimeMillis
        if dt > RouteGaps.driveGapMs { return true }
        if dt > 0 && dt <= RouteGaps.denseSpikeMs && distance >= RouteGaps.maxContinuousMeters {
            return true
        }
        return false
    }
}
