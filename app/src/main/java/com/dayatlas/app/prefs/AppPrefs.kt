package com.dayatlas.app.prefs

import android.content.Context
import android.content.SharedPreferences
import com.dayatlas.app.AppLocale

class AppPrefs(context: Context) {
    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // Defaults to on: automatic all-day recording with no manual Start/Stop
    // step is the experience we want out of the box, not something a user
    // has to find in Settings first.
    var dailyMode: Boolean
        get() = prefs.getBoolean(DAILY_MODE, true)
        set(value) = prefs.edit().putBoolean(DAILY_MODE, value).apply()

    var trackingEnabled: Boolean
        get() = prefs.getBoolean(TRACKING, false)
        set(value) = prefs.edit().putBoolean(TRACKING, value).apply()

    /**
     * Sampling period in seconds: 30 / 60 / 180 / 300.
     * Migrates the old `interval_minutes` (3/4/5) key on first read.
     */
    var intervalSeconds: Int
        get() = DEFAULT_INTERVAL_SECONDS
        set(_) {
            prefs.edit()
                .putInt(INTERVAL_SECONDS, DEFAULT_INTERVAL_SECONDS)
                .remove(INTERVAL_MINUTES_LEGACY)
                .apply()
        }

    /** @deprecated Use [intervalSeconds]; kept for call-site clarity in ms math. */
    val intervalMillis: Long
        get() = intervalSeconds * 1_000L

    /**
     * Alarm delay currently in force. Starts at [intervalSeconds] and may
     * coarsen while sitting still; never finer than the user-configured base.
     */
    var effectiveIntervalSeconds: Int
        get() = DEFAULT_INTERVAL_SECONDS
        set(value) {
            val base = intervalSeconds
            val clamped =
                if (value in ALLOWED_INTERVAL_SECONDS) value else base
            val coarseCap = base.coerceAtLeast(300)
            prefs.edit()
                .putInt(
                    EFFECTIVE_INTERVAL_SECONDS,
                    clamped.coerceAtLeast(base).coerceAtMost(coarseCap),
                )
                .apply()
        }

    val effectiveIntervalMillis: Long
        get() = effectiveIntervalSeconds * 1_000L

    var stationaryStreak: Int
        get() = prefs.getInt(STATIONARY_STREAK, 0).coerceAtLeast(0)
        set(value) = prefs.edit().putInt(STATIONARY_STREAK, value.coerceAtLeast(0)).apply()

    var movingStreak: Int
        get() = prefs.getInt(MOVING_STREAK, 0).coerceAtLeast(0)
        set(value) = prefs.edit().putInt(MOVING_STREAK, value.coerceAtLeast(0)).apply()

    var lastSampleLat: Double?
        get() =
            if (prefs.contains(LAST_SAMPLE_LAT)) {
                Double.fromBits(prefs.getLong(LAST_SAMPLE_LAT, 0L))
            } else {
                null
            }
        set(value) {
            if (value == null) {
                prefs.edit().remove(LAST_SAMPLE_LAT).apply()
            } else {
                prefs.edit().putLong(LAST_SAMPLE_LAT, value.toRawBits()).apply()
            }
        }

    var wakeArmed: Boolean
        get() = prefs.getBoolean(WAKE_ARMED, false)
        set(value) = prefs.edit().putBoolean(WAKE_ARMED, value).apply()

    var wakeLat: Double?
        get() =
            if (prefs.contains(WAKE_LAT)) Double.fromBits(prefs.getLong(WAKE_LAT, 0L)) else null
        set(value) {
            if (value == null) prefs.edit().remove(WAKE_LAT).apply()
            else prefs.edit().putLong(WAKE_LAT, value.toRawBits()).apply()
        }

    var wakeLon: Double?
        get() =
            if (prefs.contains(WAKE_LON)) Double.fromBits(prefs.getLong(WAKE_LON, 0L)) else null
        set(value) {
            if (value == null) prefs.edit().remove(WAKE_LON).apply()
            else prefs.edit().putLong(WAKE_LON, value.toRawBits()).apply()
        }

    var lastSampleLon: Double?
        get() =
            if (prefs.contains(LAST_SAMPLE_LON)) {
                Double.fromBits(prefs.getLong(LAST_SAMPLE_LON, 0L))
            } else {
                null
            }
        set(value) {
            if (value == null) {
                prefs.edit().remove(LAST_SAMPLE_LON).apply()
            } else {
                prefs.edit().putLong(LAST_SAMPLE_LON, value.toRawBits()).apply()
            }
        }

