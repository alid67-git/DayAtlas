package com.dayatlas.app.backup

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.documentfile.provider.DocumentFile
import com.dayatlas.app.data.DayRecord
import com.dayatlas.app.data.DayStore
import com.dayatlas.app.data.DayTitle
import com.dayatlas.app.data.PhotoStore
import com.dayatlas.app.prefs.AppPrefs
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Copies each local day's GPX file into a user-picked folder (typically
 * Google Drive via the system folder picker). Drive's own client then syncs
 * that folder to the cloud — no OAuth / Play Services Drive SDK.
 *
 * Each day is backed up exactly once, ever: once a day's GPX file exists in
 * the backup folder — from an auto run or a manual one, whichever happened
 * first — it is never re-uploaded, even if the local copy changes later
 * that day (more points appended, a jump deleted). This is deliberate: a
 * day's backup is a final snapshot, not something that keeps getting
 * overwritten.
 *
 * Auto-run triggers: [BackupScheduler]'s daily 23:00 alarm (independent of
 * app activity), plus opportunistic piggybacks on SampleService and app
 * start that can catch a day earlier in case the alarm is delayed. Manual
 * run available from Settings ("Şimdi yedekle") — same once-only rule
 * applies, so a manual backup does not get re-done by the next auto run.
 */
object DriveFolderBackup {
    private const val TAG = "DriveFolderBackup"
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val running = AtomicBoolean(false)

    data class Result(
        val ok: Boolean,
        val uploaded: Int = 0,
        val message: String? = null,
    )

    data class RestoreResult(
        val ok: Boolean,
        val restored: Int = 0,
        val message: String? = null,
    )

    enum class Target { DRIVE, ICLOUD }

    fun hasFolder(prefs: AppPrefs): Boolean =
        !prefs.driveTreeUri.isNullOrBlank() || !prefs.icloudTreeUri.isNullOrBlank()

    fun hasFolder(prefs: AppPrefs, target: Target): Boolean = !treeUri(prefs, target).isNullOrBlank()

    private fun treeUri(prefs: AppPrefs, target: Target): String? = when (target) {
        Target.DRIVE -> prefs.driveTreeUri
        Target.ICLOUD -> prefs.icloudTreeUri
    }

    private fun enabledTargets(prefs: AppPrefs): List<Target> = buildList {
        if (prefs.driveBackupEnabled && hasFolder(prefs, Target.DRIVE)) add(Target.DRIVE)
        if (prefs.icloudBackupEnabled && hasFolder(prefs, Target.ICLOUD)) add(Target.ICLOUD)
    }

    fun folderSummary(context: Context, prefs: AppPrefs): String? {
        val uri = prefs.driveTreeUri?.let(Uri::parse) ?: return null
        val tree = DocumentFile.fromTreeUri(context, uri) ?: return uri.toString()
        return tree.name ?: uri.lastPathSegment
    }

    fun folderSummary(context: Context, prefs: AppPrefs, target: Target): String? {
        val uri = treeUri(prefs, target)?.let(Uri::parse) ?: return null
        val tree = DocumentFile.fromTreeUri(context, uri) ?: return uri.toString()
        return tree.name ?: uri.lastPathSegment
    }

    /** Persistable grant after [Intent.ACTION_OPEN_DOCUMENT_TREE]. */
    fun takeFolder(context: Context, prefs: AppPrefs, treeUri: Uri, target: Target = Target.DRIVE) {
        val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        runCatching {
            context.contentResolver.takePersistableUriPermission(treeUri, flags)
        }
        when (target) {
            Target.DRIVE -> {
                prefs.driveTreeUri = treeUri.toString()
                // A (possibly different) folder was just picked - it needs its own
                // full scan before the "only today" shortcut is safe to use.
                prefs.driveInitialBackupDone = false
            }
            Target.ICLOUD -> {
                prefs.icloudTreeUri = treeUri.toString()
                prefs.icloudInitialBackupDone = false
            }
        }
    }

    fun clearFolder(context: Context, prefs: AppPrefs) {
        val uri = prefs.driveTreeUri?.let(Uri::parse)
        if (uri != null) {
            val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            runCatching { context.contentResolver.releasePersistableUriPermission(uri, flags) }
        }
        prefs.driveTreeUri = null
        prefs.lastDriveBackupDay = null
        prefs.driveInitialBackupDone = false
    }

