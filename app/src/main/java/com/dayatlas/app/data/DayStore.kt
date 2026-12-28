package com.dayatlas.app.data

import android.content.Context
import android.location.Location
import java.io.File
import java.time.LocalDate
import java.time.ZoneId
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

data class AppendResult(
    val record: DayRecord,
    /** True when a new pin was added (not same-place time refresh / reject). */
    val geometryChanged: Boolean,
    /** False when a teleport jump was rejected and nothing was written. */
    val wrote: Boolean,
)

class DayStore(context: Context) {
    private val appContext = context.applicationContext

    fun daysDir(): File = File(appContext.filesDir, "days").also { it.mkdirs() }

    fun jsonFile(dateIso: String): File = File(daysDir(), "$dateIso.json")

    fun gpxFile(dateIso: String): File = File(daysDir(), "$dateIso.gpx")

    fun load(dateIso: String): DayRecord? = lock.withLock {
        memoryToday?.takeIf { it.date == dateIso }?.let { return@withLock it }
        val loaded = loadUnlocked(dateIso) ?: return@withLock null
        if (dateIso == DayTitle.iso(DayTitle.localToday())) {
            memoryToday = loaded
        }
        loaded
    }

    fun loadToday(zoneId: ZoneId = ZoneId.systemDefault()): DayRecord {
        val date = DayTitle.localToday(zoneId)
        val iso = DayTitle.iso(date)
        return load(iso) ?: DayRecord.empty(iso, DayTitle.format(date))
    }

    /** Dates that have a JSON day file, ascending. */
    fun listDates(): List<LocalDate> = lock.withLock {
        daysDir().listFiles()
            ?.asSequence()
            ?.filter { it.isFile && it.name.endsWith(".json") }
            ?.mapNotNull { runCatching { LocalDate.parse(it.name.removeSuffix(".json")) }.getOrNull() }
            ?.sorted()
            ?.toList()
            .orEmpty()
    }

    fun loadRange(from: LocalDate, to: LocalDate): List<DayRecord> {
        if (to.isBefore(from)) return emptyList()
        val out = ArrayList<DayRecord>()
        var day = from
        while (!day.isAfter(to)) {
            val record = load(DayTitle.iso(day))
            if (record != null && record.points.isNotEmpty()) {
                out.add(record)
            }
            day = day.plusDays(1)
        }
        return out
    }

