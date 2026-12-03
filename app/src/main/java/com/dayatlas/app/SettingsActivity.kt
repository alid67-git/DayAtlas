package com.dayatlas.app

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.View
import android.widget.ArrayAdapter
import android.widget.EditText
import android.widget.ProgressBar
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AlertDialog
import com.dayatlas.app.backup.DayRestore
import com.dayatlas.app.backup.DayRestoreReview
import com.dayatlas.app.backup.DriveFolderBackup
import com.dayatlas.app.boot.OemAutostart
import com.dayatlas.app.data.DayStore
import com.dayatlas.app.data.DayTitle
import com.dayatlas.app.databinding.ActivitySettingsBinding
import com.dayatlas.app.location.PermissionHelper
import com.dayatlas.app.location.TrackingController
import com.dayatlas.app.prefs.AppPrefs
import com.dayatlas.app.update.UpdateChecker
import com.dayatlas.app.update.UpdateInfo
import com.dayatlas.app.update.UpdateInstaller
import com.dayatlas.app.usage.OwnerStatsGate
import com.dayatlas.app.usage.UsageReporter
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.concurrent.Executors

class SettingsActivity : DayAtlasActivity() {
    private lateinit var binding: ActivitySettingsBinding
    private lateinit var prefs: AppPrefs
    private var versionTapCount = 0
    private var versionTapResetAt = 0L
    private val restoreIo = Executors.newSingleThreadExecutor()
    private val restoreMain = Handler(Looper.getMainLooper())
    private var restoreProgress: AlertDialog? = null
    /** Update the user confirmed in Settings — resume download after install permission. */
    private var pendingUpdateInfo: UpdateInfo? = null

    companion object {
        private val SAMPLE_TIME_FMT = DateTimeFormatter.ofPattern("HH:mm")
    }