    /**
     * If auto-backup is on and we have not yet backed up for [today], run once.
     * Silent — for [BackupCheckReceiver] / SampleService / Application.onCreate.
     * Once a full backup has completed at least once
     * ([AppPrefs.driveInitialBackupDone]), this only needs to check today's
     * file — every earlier day is already up there (or was already skipped
     * as unavailable) and, per the once-only rule, is never revisited.
     */
    fun maybeRunDaily(context: Context, onDone: (() -> Unit)? = null) {
        val app = context.applicationContext
        val prefs = AppPrefs(app)
        if (enabledTargets(prefs).isEmpty()) {
            onDone?.invoke()
            return
        }
        val today = DayTitle.iso(DayTitle.localToday())
        val driveDue = prefs.driveBackupEnabled && hasFolder(prefs, Target.DRIVE) &&
            prefs.lastDriveBackupDay != today
        val icloudDue = prefs.icloudBackupEnabled && hasFolder(prefs, Target.ICLOUD) &&
            prefs.lastICloudBackupDay != today
        if (!driveDue && !icloudDue) {
            onDone?.invoke()
            return
        }
        val fullScan = (driveDue && !prefs.driveInitialBackupDone) ||
            (icloudDue && !prefs.icloudInitialBackupDone)
        runAsync(app, prefs, fullScan = fullScan) { onDone?.invoke() }
    }

    /** Manual "Şimdi yedekle": always a full scan, so a jump deleted on an
     * older day (or a file added by restore) gets picked up too. */
    fun runNow(
        context: Context,
        onDone: (Result) -> Unit,
    ) {
        val app = context.applicationContext
        val prefs = AppPrefs(app)
        runAsync(app, prefs, fullScan = true, onDone = onDone)
    }

    private fun runAsync(
        context: Context,
        prefs: AppPrefs,
        fullScan: Boolean,
        onDone: ((Result) -> Unit)? = null,
    ) {
        if (!running.compareAndSet(false, true)) {
            main.post { onDone?.invoke(Result(false, message = "busy")) }
            return
        }
        io.execute {
            val result = runCatching { backupLocked(context, prefs, fullScan) }
                .getOrElse { e ->
                    Log.w(TAG, "backup failed", e)
                    Result(false, message = e.message ?: "error")
                }
            if (result.ok) {
                val today = DayTitle.iso(DayTitle.localToday())
                if (prefs.driveBackupEnabled && hasFolder(prefs, Target.DRIVE)) {
                    prefs.lastDriveBackupDay = today
                    if (fullScan) prefs.driveInitialBackupDone = true
                }
                if (prefs.icloudBackupEnabled && hasFolder(prefs, Target.ICLOUD)) {
                    prefs.lastICloudBackupDay = today
                    if (fullScan) prefs.icloudInitialBackupDone = true
                }
            }
            running.set(false)
            if (onDone != null) {
                main.post { onDone(result) }
            } else if (!result.ok) {
                Log.w(TAG, "daily backup: ${result.message}")
            }
        }
    }

    private fun backupLocked(context: Context, prefs: AppPrefs, fullScan: Boolean): Result {
        val targets = enabledTargets(prefs)
        if (targets.isEmpty()) return Result(false, message = "no_folder")
        var uploaded = 0
        var lastError: String? = null
        var anyOk = false
        for (target in targets) {
            val one = backupOne(context, prefs, fullScan, target)
            uploaded += one.uploaded
            if (one.ok) anyOk = true else lastError = one.message
        }
        if (anyOk) {
            val store = DayStore(context)
            for (date in store.listDates().map { DayTitle.iso(it) }) {
                val photos = store.load(date)?.photos.orEmpty()
                dropPhotosIfAllTargetsHaveThem(prefs, context, date, photos)
            }
        }
        return if (anyOk) Result(true, uploaded = uploaded, message = lastError) else {
            Result(false, uploaded = uploaded, message = lastError ?: "error")
        }
    }

