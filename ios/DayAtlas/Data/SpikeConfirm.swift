import Foundation

/// Soft GPS spikes (mirrors Android SpikeConfirm.kt).
/// Hard teleports are still rejected by JumpFilter before this runs.
enum SpikeConfirm {
    enum Outcome {
        case hold(pending: TrackPoint)
        case dropPending(candidate: TrackPoint)
        case commitPendingThen(pending: TrackPoint, candidate: TrackPoint)
        case process(candidate: TrackPoint)
    }

    static func decide(
        lastCommitted: TrackPoint?,
        pending: TrackPoint?,
        candidate: TrackPoint,
        samePlaceRadiusM: Double = Geo.samePlaceRadiusM,
    ) -> Outcome {
        guard let lastCommitted else {
            return .process(candidate: candidate)
        }
        if let pending {
            let backHome = Geo.haversineMeters(
                lastCommitted.lat, lastCommitted.lon,
                candidate.lat, candidate.lon,
            ) < samePlaceRadiusM
            if backHome {
                return .dropPending(candidate: candidate)
            }
            let gapBeforePending = pending.timeMillis - lastCommitted.lastTimeMillis > RouteGaps.gapMs
            if gapBeforePending {
                let confirmRadiusM = confirmRadiusMeters(
                    pending: pending,
                    candidate: candidate,
                    samePlaceRadiusM: samePlaceRadiusM,
                )
                let nearPending = Geo.haversineMeters(
                    pending.lat, pending.lon,
                    candidate.lat, candidate.lon,
                ) <= confirmRadiusM
                return nearPending
                    ? .commitPendingThen(pending: pending, candidate: candidate)
                    : .hold(pending: candidate)
            }
            return .commitPendingThen(pending: pending, candidate: candidate)
        }
        let drift = Geo.haversineMeters(
            lastCommitted.lat, lastCommitted.lon,
            candidate.lat, candidate.lon,
        )
        if drift < samePlaceRadiusM {
            return .process(candidate: candidate)
        }
        return .hold(pending: candidate)
    }

    static func confirmRadiusMeters(
        pending: TrackPoint,
        candidate: TrackPoint,
        samePlaceRadiusM: Double = Geo.samePlaceRadiusM,
    ) -> Double {
        let dtSec = Double(max(0, candidate.timeMillis - pending.timeMillis)) / 1000.0
        let motionBudgetM = (JumpFilter.maxSpeedKmh / 3.6) * dtSec
        return max(samePlaceRadiusM, motionBudgetM)
    }
}