    /**
     * Wall-clock epoch millis of the last background/foreground GPS sample
     * attempt ([com.dayatlas.app.location.SampleService] start). 0 = never.
     * Lets Settings show whether daily mode woke without opening the UI.
     */
    var lastSampleAttemptMillis: Long
        get() = prefs.getLong(LAST_SAMPLE_ATTEMPT, 0L)
        set(value) = prefs.edit().putLong(LAST_SAMPLE_ATTEMPT, value).apply()

    /**
     * Wall-clock epoch millis of the last successful write to a day file
     * from a sample tick. 0 = never wrote.
     */
    var lastSampleSuccessMillis: Long
        get() = prefs.getLong(LAST_SAMPLE_SUCCESS, 0L)
        set(value) = prefs.edit().putLong(LAST_SAMPLE_SUCCESS, value).apply()

    /** Day ISO (`yyyy-MM-dd`) of [lastSampleSuccessMillis], if any. */
    var lastSampleSuccessDay: String?
        get() = prefs.getString(LAST_SAMPLE_SUCCESS_DAY, null)
        set(value) = prefs.edit().putString(LAST_SAMPLE_SUCCESS_DAY, value).apply()

    /** Clear adaptive backoff (e.g. settings interval change or tracking start). */
    fun resetStationaryBackoff() {
        prefs.edit()
            .putInt(EFFECTIVE_INTERVAL_SECONDS, intervalSeconds)
            .putInt(STATIONARY_STREAK, 0)
            .putInt(MOVING_STREAK, 0)
            .remove(LAST_SAMPLE_LAT)
            .remove(LAST_SAMPLE_LON)
            .apply()
    }

    /** versionName of the build whose "what's new" dialog has already been shown. */
    var lastSeenBuildNoteVersion: String?
        get() = prefs.getString(LAST_SEEN_BUILD_NOTE, null)
        set(value) = prefs.edit().putString(LAST_SEEN_BUILD_NOTE, value).apply()

    /** epoch millis of the last background update check. */
    var lastUpdateCheckMillis: Long
        get() = prefs.getLong(LAST_UPDATE_CHECK, 0L)
        set(value) = prefs.edit().putLong(LAST_UPDATE_CHECK, value).apply()

    /** Local calendar day (yyyy-MM-dd) of the last silent update check. */
    var lastUpdateCheckDay: String?
        get() = prefs.getString(LAST_UPDATE_CHECK_DAY, null)
        set(value) = prefs.edit().putString(LAST_UPDATE_CHECK_DAY, value).apply()

    /** DownloadManager id for an in-flight update APK, or -1 when none / finished. */
    var pendingUpdateDownloadId: Long
        get() = prefs.getLong(PENDING_UPDATE_DOWNLOAD_ID, -1L)
        set(value) = prefs.edit().putLong(PENDING_UPDATE_DOWNLOAD_ID, value).apply()

    /** version label (e.g. "v0.6.6") for the pending update APK. */
    var pendingUpdateVersion: String?
        get() = prefs.getString(PENDING_UPDATE_VERSION, null)
        set(value) = prefs.edit().putString(PENDING_UPDATE_VERSION, value).apply()

    /** Whether the pending download was started without UI prompts. */
    var pendingUpdateSilent: Boolean
        get() = prefs.getBoolean(PENDING_UPDATE_SILENT, true)
        set(value) = prefs.edit().putBoolean(PENDING_UPDATE_SILENT, value).apply()

    fun clearPendingUpdate() {
        prefs.edit()
            .remove(PENDING_UPDATE_DOWNLOAD_ID)
            .remove(PENDING_UPDATE_VERSION)
            .remove(PENDING_UPDATE_SILENT)
            .apply()
    }

    /** Daily folder backup (SAF / Google Drive picker) master switch. */
    var driveBackupEnabled: Boolean
        get() = prefs.getBoolean(DRIVE_BACKUP_ENABLED, false)
        set(value) = prefs.edit().putBoolean(DRIVE_BACKUP_ENABLED, value).apply()

    /** content:// tree URI from ACTION_OPEN_DOCUMENT_TREE. */
    var driveTreeUri: String?
        get() = prefs.getString(DRIVE_TREE_URI, null)
        set(value) = prefs.edit().putString(DRIVE_TREE_URI, value).apply()