    private fun backupOne(context: Context, prefs: AppPrefs, fullScan: Boolean, target: Target): Result {
        val uriStr = treeUri(prefs, target)
            ?: return Result(false, message = "no_folder")
        val tree = DocumentFile.fromTreeUri(context, Uri.parse(uriStr))
            ?: return Result(false, message = "invalid_folder")
        if (!tree.canWrite()) {
            return Result(false, message = "not_writable")
        }

        val daysDir = File(context.filesDir, "days")
        if (!daysDir.isDirectory) {
            return Result(true, uploaded = 0)
        }
        val todayIso = DayTitle.iso(DayTitle.localToday())
        val store = DayStore(context)
        val photoStore = PhotoStore(context)
        // Refresh derived GPX from JSON before upload.
        if (fullScan) store.ensureGpxForAllDays() else store.ensureGpx(todayIso)
        val files = daysDir.listFiles()
            ?.filter {
                it.isFile && it.name.endsWith(".gpx") &&
                    (fullScan || it.name.startsWith(todayIso))
            }
            ?.sortedBy { it.name }
            .orEmpty()
        if (files.isEmpty()) {
            return Result(true, uploaded = 0)
        }

        var count = 0
        for (file in files) {
            val dateIso = file.name.removeSuffix(".gpx")
            // Once a day's file exists in the backup folder, it is final —
            // never re-uploaded, no matter how the local copy changes
            // afterward. See the once-only rule in the class doc comment.
            if (tree.findFile(file.name) == null) {
                upsert(context, tree, file.name, "application/gpx+xml", file.readBytes())
                count++
            }
            count += backupPhotosForDay(context, tree, store, photoStore, dateIso)
        }
        return Result(true, uploaded = count)
    }

    /**
     * Uploads whichever of [dateIso]'s full-size photos aren't already in
     * the backup folder — named `<date>-<file>` so they sit flat alongside
     * the GPX files — then, once every one of that day's photos is
     * confirmed present there, drops the local full copies (see
     * [PhotoStore.dropFullCopiesAfterBackup]; the thumbnail stays).
     */
    private fun backupPhotosForDay(
        context: Context,
        tree: DocumentFile,
        store: DayStore,
        photoStore: PhotoStore,
        dateIso: String,
    ): Int {
        val photos = store.load(dateIso)?.photos.orEmpty()
        if (photos.isEmpty()) return 0
        var uploaded = 0
        for (name in photos) {
            val driveName = "$dateIso-$name"
            if (tree.findFile(driveName) != null) continue
            val file = photoStore.fullFile(dateIso, name)
            // Missing locally means an earlier run already backed it up and
            // dropped the full copy - nothing left to upload for it.
            if (!file.exists()) continue
            upsert(context, tree, driveName, "image/jpeg", file.readBytes())
            uploaded++
        }
        return uploaded
    }

    /** Drop local full photos only after every enabled backup folder has them. */
    private fun dropPhotosIfAllTargetsHaveThem(prefs: AppPrefs, context: Context, dateIso: String, photos: List<String>) {
        if (photos.isEmpty()) return
        val targets = enabledTargets(prefs)
        if (targets.isEmpty()) return
        val ready = targets.all { target ->
            val uri = treeUri(prefs, target) ?: return@all false
            val tree = DocumentFile.fromTreeUri(context, Uri.parse(uri)) ?: return@all false
            photos.all { tree.findFile("$dateIso-$it") != null }
        }
        if (ready) PhotoStore(context).dropFullCopiesAfterBackup(dateIso, photos)
    }

    /**
     * Scans the backup folder for `.gpx` day files and builds restore
     * candidates (current vs incoming) for a per-day review UI.
     */
    fun scanRestoreCandidates(
        context: Context,
        onDone: (List<DayRestore.Candidate>?, String?) -> Unit,
    ) {
        val app = context.applicationContext
        val prefs = AppPrefs(app)
        if (!running.compareAndSet(false, true)) {
            main.post { onDone(null, "busy") }
            return
        }
        io.execute {
            val outcome = runCatching { scanCandidatesLocked(app, prefs) }
            running.set(false)
            main.post {
                outcome.fold(
                    onSuccess = { onDone(it, null) },
                    onFailure = { e ->
                        Log.w(TAG, "scan restore failed", e)
                        onDone(null, e.message ?: "error")
                    },
                )
            }
        }
    }

    /**
     * Writes approved days and restores matching photos from the Drive folder.
     */
    fun applyRestore(
        context: Context,
        approved: List<DayRecord>,
        onDone: (RestoreResult) -> Unit,
    ) {
        val app = context.applicationContext
        val prefs = AppPrefs(app)
        if (!running.compareAndSet(false, true)) {
            main.post { onDone(RestoreResult(false, message = "busy")) }
            return
        }
        io.execute {
            val result = runCatching {
                val count = DayRestore.apply(app, approved)
                restorePhotosForDates(app, prefs, approved.map { it.date }.toSet())
                RestoreResult(true, restored = count)
            }.getOrElse { e ->
                Log.w(TAG, "apply restore failed", e)
                RestoreResult(false, message = e.message ?: "error")
            }
            running.set(false)
            main.post { onDone(result) }
        }
    }

