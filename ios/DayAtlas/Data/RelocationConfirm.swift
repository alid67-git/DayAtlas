import Foundation

/// Mirrors app/.../RelocationConfirm.kt.
/// Three fixes inside one block start a new track segment. One far fix stays a teleport.
enum RelocationConfirm {
    static let requiredFixes = 3

    enum Outcome {
        case hold(cluster: [TrackPoint])
        case commit(cluster: [TrackPoint])
        case resume
    }

    /// Nil when [candidate] is an ordinary fix and nothing is held.
    static func decide(
        lastCommitted: TrackPoint?,
        cluster: [TrackPoint],
        candidate: TrackPoint,
        similarRadiusM: Double = RouteGaps.minBreakMeters,
    ) -> Outcome? {
        guard let lastCommitted else { return nil }
        let far = JumpFilter.isJump(previous: lastCommitted, candidate: candidate)
        if !far && cluster.isEmpty { return nil }
        if !far { return .resume }
        let anchor = cluster.first
        let similar = anchor.map {
            Geo.haversineMeters($0.lat, $0.lon, candidate.lat, candidate.lon) <= similarRadiusM
        } ?? false
        let next = similar ? cluster + [candidate] : [candidate]
        return next.count >= requiredFixes ? .commit(cluster: next) : .hold(cluster: next)
    }
}
