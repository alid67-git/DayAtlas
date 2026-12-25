import Foundation

/// Mirrors Android `StationaryBackoff` — adaptive sampling ladder.
enum StationaryBackoff {
    static let streakToStep = 3
    static let movementStreakToReset = 2
    static let motionFloorSeconds = 10
    static let maxBackoffIntervalSeconds = 300
    /// At or below this effective interval the GPS stream stays on.
    /// 3 min and 5 min waits turn the stream off until the next sample or motion.
    static let gpsWarmCeilingSeconds = 60
    static let coarseningEnabledFlag = true

    static func keepsGpsWarm(_ effectiveIntervalSeconds: Int) -> Bool {
        effectiveIntervalSeconds <= gpsWarmCeilingSeconds
    }

    struct State: Equatable {
        var effectiveIntervalSeconds: Int
        var stationaryStreak: Int
        var lastLat: Double?
        var lastLon: Double?
        var movingStreak: Int
    }

    static func read(_ prefs: AppPrefs = .shared) -> State {
        State(
            effectiveIntervalSeconds: prefs.effectiveIntervalSeconds,
            stationaryStreak: prefs.stationaryStreak,
            lastLat: prefs.lastSampleLat,
            lastLon: prefs.lastSampleLon,
            movingStreak: prefs.movingStreak,
        )
    }

    static func write(_ prefs: AppPrefs = .shared, _ state: State) {
        prefs.effectiveIntervalSeconds = state.effectiveIntervalSeconds
        prefs.stationaryStreak = state.stationaryStreak
        prefs.lastSampleLat = state.lastLat
        prefs.lastSampleLon = state.lastLon
        prefs.movingStreak = state.movingStreak
    }

    static func recordSample(lat: Double, lon: Double, prefs: AppPrefs = .shared) {
        let next = onSample(
            lat: lat,
            lon: lon,
            userBaseSeconds: prefs.intervalSeconds,
            state: read(prefs),
        )
        write(prefs, next)
    }

    /// Significant-motion hint: drop to motion rate; keep sit-still anchor.
    static func speedUpForSuspectedMotion(prefs: AppPrefs = .shared) {
        let motion = motionFloor(userBaseSeconds: prefs.intervalSeconds)
        let state = read(prefs)
        guard state.effectiveIntervalSeconds > motion else { return }
        write(prefs, State(
            effectiveIntervalSeconds: motion,
            stationaryStreak: 0,
            lastLat: state.lastLat,
            lastLon: state.lastLon,
            movingStreak: state.movingStreak,
        ))
    }

    static func reset(userBaseSeconds: Int) -> State {
        let base = clampToAllowed(userBaseSeconds)
        return State(
            effectiveIntervalSeconds: base,
            stationaryStreak: 0,
            lastLat: nil,
            lastLon: nil,
            movingStreak: 0,
        )
    }

    static func motionFloor(
        userBaseSeconds: Int,
        allowed: [Int] = AppPrefs.allowedIntervalSeconds,
    ) -> Int {
        let base = clampToAllowed(userBaseSeconds, allowed: allowed)
        let candidate = min(base, motionFloorSeconds)
        return allowed.contains(candidate) ? candidate : motionFloorSeconds
    }

    static func onSample(
        lat: Double,
        lon: Double,
        userBaseSeconds: Int,
        state: State,
        allowed: [Int] = AppPrefs.allowedIntervalSeconds,
        coarseningEnabled: Bool = coarseningEnabledFlag,
    ) -> State {
        let base = clampToAllowed(userBaseSeconds, allowed: allowed)
        let motion = motionFloor(userBaseSeconds: userBaseSeconds, allowed: allowed)
        guard let prevLat = state.lastLat, let prevLon = state.lastLon else {
            return State(
                effectiveIntervalSeconds: base,
                stationaryStreak: 0,
                lastLat: lat,
                lastLon: lon,
                movingStreak: 0,
            )
        }

        let distance = Geo.haversineMeters(prevLat, prevLon, lat, lon)
        var effective = clampToAllowed(state.effectiveIntervalSeconds, allowed: allowed)
        let coarseCap = coarseCapFor(userBaseSeconds: base)
        if effective > coarseCap { effective = coarseCap }

        if distance > Geo.samePlaceRadiusM {
            let moveStreak = state.movingStreak + 1
            if moveStreak < movementStreakToReset {
                return State(
                    effectiveIntervalSeconds: motion,
                    stationaryStreak: 0,
                    lastLat: prevLat,
                    lastLon: prevLon,
                    movingStreak: moveStreak,
                )
            }
            return State(
                effectiveIntervalSeconds: motion,
                stationaryStreak: 0,
                lastLat: lat,
                lastLon: lon,
                movingStreak: 0,
            )
        }

        let streak = state.stationaryStreak + 1
        if streak < streakToStep {
            return State(
                effectiveIntervalSeconds: effective,
                stationaryStreak: streak,
                lastLat: prevLat,
                lastLon: prevLon,
                movingStreak: 0,
            )
        }

        let nextRaw = coarseningEnabled ? nextCoarser(effective, allowed: allowed) : nil
        let next = nextRaw.map { min($0, coarseCap) }
        if let next, next > effective {
            return State(
                effectiveIntervalSeconds: max(next, base),
                stationaryStreak: 0,
                lastLat: prevLat,
                lastLon: prevLon,
                movingStreak: 0,
            )
        }
        return State(
            effectiveIntervalSeconds: max(effective, base),
            stationaryStreak: 0,
            lastLat: prevLat,
            lastLon: prevLon,
            movingStreak: 0,
        )
    }

    static func nextCoarser(_ current: Int, allowed: [Int] = AppPrefs.allowedIntervalSeconds) -> Int? {
        if let idx = allowed.firstIndex(of: current) {
            return allowed.indices.contains(idx + 1) ? allowed[idx + 1] : nil
        }
        return allowed.first { $0 > current }
    }

    static func coarseCapFor(userBaseSeconds: Int) -> Int {
        max(userBaseSeconds, maxBackoffIntervalSeconds)
    }

    static func clampToAllowed(
        _ seconds: Int,
        allowed: [Int] = AppPrefs.allowedIntervalSeconds,
    ) -> Int {
        allowed.contains(seconds) ? seconds : AppPrefs.defaultIntervalSeconds
    }
}