    private val requestUnknownSources = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult(),
    ) {
        if (isFinishing) return@registerForActivityResult
        if (!packageManager.canRequestPackageInstalls()) {
            Toast.makeText(this, R.string.update_install_permission_needed, Toast.LENGTH_LONG).show()
            pendingUpdateInfo = null
            return@registerForActivityResult
        }
        val info = pendingUpdateInfo
        pendingUpdateInfo = null
        if (info != null) {
            UpdateInstaller.download(this, info)
        } else {
            UpdateInstaller.resumePending(this, offerUi = true)
        }
    }

    private val pickDriveFolder = registerForActivityResult(
        ActivityResultContracts.OpenDocumentTree(),
    ) { uri: Uri? ->
        if (uri == null) return@registerForActivityResult
        RecentsHider.retainForExternalNavigation()
        DriveFolderBackup.takeFolder(this, prefs, uri)
        refreshDriveUi()
        if (prefs.driveBackupEnabled) {
            DriveFolderBackup.runNow(this) { result ->
                toastBackupResult(result)
            }
        }
    }

    private val pickGpxFiles = registerForActivityResult(
        ActivityResultContracts.OpenMultipleDocuments(),
    ) { uris: List<Uri> ->
        if (uris.isEmpty()) return@registerForActivityResult
        RecentsHider.retainForExternalNavigation()
        showRestoreProgress(R.string.restore_scanning)
        restoreIo.execute {
            val candidates = runCatching { DayRestore.candidatesFromUris(this, uris) }
                .getOrElse { emptyList() }
            restoreMain.post {
                if (isFinishing) return@post
                hideRestoreProgress()
                if (candidates.isEmpty()) {
                    Toast.makeText(this, R.string.drive_restore_none, Toast.LENGTH_SHORT).show()
                    return@post
                }
                DayRestoreReview.start(this, candidates) { approved ->
                    if (approved.isEmpty()) {
                        Toast.makeText(this, R.string.restore_none_chosen, Toast.LENGTH_SHORT).show()
                        return@start
                    }
                    showRestoreProgress(R.string.restore_applying)
                    restoreIo.execute {
                        val count = DayRestore.apply(this, approved)
                        restoreMain.post {
                            if (isFinishing) return@post
                            hideRestoreProgress()
                            Toast.makeText(
                                this,
                                getString(R.string.drive_restore_ok, count),
                                Toast.LENGTH_LONG,
                            ).show()
                        }
                    }
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivitySettingsBinding.inflate(layoutInflater)
        setContentView(binding.root)
        prefs = AppPrefs(this)

        binding.toolbar.setNavigationOnClickListener { finish() }

        binding.dailyMode.isChecked = prefs.dailyMode
        binding.dailyMode.setOnCheckedChangeListener { _, checked ->
            if (checked && !PermissionHelper.hasLocation(this)) {
                Toast.makeText(this, R.string.need_location, Toast.LENGTH_LONG).show()
            }
            TrackingController.setDailyMode(this, checked, prefs)
        }
        refreshSampleStatus()

        setupLanguageDropdown()
        setupIntervalDropdown()

        binding.showDwellStops.isChecked = prefs.showDwellStops
        binding.showDwellStops.setOnCheckedChangeListener { _, checked ->
            prefs.showDwellStops = checked
        }

        binding.locationSettings.setOnClickListener {
            startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.fromParts("package", packageName, null)
                },
            )
        }
        binding.batteryExemption.setOnClickListener {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            runCatching { startActivity(intent) }
                .onFailure {
                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                }
        }
        binding.batterySettings.setOnClickListener {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
        binding.alarmSettings.setOnClickListener {
            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:$packageName")
            }
            runCatching { startActivity(intent) }
        }

        binding.autostartSettings.visibility = if (OemAutostart.isKnownOem()) View.VISIBLE else View.GONE
        binding.autostartSettings.setOnClickListener {
            if (!OemAutostart.open(this)) {
                Toast.makeText(this, R.string.autostart_not_found, Toast.LENGTH_LONG).show()
            }
        }

        val today = DayTitle.iso(DayTitle.localToday())
        val dir = DayStore(this).daysDir().absolutePath
        binding.filesHint.text = getString(R.string.today_files) + "\n$dir\n$today.json / $today.gpx"

        binding.driveBackup.isChecked = prefs.driveBackupEnabled
        binding.driveBackup.setOnCheckedChangeListener { _, checked ->
            if (checked && !DriveFolderBackup.hasFolder(prefs)) {
                binding.driveBackup.isChecked = false
                prefs.driveBackupEnabled = false
                Toast.makeText(this, R.string.drive_need_folder, Toast.LENGTH_LONG).show()
                return@setOnCheckedChangeListener
            }
            prefs.driveBackupEnabled = checked
            if (checked) {
                DriveFolderBackup.runNow(this) { toastBackupResult(it) }
            }
        }
        binding.drivePickFolder.setOnClickListener {
            RecentsHider.retainForExternalNavigation()
            pickDriveFolder.launch(null)
        }
        binding.driveBackupNow.setOnClickListener {
            if (!DriveFolderBackup.hasFolder(prefs)) {
                Toast.makeText(this, R.string.drive_need_folder, Toast.LENGTH_LONG).show()
                return@setOnClickListener
            }
            Toast.makeText(this, R.string.drive_backup_now, Toast.LENGTH_SHORT).show()
            DriveFolderBackup.runNow(this) { toastBackupResult(it) }
        }
        binding.driveRestoreNow.setOnClickListener {
            if (!DriveFolderBackup.hasFolder(prefs)) {
                Toast.makeText(this, R.string.drive_need_folder, Toast.LENGTH_LONG).show()
                return@setOnClickListener
            }
            AlertDialog.Builder(this)
                .setTitle(R.string.drive_restore_confirm_title)
                .setMessage(R.string.drive_restore_confirm_message)
                .setPositiveButton(R.string.drive_restore_review) { _, _ ->
                    showRestoreProgress(R.string.restore_scanning)
                    DriveFolderBackup.scanRestoreCandidates(this) { candidates, error ->
                        if (isFinishing) return@scanRestoreCandidates
                        hideRestoreProgress()
                        when {
                            error == "busy" ->
                                Toast.makeText(this, R.string.drive_restore_busy, Toast.LENGTH_SHORT).show()
                            error != null ->
                                Toast.makeText(
                                    this,
                                    getString(R.string.drive_restore_failed, error),
                                    Toast.LENGTH_LONG,
                                ).show()
                            candidates.isNullOrEmpty() ->
                                Toast.makeText(this, R.string.drive_restore_none, Toast.LENGTH_SHORT).show()
                            else -> DayRestoreReview.start(this, candidates) { approved ->
                                if (approved.isEmpty()) {
                                    Toast.makeText(this, R.string.restore_none_chosen, Toast.LENGTH_SHORT).show()
                                    return@start
                                }
                                showRestoreProgress(R.string.restore_applying)
                                DriveFolderBackup.applyRestore(this, approved) { toastRestoreResult(it) }
                            }
                        }
                    }
                }
                .setNegativeButton(R.string.export_cancel, null)
                .show()
        }
        binding.restoreGpxFiles.setOnClickListener {
            RecentsHider.retainForExternalNavigation()
            pickGpxFiles.launch(arrayOf("application/gpx+xml", "application/octet-stream", "*/*"))
        }
        refreshDriveUi()

        binding.versionLabel.text = getString(R.string.current_version, BuildConfig.VERSION_NAME)
        // Usage pings still run for everyone; the numbers stay hidden unless
        // the owner unlocks them (version label ×7 + secret code).
        UsageReporter.maybePing(prefs)
        refreshOwnerUsageUi()
        binding.versionLabel.setOnClickListener { onVersionLabelTapped() }
        if (BuildConfig.SELF_UPDATE_ENABLED) {
            binding.checkUpdates.setOnClickListener {
                Toast.makeText(this, R.string.checking_for_updates, Toast.LENGTH_SHORT).show()
                UpdateChecker.check(BuildConfig.VERSION_NAME) { info ->
                    if (isFinishing) return@check
                    if (info == null) {
                        Toast.makeText(this, R.string.up_to_date, Toast.LENGTH_SHORT).show()
                    } else {
                        AlertDialog.Builder(this)
                            .setTitle(R.string.update_available_title)
                            .setMessage(getString(R.string.update_available_message, info.version))
                            .setPositiveButton(R.string.update_download) { _, _ ->
                                startUpdateDownload(info)
                            }
                            .setNegativeButton(R.string.update_later, null)
                            .show()
                    }
                }
            }
        } else {
            // Play build: updates come from the Play Store itself, not the
            // GitHub-release self-updater - hide the manual check button
            // rather than leave a control that would silently do nothing.
            binding.checkUpdates.visibility = View.GONE
        }
    }

    private fun setupLanguageDropdown() {
        val options = listOf(
            AppLocale.SYSTEM to getString(R.string.language_system),
            AppLocale.TR to getString(R.string.language_tr),
            AppLocale.EN to getString(R.string.language_en),
            AppLocale.DE to getString(R.string.language_de),
            AppLocale.ZH to getString(R.string.language_zh),
            AppLocale.HI to getString(R.string.language_hi),
            AppLocale.ES to getString(R.string.language_es),
            AppLocale.FR to getString(R.string.language_fr),
            AppLocale.AR to getString(R.string.language_ar),
        )
        val labels = options.map { it.second }
        val adapter = ArrayAdapter(this, android.R.layout.simple_list_item_1, labels)
        binding.languageDropdown.setAdapter(adapter)
        val current = options.firstOrNull { it.first == prefs.appLanguage } ?: options.first()
        binding.languageDropdown.setText(current.second, false)
        binding.languageDropdown.setOnItemClickListener { _, _, position, _ ->
            val tag = options[position].first
            if (tag == prefs.appLanguage) return@setOnItemClickListener
            prefs.appLanguage = tag
            AppLocale.apply(tag)
            // Recreate so every string/label refreshes in the new locale.
            recreate()
        }
    }

    private fun setupIntervalDropdown() {
        val options = listOf(
            10 to getString(R.string.interval_10s),
            20 to getString(R.string.interval_20s),
            30 to getString(R.string.interval_30s),
            60 to getString(R.string.interval_1),
            180 to getString(R.string.interval_3),
            300 to getString(R.string.interval_5),
        )
        val labels = options.map { it.second }
        val adapter = ArrayAdapter(this, android.R.layout.simple_list_item_1, labels)
        binding.intervalDropdown.setAdapter(adapter)
        val seconds = prefs.intervalSeconds.let { sec ->
            if (sec in options.map { it.first }) sec else AppPrefs.DEFAULT_INTERVAL_SECONDS
        }
        val current = options.first { it.first == seconds }
        binding.intervalDropdown.setText(current.second, false)
        binding.gpsRateLabel.text = getString(R.string.gps_check_rate, current.second)
        binding.intervalDropdown.setOnItemClickListener { _, _, position, _ ->
            val chosen = options[position].first
            prefs.intervalSeconds = chosen
            prefs.resetStationaryBackoff()
            if (prefs.trackingEnabled || prefs.dailyMode) {
                TrackingController.start(this, prefs, sampleSoon = false)
            }
            binding.gpsRateLabel.text =
                getString(R.string.gps_check_rate, options[position].second)
        }
    }

    private fun refreshOwnerUsageUi() {
        if (!OwnerStatsGate.isUnlocked(this)) {
            binding.usageStatsBlock.visibility = View.GONE
            return
        }
        binding.usageStatsBlock.visibility = View.VISIBLE
        binding.usageStatsLabel.text = getString(R.string.settings_usage_loading)
        UsageReporter.fetchStats { stats ->
            if (isFinishing) return@fetchStats
            val installs = stats.installs?.toString() ?: getString(R.string.em_dash)
            val active = stats.activeToday?.toString() ?: getString(R.string.em_dash)
            binding.usageStatsLabel.text = getString(R.string.settings_usage_stats, installs, active)
        }
    }

    private fun onVersionLabelTapped() {
        val now = System.currentTimeMillis()
        if (now > versionTapResetAt) versionTapCount = 0
        versionTapResetAt = now + 2_500L
        versionTapCount++
        if (versionTapCount < 7) return
        versionTapCount = 0
        if (OwnerStatsGate.isUnlocked(this)) {
            AlertDialog.Builder(this)
                .setTitle(R.string.owner_stats_title)
                .setMessage(R.string.owner_stats_already_unlocked)
                .setPositiveButton(R.string.ok, null)
                .setNeutralButton(R.string.owner_stats_lock) { _, _ ->
                    OwnerStatsGate.lock(this)
                    refreshOwnerUsageUi()
                }
                .show()
            return
        }
        val input = EditText(this).apply {
            hint = getString(R.string.owner_stats_code_hint)
            setSingleLine()
        }
        AlertDialog.Builder(this)
            .setTitle(R.string.owner_stats_title)
            .setMessage(R.string.owner_stats_prompt)
            .setView(input)
            .setPositiveButton(R.string.ok) { _, _ ->
                if (OwnerStatsGate.unlock(this, input.text?.toString().orEmpty())) {
                    Toast.makeText(this, R.string.owner_stats_unlocked, Toast.LENGTH_SHORT).show()
                    refreshOwnerUsageUi()
                } else {
                    Toast.makeText(this, R.string.owner_stats_invalid, Toast.LENGTH_SHORT).show()
                }
            }
            .setNegativeButton(R.string.export_cancel, null)
            .show()
    }

    override fun onResume() {
        super.onResume()
        if (::prefs.isInitialized) {
            refreshSampleStatus()
        }
        // After “Install unknown apps” / DownloadManager finish, re-offer install.
        // MainActivity already does this; Settings was the gap (user taps update here).
        if (BuildConfig.SELF_UPDATE_ENABLED) {
            UpdateInstaller.resumePending(this, offerUi = true)
        }
    }

    /**
     * Ask for install permission first when missing, then download. Returning
     * from the system settings screen resumes via [requestUnknownSources].
     */
    private fun startUpdateDownload(info: UpdateInfo) {
        UpdateInstaller.resetInstallOfferLatch()
        if (!packageManager.canRequestPackageInstalls()) {
            pendingUpdateInfo = info
            Toast.makeText(this, R.string.update_install_permission_needed, Toast.LENGTH_LONG).show()
            RecentsHider.retainForExternalNavigation()
            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                data = Uri.parse("package:$packageName")
            }
            requestUnknownSources.launch(intent)
            return
        }
        UpdateInstaller.download(this, info)
    }

    private fun refreshSampleStatus() {
        val attempt = prefs.lastSampleAttemptMillis
        val success = prefs.lastSampleSuccessMillis
        val day = prefs.lastSampleSuccessDay
        if (attempt <= 0L && success <= 0L) {
            binding.sampleStatus.text = getString(R.string.sample_status_none)
            return
        }
        val attemptText = if (attempt > 0L) {
            getString(R.string.sample_status_attempt, formatSampleStamp(attempt))
        } else {
            getString(R.string.sample_status_attempt_never)
        }
        val successText = when {
            success <= 0L -> getString(R.string.sample_status_success_never)
            !day.isNullOrBlank() -> getString(
                R.string.sample_status_success_day,
                formatSampleStamp(success),
                day,
            )
            else -> getString(R.string.sample_status_success, formatSampleStamp(success))
        }
        binding.sampleStatus.text = "$attemptText\n$successText"
    }

    private fun formatSampleStamp(epochMillis: Long): String {
        val zoned = Instant.ofEpochMilli(epochMillis).atZone(ZoneId.systemDefault())
        val date = zoned.toLocalDate()
        val time = zoned.toLocalTime().format(SAMPLE_TIME_FMT)
        return "${DayTitle.formatShort(date)} $time"
    }

    private fun refreshDriveUi() {
        val name = DriveFolderBackup.folderSummary(this, prefs)
        binding.driveFolderLabel.text = if (name == null) {
            getString(R.string.drive_folder_none)
        } else {
            getString(R.string.drive_folder_selected, name)
        }
        val last = prefs.lastDriveBackupDay
        if (last != null) {
            binding.driveFolderLabel.append("\n" + getString(R.string.drive_last_backup, last))
        }
    }

    private fun toastBackupResult(result: DriveFolderBackup.Result) {
        when {
            result.message == "busy" ->
                Toast.makeText(this, R.string.drive_backup_busy, Toast.LENGTH_SHORT).show()
            result.ok -> {
                Toast.makeText(
                    this,
                    getString(R.string.drive_backup_ok, result.uploaded),
                    Toast.LENGTH_SHORT,
                ).show()
                refreshDriveUi()
            }
            else ->
                Toast.makeText(
                    this,
                    getString(R.string.drive_backup_failed, result.message ?: "error"),
                    Toast.LENGTH_LONG,
                ).show()
        }
    }

    private fun toastRestoreResult(result: DriveFolderBackup.RestoreResult) {
        hideRestoreProgress()
        when {
            result.message == "busy" ->
                Toast.makeText(this, R.string.drive_restore_busy, Toast.LENGTH_SHORT).show()
            result.ok && result.restored == 0 ->
                Toast.makeText(this, R.string.drive_restore_none, Toast.LENGTH_SHORT).show()
            result.ok ->
                Toast.makeText(
                    this,
                    getString(R.string.drive_restore_ok, result.restored),
                    Toast.LENGTH_LONG,
                ).show()
            else ->
                Toast.makeText(
                    this,
                    getString(R.string.drive_restore_failed, result.message ?: "error"),
                    Toast.LENGTH_LONG,
                ).show()
        }
    }

    /**
     * Non-cancelable spinner so GPX / Drive restore does not look frozen
     * while background scan/apply runs (short Toasts disappear too fast).
     */
    private fun showRestoreProgress(messageRes: Int) {
        if (isFinishing) return
        hideRestoreProgress()
        val density = resources.displayMetrics.density
        val pad = (24 * density).toInt()
        val bar = ProgressBar(this).apply {
            isIndeterminate = true
            setPadding(pad, pad, pad, pad / 2)
        }
        restoreProgress = AlertDialog.Builder(this)
            .setTitle(messageRes)
            .setView(bar)
            .setCancelable(false)
            .create()
            .also { it.show() }
        setRestoreActionsEnabled(false)
    }

    private fun hideRestoreProgress() {
        restoreProgress?.dismiss()
        restoreProgress = null
        if (!isFinishing) setRestoreActionsEnabled(true)
    }

    private fun setRestoreActionsEnabled(enabled: Boolean) {
        binding.driveRestoreNow.isEnabled = enabled
        binding.restoreGpxFiles.isEnabled = enabled
    }

    override fun onDestroy() {
        hideRestoreProgress()
        super.onDestroy()
    }
}
