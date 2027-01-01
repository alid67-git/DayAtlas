import Foundation

/// Mirrors app/src/main/java/com/dayatlas/app/prefs/AppPrefs.kt.
final class AppPrefs {
    static let shared = AppPrefs()

    /// Recording interval is fixed. Motion no longer shortens or lengthens it.
    static let allowedIntervalSeconds = [60]
    static let defaultIntervalSeconds = 60

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let dailyMode = "daily_mode"
        static let tracking = "tracking_enabled"
        static let intervalSeconds = "interval_seconds"
        static let intervalLegacy = "interval_minutes"
        static let effectiveIntervalSeconds = "effective_interval_seconds"
        static let stationaryStreak = "stationary_streak"
        static let movingStreak = "moving_streak"
        static let lastSampleLat = "last_sample_lat"
        static let lastSampleLon = "last_sample_lon"
        static let lastSeenBuildNote = "last_seen_build_note_version"
        static let showDwellStops = "show_dwell_stops"
        static let appLanguage = "app_language"
        static let subscriptionActive = "subscription_active"
        static let paywallEnabled = "paywall_enabled"
        static let backupBookmark = "backup_folder_bookmark"
        static let backupEnabled = "drive_backup_enabled"
        static let lastBackupDay = "last_drive_backup_day"
        static let initialBackupDone = "drive_initial_backup_done"
        static let driveBookmark = "drive_folder_bookmark"
        static let driveEnabled = "google_drive_backup_enabled"
        static let icloudBookmark = "icloud_folder_bookmark"
        static let icloudEnabled = "icloud_backup_enabled"
        static let lastICloudBackupDay = "last_icloud_backup_day"
        static let icloudInitialBackupDone = "icloud_initial_backup_done"
        static let promoExpires = "promo_unlock_expires_at_millis"
    }

    /// Default on (Android AppPrefs.dailyMode) — first install starts daily recording.
    var dailyMode: Bool {
        get {
            if defaults.object(forKey: Keys.dailyMode) == nil { return true }
            return defaults.bool(forKey: Keys.dailyMode)
        }
        set { defaults.set(newValue, forKey: Keys.dailyMode) }
    }

    var trackingEnabled: Bool {
        get { defaults.bool(forKey: Keys.tracking) }
        set { defaults.set(newValue, forKey: Keys.tracking) }
    }

    var intervalSeconds: Int {
        get { Self.defaultIntervalSeconds }
        set { defaults.set(Self.defaultIntervalSeconds, forKey: Keys.intervalSeconds) }
    }

    /// Always the fixed 60 s recording interval.
    var effectiveIntervalSeconds: Int {
        get { Self.defaultIntervalSeconds }
        set { defaults.set(Self.defaultIntervalSeconds, forKey: Keys.effectiveIntervalSeconds) }
    }

    var stationaryStreak: Int {
        get { max(0, defaults.integer(forKey: Keys.stationaryStreak)) }
        set { defaults.set(max(0, newValue), forKey: Keys.stationaryStreak) }
    }

    var movingStreak: Int {
        get { max(0, defaults.integer(forKey: Keys.movingStreak)) }
        set { defaults.set(max(0, newValue), forKey: Keys.movingStreak) }
    }

    var lastSampleLat: Double? {
        get {
            guard defaults.object(forKey: Keys.lastSampleLat) != nil else { return nil }
            return defaults.double(forKey: Keys.lastSampleLat)
        }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Keys.lastSampleLat)
            } else {
                defaults.removeObject(forKey: Keys.lastSampleLat)
            }
        }
    }

    var lastSampleLon: Double? {
        get {
            guard defaults.object(forKey: Keys.lastSampleLon) != nil else { return nil }
            return defaults.double(forKey: Keys.lastSampleLon)
        }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Keys.lastSampleLon)
            } else {
                defaults.removeObject(forKey: Keys.lastSampleLon)
            }
        }
    }

    func resetStationaryBackoff() {
        let reset = StationaryBackoff.reset(userBaseSeconds: intervalSeconds)
        StationaryBackoff.write(self, reset)
    }

    var lastSeenBuildNoteVersion: String? {
        get { defaults.string(forKey: Keys.lastSeenBuildNote) }
        set { defaults.set(newValue, forKey: Keys.lastSeenBuildNote) }
    }

    var showDwellStops: Bool {
        get {
            if defaults.object(forKey: Keys.showDwellStops) == nil { return true }
            return defaults.bool(forKey: Keys.showDwellStops)
        }
        set { defaults.set(newValue, forKey: Keys.showDwellStops) }
    }

    /// Empty string = system language.
    var appLanguage: String {
        get { defaults.string(forKey: Keys.appLanguage) ?? "" }
        set { defaults.set(AppLocale.normalize(newValue), forKey: Keys.appLanguage) }
    }

    var subscriptionActive: Bool {
        get { defaults.bool(forKey: Keys.subscriptionActive) }
        set { defaults.set(newValue, forKey: Keys.subscriptionActive) }
    }

    var promoUnlockExpiresAtMillis: Int64 {
        get { Int64(defaults.double(forKey: Keys.promoExpires)) }
        set { defaults.set(Double(newValue), forKey: Keys.promoExpires) }
    }

    var promoUnlocked: Bool {
        promoUnlockExpiresAtMillis > Int64(Date().timeIntervalSince1970 * 1000)
    }

    var isEntitled: Bool { subscriptionActive || promoUnlocked }

    /// Sideload/TestFlight builds keep paywall off unless explicitly enabled.
    var paywallEnabled: Bool {
        get { defaults.bool(forKey: Keys.paywallEnabled) }
        set { defaults.set(newValue, forKey: Keys.paywallEnabled) }
    }

    var backupFolderBookmark: Data? {
        get { defaults.data(forKey: Keys.backupBookmark) }
        set { defaults.set(newValue, forKey: Keys.backupBookmark) }
    }

    var backupEnabled: Bool {
        get { defaults.bool(forKey: Keys.backupEnabled) }
        set { defaults.set(newValue, forKey: Keys.backupEnabled) }
    }

    var lastBackupDay: String? {
        get { defaults.string(forKey: Keys.lastBackupDay) }
        set { defaults.set(newValue, forKey: Keys.lastBackupDay) }
    }

    var initialBackupDone: Bool {
        get { defaults.bool(forKey: Keys.initialBackupDone) }
        set { defaults.set(newValue, forKey: Keys.initialBackupDone) }
    }

    var driveFolderBookmark: Data? {
        get { defaults.data(forKey: Keys.driveBookmark) }
        set { defaults.set(newValue, forKey: Keys.driveBookmark) }
    }

    var driveBackupEnabled: Bool {
        get { defaults.bool(forKey: Keys.driveEnabled) }
        set { defaults.set(newValue, forKey: Keys.driveEnabled) }
    }

    var icloudFolderBookmark: Data? {
        get { defaults.data(forKey: Keys.icloudBookmark) }
        set { defaults.set(newValue, forKey: Keys.icloudBookmark) }
    }

    var icloudBackupEnabled: Bool {
        get { defaults.bool(forKey: Keys.icloudEnabled) }
        set { defaults.set(newValue, forKey: Keys.icloudEnabled) }
    }

    var lastICloudBackupDay: String? {
        get { defaults.string(forKey: Keys.lastICloudBackupDay) }
        set { defaults.set(newValue, forKey: Keys.lastICloudBackupDay) }
    }

    var icloudInitialBackupDone: Bool {
        get { defaults.bool(forKey: Keys.icloudInitialBackupDone) }
        set { defaults.set(newValue, forKey: Keys.icloudInitialBackupDone) }
    }
}