    /** Local calendar day (yyyy-MM-dd) of the last successful auto/manual backup run. */
    var lastDriveBackupDay: String?
        get() = prefs.getString(LAST_DRIVE_BACKUP_DAY, null)
        set(value) = prefs.edit().putString(LAST_DRIVE_BACKUP_DAY, value).apply()

    /** True once a full (all local day files) Drive backup has completed at least
     * once - after that, the daily auto-run only needs to touch today's file. */
    var driveInitialBackupDone: Boolean
        get() = prefs.getBoolean(DRIVE_INITIAL_BACKUP_DONE, false)
        set(value) = prefs.edit().putBoolean(DRIVE_INITIAL_BACKUP_DONE, value).apply()

    var icloudBackupEnabled: Boolean
        get() = prefs.getBoolean(ICLOUD_BACKUP_ENABLED, false)
        set(value) = prefs.edit().putBoolean(ICLOUD_BACKUP_ENABLED, value).apply()

    var icloudTreeUri: String?
        get() = prefs.getString(ICLOUD_TREE_URI, null)
        set(value) = prefs.edit().putString(ICLOUD_TREE_URI, value).apply()

    var lastICloudBackupDay: String?
        get() = prefs.getString(LAST_ICLOUD_BACKUP_DAY, null)
        set(value) = prefs.edit().putString(LAST_ICLOUD_BACKUP_DAY, value).apply()

    var icloudInitialBackupDone: Boolean
        get() = prefs.getBoolean(ICLOUD_INITIAL_BACKUP_DONE, false)
        set(value) = prefs.edit().putBoolean(ICLOUD_INITIAL_BACKUP_DONE, value).apply()

    /** Comma-joined [com.dayatlas.app.route.DayStatKind] keys, drag-reorder order. */
    var dayStatsOrderRaw: String?
        get() = prefs.getString(DAY_STATS_ORDER, null)
        set(value) = prefs.edit().putString(DAY_STATS_ORDER, value).apply()

    /** [com.dayatlas.app.route.DayStatKind] keys hidden from the day-stats row. */
    var dayStatsHidden: Set<String>
        get() = prefs.getStringSet(DAY_STATS_HIDDEN, emptySet()).orEmpty()
        set(value) = prefs.edit().putStringSet(DAY_STATS_HIDDEN, value).apply()

    /**
     * App UI language: empty = follow system; otherwise `tr` / `en` / `de`.
     * Applied via [com.dayatlas.app.AppLocale].
     */
    var appLanguage: String
        get() = AppLocale.normalize(prefs.getString(APP_LANGUAGE, AppLocale.SYSTEM))
        set(value) = prefs.edit().putString(APP_LANGUAGE, AppLocale.normalize(value)).apply()

    /**
     * Cached result of the last Play Billing entitlement check for the
     * [com.dayatlas.app.billing.SubscriptionManager] paywall (Play build
     * only). Lets the app open straight to the normal UI without waiting on
     * a Play Store round trip on every launch; the real check still runs in
     * the background and updates this.
     */
    var subscriptionActive: Boolean
        get() = prefs.getBoolean(SUBSCRIPTION_ACTIVE, false)
        set(value) = prefs.edit().putBoolean(SUBSCRIPTION_ACTIVE, value).apply()

    /** epoch millis of the last successful (non-error) entitlement check. */
    var subscriptionLastVerifiedMillis: Long
        get() = prefs.getLong(SUBSCRIPTION_LAST_VERIFIED, 0L)
        set(value) = prefs.edit().putLong(SUBSCRIPTION_LAST_VERIFIED, value).apply()

    /**
     * epoch millis until which [com.dayatlas.app.billing.PromoCode]'s local,
     * Play-Billing-independent unlock is active (0 / past = none).
     */
    var promoUnlockExpiresAtMillis: Long
        get() = prefs.getLong(PROMO_UNLOCK_EXPIRES_AT, 0L)
        set(value) = prefs.edit().putLong(PROMO_UNLOCK_EXPIRES_AT, value).apply()

    /**
     * When true, the day map draws markers for places stayed ≥15 minutes
     * ([com.dayatlas.app.data.DwellStops]). On by default.
     */
    var showDwellStops: Boolean
        get() = prefs.getBoolean(SHOW_DWELL_STOPS, true)
        set(value) = prefs.edit().putBoolean(SHOW_DWELL_STOPS, value).apply()

    /**
     * Anonymous local install id for usage pings — never uploaded; only used
     * so we know this device already counted itself once.
     */
    var installId: String?
        get() = prefs.getString(INSTALL_ID, null)
        set(value) = prefs.edit().putString(INSTALL_ID, value).apply()