    fun append(
        location: Location,
        zoneId: ZoneId = ZoneId.systemDefault(),
        wallTimeMillis: Long = System.currentTimeMillis(),
    ): AppendResult = lock.withLock {
        // Day file follows the phone calendar; GPS time alone used to pull
        // late-evening samples onto the next day when the fix clock was ahead.
        val bucket = SampleDayBucket.resolve(
            gpsTimeMillis = location.time,
            wallTimeMillis = wallTimeMillis,
            zoneId = zoneId,
        )
        val localDate = bucket.localDate
        val timeMillis = bucket.pointTimeMillis
        val iso = DayTitle.iso(localDate)
        if (pendingDateIso != null && pendingDateIso != iso) {
            pendingPoint = null
            pendingDateIso = null
        }
        var existing = loadUnlocked(iso) ?: DayRecord.empty(iso, DayTitle.format(localDate))
        val point = TrackPoint(
            timeMillis = timeMillis,
            lat = location.latitude,
            lon = location.longitude,
            accuracyMeters = if (location.hasAccuracy()) location.accuracy else null,
        )
        val pending = pendingPoint.takeIf { pendingDateIso == iso } ?: existing.spikePending
        if (pending != null && pendingDateIso != iso) {
            pendingPoint = pending
            pendingDateIso = iso
        }
        val lastCommitted = existing.points.lastOrNull()

        // A far fix is not drawn until the same place shows up three times.
        // Handled before the soft-spike gate so a flight is not thrown away
        // by the 30 km cap, and is not committed on a single sample.
        when (
            val relocation = RelocationConfirm.decide(
                lastCommitted = lastCommitted,
                cluster = existing.relocationHold,
                candidate = point,
            )
        ) {
            is RelocationConfirm.Outcome.Hold -> {
                pendingPoint = null
                pendingDateIso = null
                val updated = existing.copy(
                    relocationHold = relocation.cluster,
                    gpsCheckCount = existing.checkCount + 1,
                    spikePending = null,
                )
                persistUnlocked(updated)
                return@withLock AppendResult(updated, geometryChanged = false, wrote = true)
            }
            is RelocationConfirm.Outcome.Commit -> {
                pendingPoint = null
                pendingDateIso = null
                return@withLock commitRelocation(existing, relocation.cluster)
            }
            is RelocationConfirm.Outcome.Resume -> {
                if (existing.relocationHold.isNotEmpty()) {
                    existing = existing.copy(relocationHold = emptyList())
                    persistUnlocked(existing)
                }
            }
            null -> Unit
        }

        // Resolve a held soft-departure before judging the new fix against disk.
        if (pending != null && lastCommitted != null) {
            when (
                val decision = SpikeConfirm.decide(
                    lastCommitted = lastCommitted,
                    pending = pending,
                    candidate = point,
                )
            ) {
                is SpikeConfirm.Outcome.DropPending -> {
                    pendingPoint = null
                    pendingDateIso = null
                    existing = clearSpikePending(existing)
                    if (!JumpFilter.shouldAccept(existing.points, decision.candidate)) {
                        return@withLock AppendResult(existing, geometryChanged = false, wrote = false)
                    }
                    return@withLock commitCandidate(existing, decision.candidate)
                }
                is SpikeConfirm.Outcome.CommitPendingThen -> {
                    pendingPoint = null
                    pendingDateIso = null
                    existing = commitGeometry(existing, decision.pending)
                    if (!JumpFilter.shouldAccept(existing.points, decision.candidate)) {
                        return@withLock AppendResult(existing, geometryChanged = true, wrote = true)
                    }
                    return@withLock commitCandidate(existing, decision.candidate)
                }
                is SpikeConfirm.Outcome.Hold -> {
                    // Long-gap wander: replace the held soft spike, still no geometry.
                    pendingPoint = decision.pending
                    pendingDateIso = iso
                    val updated = existing.copy(
                        gpsCheckCount = existing.checkCount + 1,
                        spikePending = decision.pending,
                    )
                    persistUnlocked(updated)
                    return@withLock AppendResult(updated, geometryChanged = false, wrote = true)
                }
                else -> Unit // Process not expected while pending != null
            }
        }

        if (!JumpFilter.shouldAccept(existing.points, point)) {
            return@withLock AppendResult(existing, geometryChanged = false, wrote = false)
        }

        when (
            val decision = SpikeConfirm.decide(
                lastCommitted = existing.points.lastOrNull(),
                pending = null,
                candidate = point,
            )
        ) {
            is SpikeConfirm.Outcome.Hold -> {
                pendingPoint = decision.pending
                pendingDateIso = iso
                val updated = existing.copy(
                    gpsCheckCount = existing.checkCount + 1,
                    spikePending = decision.pending,
                )
                persistUnlocked(updated)
                return@withLock AppendResult(updated, geometryChanged = false, wrote = true)
            }
            is SpikeConfirm.Outcome.Process -> {
                return@withLock commitCandidate(existing, decision.candidate)
            }
            else -> {
                // Pending already resolved above.
                return@withLock commitCandidate(existing, point)
            }
        }
    }

    /**
     * Writes a confirmed relocation. Earlier fixes in [cluster] were already
     * counted while held; only the confirming fix bumps the GPS counter.
     * The first pin is marked [TrackPoint.confirmedPlace] so the map keeps
     * the new city instead of healing it off as a trailing teleport.
     */
    private fun commitRelocation(existing: DayRecord, cluster: List<TrackPoint>): AppendResult {
        var rec = existing.copy(relocationHold = emptyList(), spikePending = null)
        var geometryChanged = false
        cluster.forEachIndexed { index, raw ->
            val point = if (index == 0) raw.copy(confirmedPlace = true) else raw
            val bump = if (index == cluster.lastIndex) 1 else 0
            val result = commitCandidate(rec, point, checkBump = bump)
            rec = result.record
            geometryChanged = geometryChanged || result.geometryChanged
        }
        return AppendResult(rec, geometryChanged = geometryChanged, wrote = true)
    }

