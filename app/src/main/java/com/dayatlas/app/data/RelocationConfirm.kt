package com.dayatlas.app.data

/**
 * A single fix tens or hundreds of kilometres from the last pin is still a
 * teleport ([JumpFilter]). The same place showing up again is not: the
 * person moved (flight, long tunnel, radio gap) and the track should start
 * again there, with the hop left undrawn and uncounted.
 *
 * Three fixes inside one block ([RouteGaps.MIN_BREAK_METERS]) confirm the
 * new place. Two matching wrong fixes used to be enough to draw a fake
 * corridor, so a pair still waits. A fix that is not in that block replaces
 * the hold. A fix consistent with the last saved pin abandons the hold.
 */
object RelocationConfirm {
    const val REQUIRED_FIXES = 3

    sealed class Outcome {
        /** Still gathering. Nothing is added to the track. */
        data class Hold(val cluster: List<TrackPoint>) : Outcome()

        /** [cluster] is the new place, oldest first. Commit it and move the anchor. */
        data class Commit(val cluster: List<TrackPoint>) : Outcome()

        /** The new fix belongs on the existing track. Drop the hold. */
        data object Resume : Outcome()
    }

    /**
     * @return null when [candidate] is an ordinary fix and nothing is held.
     *   The caller keeps the normal accept / soft-spike path.
     */
    fun decide(
        lastCommitted: TrackPoint?,
        cluster: List<TrackPoint>,
        candidate: TrackPoint,
        similarRadiusM: Double = RouteGaps.MIN_BREAK_METERS,
    ): Outcome? {
        if (lastCommitted == null) return null
        val far = JumpFilter.isJump(lastCommitted, candidate)
        if (!far && cluster.isEmpty()) return null
        if (!far) return Outcome.Resume
        val anchor = cluster.firstOrNull()
        val similar = anchor != null &&
            Geo.haversineMeters(anchor.lat, anchor.lon, candidate.lat, candidate.lon) <= similarRadiusM
        val next = if (similar) cluster + candidate else listOf(candidate)
        return if (next.size >= REQUIRED_FIXES) Outcome.Commit(next) else Outcome.Hold(next)
    }
}