    /** True after the one-time "installs" counter hit succeeded. */
    var usageInstallCounted: Boolean
        get() = prefs.getBoolean(USAGE_INSTALL_COUNTED, false)
        set(value) = prefs.edit().putBoolean(USAGE_INSTALL_COUNTED, value).apply()

    /** Local day (yyyy-MM-dd) of the last successful daily-active ping. */
    var lastUsagePingDay: String?
        get() = prefs.getString(LAST_USAGE_PING_DAY, null)
        set(value) = prefs.edit().putString(LAST_USAGE_PING_DAY, value).apply()

    /**
     * Owner-only: when true, Settings shows anonymous usage counts.
     * Unlocked via [com.dayatlas.app.usage.OwnerStatsGate], not Google login.
     */
    var ownerStatsUnlocked: Boolean
        get() = prefs.getBoolean(OWNER_STATS_UNLOCKED, false)
        set(value) = prefs.edit().putBoolean(OWNER_STATS_UNLOCKED, value).apply()

    companion object {
        /** Fixed recording interval. Motion does not change it. */
        const val DEFAULT_INTERVAL_SECONDS = 60
        val ALLOWED_INTERVAL_SECONDS = intArrayOf(60)

        private const val PREFS = "dayatlas_prefs"
        private const val DAILY_MODE = "daily_mode"
        private const val TRACKING = "tracking_enabled"
        private const val INTERVAL_SECONDS = "interval_seconds"
        private const val INTERVAL_MINUTES_LEGACY = "interval_minutes"
        private const val EFFECTIVE_INTERVAL_SECONDS = "effective_interval_seconds"
        private const val STATIONARY_STREAK = "stationary_streak"
        private const val MOVING_STREAK = "moving_streak"
        private const val LAST_SAMPLE_LAT = "last_sample_lat_bits"
        private const val LAST_SAMPLE_LON = "last_sample_lon_bits"
        private const val WAKE_ARMED = "wake_region_armed"
        private const val WAKE_LAT = "wake_region_lat_bits"
        private const val WAKE_LON = "wake_region_lon_bits"
        private const val LAST_SAMPLE_ATTEMPT = "last_sample_attempt_millis"
        private const val LAST_SAMPLE_SUCCESS = "last_sample_success_millis"
        private const val LAST_SAMPLE_SUCCESS_DAY = "last_sample_success_day"
        private const val LAST_SEEN_BUILD_NOTE = "last_seen_build_note_version"
        private const val LAST_UPDATE_CHECK = "last_update_check_millis"
        private const val LAST_UPDATE_CHECK_DAY = "last_update_check_day"
        private const val PENDING_UPDATE_DOWNLOAD_ID = "pending_update_download_id"
        private const val PENDING_UPDATE_VERSION = "pending_update_version"
        private const val PENDING_UPDATE_SILENT = "pending_update_silent"
        private const val DRIVE_BACKUP_ENABLED = "drive_backup_enabled"
        private const val DRIVE_TREE_URI = "drive_tree_uri"
        private const val LAST_DRIVE_BACKUP_DAY = "last_drive_backup_day"
        private const val DRIVE_INITIAL_BACKUP_DONE = "drive_initial_backup_done"
        private const val ICLOUD_BACKUP_ENABLED = "icloud_backup_enabled"
        private const val ICLOUD_TREE_URI = "icloud_tree_uri"
        private const val LAST_ICLOUD_BACKUP_DAY = "last_icloud_backup_day"
        private const val ICLOUD_INITIAL_BACKUP_DONE = "icloud_initial_backup_done"
        private const val DAY_STATS_ORDER = "day_stats_order"
        private const val DAY_STATS_HIDDEN = "day_stats_hidden"
        private const val APP_LANGUAGE = "app_language"
        private const val SUBSCRIPTION_ACTIVE = "subscription_active"
        private const val SUBSCRIPTION_LAST_VERIFIED = "subscription_last_verified_millis"
        private const val PROMO_UNLOCK_EXPIRES_AT = "promo_unlock_expires_at_millis"
        private const val SHOW_DWELL_STOPS = "show_dwell_stops"
        private const val INSTALL_ID = "install_id"
        private const val USAGE_INSTALL_COUNTED = "usage_install_counted"
        private const val LAST_USAGE_PING_DAY = "last_usage_ping_day"
        private const val OWNER_STATS_UNLOCKED = "owner_stats_unlocked"
    }
}