    /** Same-place refresh or append a new pin; always bumps [DayRecord.gpsCheckCount]. */
    private fun commitCandidate(
        existing: DayRecord,
        point: TrackPoint,
        checkBump: Int = 1,
    ): AppendResult {
        val nextChecks = existing.checkCount + checkBump
        val last = existing.points.lastOrNull()
        if (last != null) {
            val drift = Geo.haversineMeters(last.lat, last.lon, point.lat, point.lon)
            if (drift < Geo.SAME_PLACE_RADIUS_M) {
                // Keep arrival [TrackPoint.timeMillis]; only advance last seen
                // so ≥15 min dwells are still detectable after pin collapse.
                val refreshed = last.copy(
                    lastTimeMillis = point.timeMillis.coerceAtLeast(last.lastTimeMillis),
                    accuracyMeters = point.accuracyMeters ?: last.accuracyMeters,
                )
                val points = existing.points.dropLast(1) + refreshed
                val updated = existing.copy(
                    points = points,
                    distanceMeters = Geo.pathLengthMeters(points),
                    gpsCheckCount = nextChecks,
                    spikePending = null,
                )
                persistUnlocked(updated)
                return AppendResult(updated, geometryChanged = false, wrote = true)
            }
        }
        return AppendResult(commitGeometry(existing, point, nextChecks), geometryChanged = true, wrote = true)
    }

    private fun clearSpikePending(existing: DayRecord): DayRecord {
        if (existing.spikePending == null) return existing
        val cleared = existing.copy(spikePending = null)
        persistUnlocked(cleared)
        return cleared
    }

    private fun commitGeometry(
        existing: DayRecord,
        point: TrackPoint,
        gpsCheckCount: Int = existing.gpsCheckCount,
    ): DayRecord {
        val points = existing.points + point
        val updated = existing.copy(
            points = points,
            distanceMeters = Geo.pathLengthMeters(points),
            gpsCheckCount = gpsCheckCount.coerceAtLeast(points.size),
            spikePending = null,
        )
        persistUnlocked(updated)
        return updated
    }

    /**
     * Removes the point at [index] for [dateIso], recalculates distance, and
     * rewrites JSON + GPX. Returns the updated record, or null if missing /
     * out of range.
     */
    fun removePointAt(dateIso: String, index: Int): DayRecord? = lock.withLock {
        val existing = loadUnlocked(dateIso) ?: return@withLock null
        if (index !in existing.points.indices) return@withLock null
        val points = existing.points.toMutableList().also { it.removeAt(index) }
        if (points.isEmpty()) {
            // A note or photos keep the day file alive even with zero
            // points left - otherwise deleting the last point would
            // silently take them with it.
            if (existing.note.isNullOrEmpty() &&
                existing.photos.isEmpty() &&
                existing.dwellNotes.isEmpty() &&
                existing.dwellPhotos.isEmpty()
            ) {
                jsonFile(dateIso).delete()
                gpxFile(dateIso).delete()
                if (memoryToday?.date == dateIso) memoryToday = null
                return@withLock DayRecord.empty(dateIso, existing.title)
            }
            val emptied = existing.copy(points = points, distanceMeters = 0.0)
            persistUnlocked(emptied, writeGpx = true)
            return@withLock emptied
        }
        val updated = existing.copy(
            points = points,
            distanceMeters = Geo.pathLengthMeters(points),
        )
        persistUnlocked(updated, writeGpx = true)
        updated
    }

