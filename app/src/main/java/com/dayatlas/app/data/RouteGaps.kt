package com.dayatlas.app.data

/**
 * Decides where a day's track should be drawn as disconnected segments
 * instead of one continuous polyline.
 *
 * After airplane mode / Doze / null GPS, the next fix can sit many km away
 * while [JumpFilter] still accepts it (elapsed time makes the implied speed
 * look like normal driving). Connecting that hop draws a fake corridor line;
 * repeating the hop (bad fix ↔ real fix) looks like parallel overlapping tracks.
 *
 * Sparse external tracks (myTracks ~5 min) produce 5–8 km highway chords that
 * are real driving — those must stay continuous. Distance-only / always-on
 * speed breaks used to shatter them into single-point "segments" so the map
 * showed pins but no line (while day km still summed correctly).
 */
object RouteGaps {
    /**
     * Any hop at least this long after a tracking gap is treated as a
     * reconnect, not a driven path.
     *
     * 6 min (not 5) so external apps that sample “every 5 minutes” but
     * land at 5:01–5:05 still draw/count as continuous driving. Real
     * stops in those GPX files are typically 10+ minutes.
     */
    const val GAP_MS = 6 * 60_000L

    /** Ignore tiny reconnects (still inside the same block). */
    const val MIN_BREAK_METERS = 800.0

    /**
     * Dense-sample explosion: a single hop this long inside
     * [DENSE_SPIKE_MS] is never drawn continuously (1 min × ~120 km/h).
     * Not applied to multi-minute chords — those are normal for ~5 min
     * trackers.
     */
    const val MAX_CONTINUOUS_METERS = 2_000.0

    /**
     * Window for [MAX_CONTINUOUS_METERS] / [BREAK_SPEED_KMH] map breaks.
     * Above this, only [JumpFilter] + [GAP_MS] split the polyline.
     */
    const val DENSE_SPIKE_MS = 90_000L

    /**
     * ≥ [MIN_BREAK_METERS] hops faster than this inside [DENSE_SPIKE_MS]
     * break the polyline (1 min × 90 km/h ≈ 1.5 km GPS spikes).
     */
    const val BREAK_SPEED_KMH = 90.0

    fun shouldBreak(previous: TrackPoint, current: TrackPoint): Boolean {
        val distance = Geo.haversineMeters(
            previous.lat,
            previous.lon,
            current.lat,
            current.lon,
        )
        if (distance < MIN_BREAK_METERS) return false
        if (JumpFilter.isJump(previous, current)) return true
        val dt = current.timeMillis - previous.lastTimeMillis
        if (dt > GAP_MS) return true
        // Short-interval spikes only — do not shatter ~5 min highway chords.
        if (dt > 0L && dt <= DENSE_SPIKE_MS) {
            if (distance >= MAX_CONTINUOUS_METERS) return true
            val speedKmh = (distance / (dt / 1_000.0)) * 3.6
            if (speedKmh > BREAK_SPEED_KMH) return true
        }
        return false
    }

    /** Split indexes are the start of each contiguous run (always includes 0). */
    fun segmentStarts(points: List<TrackPoint>): List<Int> {
        if (points.isEmpty()) return emptyList()
        val starts = ArrayList<Int>(4)
        starts.add(0)
        for (i in 1 until points.size) {
            if (shouldBreak(points[i - 1], points[i])) {
                starts.add(i)
            }
        }
        return starts
    }
}