    private fun scanCandidatesLocked(context: Context, prefs: AppPrefs): List<DayRestore.Candidate> {
        val store = DayStore(context)
        val byDate = linkedMapOf<String, DayRestore.Candidate>()
        var sawFolder = false
        for (target in Target.entries) {
            val uriStr = treeUri(prefs, target) ?: continue
            val tree = DocumentFile.fromTreeUri(context, Uri.parse(uriStr)) ?: continue
            if (!tree.canRead()) continue
            sawFolder = true
            val gpxFiles = tree.listFiles()
                .filter { it.isFile && it.name?.endsWith(".gpx", ignoreCase = true) == true }
            for (doc in gpxFiles) {
                val name = doc.name ?: continue
                val preferred = DayRestore.dateIsoFromFileName(name)
                val raw = context.contentResolver.openInputStream(doc.uri)
                    ?.use { String(it.readBytes(), Charsets.UTF_8) }
                    ?: continue
                val candidate = DayRestore.candidateFromGpxText(store, preferred, raw) ?: continue
                if (candidate.dateIso !in byDate) byDate[candidate.dateIso] = candidate
            }
        }
        if (!sawFolder) error("no_folder")
        return byDate.values.sortedBy { it.dateIso }
    }

    private fun restorePhotosForDates(context: Context, prefs: AppPrefs, dates: Set<String>) {
        if (dates.isEmpty()) return
        val daysDir = File(context.filesDir, "days").also { it.mkdirs() }
        for (target in Target.entries) {
            val uriStr = treeUri(prefs, target) ?: continue
            val tree = DocumentFile.fromTreeUri(context, Uri.parse(uriStr)) ?: continue
            restorePhotos(context, tree.listFiles().toList(), daysDir, dates)
        }
    }

    private val photoBackupNamePattern = Regex("""^(\d{4}-\d{2}-\d{2})-(.+\.jpe?g)$""", RegexOption.IGNORE_CASE)

    /**
     * Copies back every `<date>-<file>.jpg` the Drive folder holds (see
     * [backupPhotosForDay]) and folds each into its day's JSON `photos`
     * list. A day whose photos restore but whose GPX didn't (or doesn't
     * exist, e.g. a photo-only day) still gets a JSON file created here.
     */
    private fun restorePhotos(
        context: Context,
        docs: List<DocumentFile>,
        daysDir: File,
        onlyDates: Set<String>? = null,
    ) {
        val photoStore = PhotoStore(context)
        val store = DayStore(context)
        val byDate = HashMap<String, MutableList<String>>()
        for (doc in docs) {
            if (!doc.isFile) continue
            val docName = doc.name ?: continue
            val match = photoBackupNamePattern.matchEntire(docName) ?: continue
            val (dateIso, photoName) = match.destructured
            if (onlyDates != null && dateIso !in onlyDates) continue
            val bytes = context.contentResolver.openInputStream(doc.uri)?.use { it.readBytes() }
                ?: continue
            photoStore.fullFile(dateIso, photoName).writeBytes(bytes)
            photoStore.ensureThumbnail(dateIso, photoName)
            byDate.getOrPut(dateIso) { mutableListOf() }.add(photoName)
        }
        byDate.forEach { (dateIso, names) ->
            val existing = store.load(dateIso) ?: DayRecord.empty(dateIso, dateIso)
            store.setPhotos(
                dateIso,
                (existing.photos + names).distinct().take(PhotoStore.MAX_PHOTOS_PER_DAY),
            )
            // daysDir kept for API symmetry with callers that ensure it exists.
            daysDir.mkdirs()
        }
    }

    private fun upsert(
        context: Context,
        tree: DocumentFile,
        fileName: String,
        mime: String,
        bytes: ByteArray,
    ) {
        tree.findFile(fileName)?.delete()
        val displayName = fileName.substringBeforeLast('.', fileName)
        val created = tree.createFile(mime, displayName)
            ?: error("createFile failed: $fileName")
        // Some providers append the extension; rename not available — write bytes.
        val target = tree.findFile(fileName) ?: created
        context.contentResolver.openOutputStream(target.uri, "w")?.use { out ->
            out.write(bytes)
            out.flush()
        } ?: error("openOutputStream failed: $fileName")
    }
}