    /**
     * Sets or clears this day's free-form note - works for any date,
     * including one with no GPS points yet (a fresh JSON file is created
     * just to hold the note) or one in the past. Clearing the note on an
     * otherwise-pointless day deletes the file again instead of leaving an
     * empty husk that [listDates] would then treat as a real day.
     */
    fun setNote(dateIso: String, note: String?): DayRecord = lock.withLock {
        val trimmed = note?.trim()?.take(NOTE_MAX_LENGTH)?.ifEmpty { null }
        val existing = loadUnlocked(dateIso)
            ?: DayRecord.empty(dateIso, DayTitle.format(LocalDate.parse(dateIso)))
        val updated = existing.copy(note = trimmed)
        if (isEmptyShell(updated)) {
            jsonFile(dateIso).delete()
            gpxFile(dateIso).delete()
            if (memoryToday?.date == dateIso) memoryToday = null
            return@withLock updated
        }
        persistUnlocked(updated, writeGpx = shouldWriteGpx(updated))
        updated
    }

    /**
     * Sets or clears the optional note for one dwell stop ([DwellStops.Stop.noteKey]).
     */
    fun setDwellNote(dateIso: String, noteKey: Long, note: String?): DayRecord = lock.withLock {
        val trimmed = note?.trim()?.take(NOTE_MAX_LENGTH)?.ifEmpty { null }
        val existing = loadUnlocked(dateIso)
            ?: DayRecord.empty(dateIso, DayTitle.format(LocalDate.parse(dateIso)))
        val notes = existing.dwellNotes.toMutableMap()
        if (trimmed == null) {
            notes.remove(noteKey)
        } else {
            notes[noteKey] = trimmed
        }
        val updated = existing.copy(dwellNotes = notes)
        if (isEmptyShell(updated)) {
            jsonFile(dateIso).delete()
            gpxFile(dateIso).delete()
            if (memoryToday?.date == dateIso) memoryToday = null
            return@withLock updated
        }
        persistUnlocked(updated, writeGpx = shouldWriteGpx(updated))
        updated
    }

    /**
     * Sets or clears the optional photo for one dwell stop. Pass null to clear
     * the association (caller deletes the file via [PhotoStore] if needed).
     */
    fun setDwellPhoto(dateIso: String, noteKey: Long, photoName: String?): DayRecord = lock.withLock {
        val existing = loadUnlocked(dateIso)
            ?: DayRecord.empty(dateIso, DayTitle.format(LocalDate.parse(dateIso)))
        val photos = existing.dwellPhotos.toMutableMap()
        val trimmed = photoName?.trim()?.ifEmpty { null }
        if (trimmed == null) {
            photos.remove(noteKey)
        } else {
            photos[noteKey] = trimmed
        }
        val updated = existing.copy(dwellPhotos = photos)
        if (isEmptyShell(updated)) {
            jsonFile(dateIso).delete()
            gpxFile(dateIso).delete()
            if (memoryToday?.date == dateIso) memoryToday = null
            return@withLock updated
        }
        persistUnlocked(updated, writeGpx = shouldWriteGpx(updated))
        updated
    }

    /** Replaces this day's photo file-name list (see [PhotoStore]) after an add/delete. */
    fun setPhotos(dateIso: String, photos: List<String>): DayRecord = lock.withLock {
        val existing = loadUnlocked(dateIso)
            ?: DayRecord.empty(dateIso, DayTitle.format(LocalDate.parse(dateIso)))
        val updated = existing.copy(photos = photos)
        if (isEmptyShell(updated)) {
            jsonFile(dateIso).delete()
            gpxFile(dateIso).delete()
            if (memoryToday?.date == dateIso) memoryToday = null
            return@withLock updated
        }
        persistUnlocked(updated, writeGpx = shouldWriteGpx(updated))
        updated
    }

