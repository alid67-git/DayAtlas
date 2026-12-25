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
        false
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

    /// Interval stays 60 s. Motion does not request an earlier sample.
    static func speedUpForSuspectedMotion(prefs: AppPrefs = .shared) {}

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
        let base = AppPrefs.defaultIntervalSeconds
        guard let prevLat = state.lastLat, let prevLon = state.lastLon else {
            return State(
                effectiveIntervalSeconds: base,
                stationaryStreak: 0,
                lastLat: lat,
                lastLon: lon,
                movingStreak: 0,
            )
        }

        let moved = Geo.haversineMeters(prevLat, prevLon, lat, lon) > Geo.samePlaceRadiusM
        return State(
            effectiveIntervalSeconds: base,
            stationaryStreak: 0,
            lastLat: moved ? lat : prevLat,
            lastLon: moved ? lon : prevLon,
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