    /**
     * Overwrites a whole day from an imported/restored [DayRecord] (GPX restore).
     * Regenerates the derived GPX and refreshes the today cache when needed.
     * When the incoming day already has photos listed, those names are kept;
     * callers that merge Drive photo files should call [setPhotos] afterward.
     */
    fun replaceDay(record: DayRecord): DayRecord = lock.withLock {
        if (isEmptyShell(record)) {
            jsonFile(record.date).delete()
            gpxFile(record.date).delete()
            if (memoryToday?.date == record.date) memoryToday = null
            return@withLock record
        }
        // Preserve local photos / dwell annotations when the GPX import has none.
        val existing = loadUnlocked(record.date)
        val merged = if (existing == null) {
            record
        } else {
            record.copy(
                photos = record.photos.ifEmpty { existing.photos },
                dwellNotes = if (record.dwellNotes.isEmpty()) existing.dwellNotes else record.dwellNotes,
                dwellPhotos = if (record.dwellPhotos.isEmpty()) existing.dwellPhotos else record.dwellPhotos,
                gpsCheckCount = maxOf(record.gpsCheckCount, record.points.size),
            )
        }
        persistUnlocked(merged, writeGpx = true)
        merged
    }

    private fun isEmptyShell(record: DayRecord): Boolean =
        record.points.isEmpty() &&
            record.note.isNullOrEmpty() &&
            record.photos.isEmpty() &&
            record.dwellNotes.isEmpty() &&
            record.dwellPhotos.isEmpty()

    private fun shouldWriteGpx(record: DayRecord): Boolean =
        record.points.isNotEmpty() ||
            !record.note.isNullOrEmpty() ||
            record.photos.isNotEmpty() ||
            record.dwellNotes.isNotEmpty() ||
            record.dwellPhotos.isNotEmpty()

    private fun loadUnlocked(dateIso: String): DayRecord? {
        memoryToday?.takeIf { it.date == dateIso }?.let { return it }
        val file = jsonFile(dateIso)
        if (!file.exists()) return null
        return runCatching { DayJson.fromJson(file.readText()) }.getOrNull()
    }

    private fun persistUnlocked(record: DayRecord, writeGpx: Boolean = false) {
        daysDir()
        // Compact JSON (no pretty-print) — every GPS sample rewrites this file.
        DayJson.writeAtomic(jsonFile(record.date), DayJson.toJson(record))
        // GPX is derived; write on edit/export/backup, not on every sample.
        if (writeGpx) {
            DayJson.writeAtomic(gpxFile(record.date), DayJson.toGpx(record))
        }
        if (record.date == DayTitle.iso(DayTitle.localToday())) {
            memoryToday = record
        } else if (memoryToday?.date == record.date) {
            memoryToday = record
        }
    }

    /** Ensures on-disk GPX matches the JSON day file (backup / share). */
    fun ensureGpx(dateIso: String) = lock.withLock {
        val record = loadUnlocked(dateIso) ?: return@withLock
        DayJson.writeAtomic(gpxFile(dateIso), DayJson.toGpx(record))
    }

    fun ensureGpxForAllDays() = lock.withLock {
        daysDir().listFiles()
            ?.filter { it.isFile && it.name.endsWith(".json") }
            ?.forEach { file ->
                val iso = file.name.removeSuffix(".json")
                val record = loadUnlocked(iso) ?: return@forEach
                DayJson.writeAtomic(gpxFile(iso), DayJson.toGpx(record))
            }
    }

    companion object {
        /** Process-wide — SampleService / UI / backup must serialize on one lock. */
        private val lock = ReentrantLock()
        private var memoryToday: DayRecord? = null

        /**
         * Soft-departure candidate waiting for the next fix (A→B→A′ spike filter).
         * Not written to the day file until confirmed.
         */
        private var pendingPoint: TrackPoint? = null
        private var pendingDateIso: String? = null

        /** Matches the editor UI's own EditText/TextInputLayout counter cap. */
        const val NOTE_MAX_LENGTH = 500

        /** Test / process reset — clears in-memory pending spike state. */
        fun clearPendingSpikeForTests() {
            lock.withLock {
                pendingPoint = null
                pendingDateIso = null
            }
        }
    }
}
