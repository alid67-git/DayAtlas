import CoreLocation
import Foundation
import UIKit

extension Notification.Name {
    static let dayAtlasPointSaved = Notification.Name("com.dayatlas.app.POINT_SAVED")
}

/// Region that wakes DayAtlas after the app is no longer running.
enum WakeRegion {
    static let identifier = "dayatlas.wake"
    /// Leave this circle and iOS can relaunch the app, including after a
    /// switcher close. Recenter only after a real move so the fence follows.
    static let radiusMeters: CLLocationDistance = 200
    static let recenterMeters: CLLocationDistance = 80

    static func shouldRecenter(
        monitoredCenter: CLLocationCoordinate2D?,
        next: CLLocationCoordinate2D,
    ) -> Bool {
        guard let monitoredCenter else { return true }
        let from = CLLocation(latitude: monitoredCenter.latitude, longitude: monitoredCenter.longitude)
        let to = CLLocation(latitude: next.latitude, longitude: next.longitude)
        return from.distance(from: to) >= recenterMeters
    }
}

/// Whether a Core Location fix is fresh enough to record.
enum LocationFixPolicy {
    /// Cached fixes older than this are ignored so yesterday's coordinate
    /// is not stored as today's first point.
    static let staleAfterSeconds: TimeInterval = 180
    /// A burst may stop early once accuracy is this good.
    static let burstGoodAccuracyM = 65.0
    /// On a silent location relaunch the cached fix can be older than a live
    /// stream sample. Yesterday's coordinate still stays out.
    static let relaunchStaleAfterSeconds: TimeInterval = 15 * 60

    static func isFresh(_ location: CLLocation, now: Date = Date()) -> Bool {
        now.timeIntervalSince(location.timestamp) <= staleAfterSeconds
    }

    static func isUsable(_ location: CLLocation) -> Bool {
        location.horizontalAccuracy >= 0
    }

    static func isAcceptableOnRelaunch(
        _ location: CLLocation,
        now: Date = Date(),
        calendar: Calendar = .current,
    ) -> Bool {
        guard isUsable(location) else { return false }
        let age = now.timeIntervalSince(location.timestamp)
        guard age >= -60, age <= relaunchStaleAfterSeconds else { return false }
        return calendar.isDate(location.timestamp, inSameDayAs: now)
    }
}

/// Timed GPS like Android. Save spacing follows the adaptive interval
/// (10 s while moving, coarsening up to the settings base / 5 min while
/// sitting). While that interval is short or medium, the GPS stream stays
/// on. At 3 min and 5 min the stream turns off and the next fix is taken
/// on the interval, or sooner if motion or a significant location change
/// arrives. Significant-location changes stay on as a wake backup.
///
/// If iOS stops the app, or the user closes it from the app switcher,
/// leaving the last recorded area relaunches DayAtlas in the background.
/// The screen stays closed, so the switcher does not show a card.
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()

    /// At or below this effective interval the ladder is in the moving tier.
    private static let activeTierCeilingSeconds = 30
    private static let foregroundStallSeconds: TimeInterval = 45
    /// Watchdog tick. Save spacing still follows the adaptive interval.
    private static let foregroundWatchSeconds: TimeInterval = 15

    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var isRecording = false
    @Published private(set) var tier: Tier = .idle
    @Published private(set) var statusHint = ""

    enum Tier: String {
        case idle
        case active
    }

    private let manager = CLLocationManager()
    private var foregroundTimer: Timer?
    private var idleSampleTimer: Timer?
    private var accuracyBurstActive = false
    private var accuracyBurstGeneration = 0
    private var bestBurstLocation: CLLocation?
    private var continuousActive = false
    private var foregroundSession = false
    private var lastAcceptedAt: Date?
    private var lastAcceptedCoord: CLLocationCoordinate2D?
    private var lastDeliveryAt: Date?
    private var updatesStartedAt: Date?
    private var lastErrorText: String?
    private var relaunchTask: UIBackgroundTaskIdentifier = .invalid
    private var relaunchSavePending = false
    private var mapFixHandler: ((CLLocationCoordinate2D?) -> Void)?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        manager.activityType = .other
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = false
        MotionActivityMonitor.shared.onSuspectedMotion = { [weak self] in
            self?.handleSuspectedMotion()
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification, object: nil,
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification, object: nil,
        )
        refreshStatusHint()
    }

    func requestWhenInUseAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    func requestAlwaysAuthorizationIfNeeded() {
        if manager.authorizationStatus == .authorizedWhenInUse {
            manager.requestAlwaysAuthorization()
        }
    }

    var hasAnyLocationPermission: Bool {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: return true
        default: return false
        }
    }

    var hasAlwaysPermission: Bool {
        manager.authorizationStatus == .authorizedAlways
    }

    /// Best coordinate for the map center button. Cached fixes are fine here;
    /// recording still applies its own freshness rules.
    func coordinateForMap() -> CLLocationCoordinate2D? {
        if let location = manager.location, LocationFixPolicy.isUsable(location) {
            return location.coordinate
        }
        return lastAcceptedCoord
    }

    /// Show the cached coordinate immediately, then ask for a fresh fix.
    func requestCoordinateForMap(_ handler: @escaping (CLLocationCoordinate2D?) -> Void) {
        handler(coordinateForMap())
        guard hasAnyLocationPermission else { return }
        mapFixHandler = handler
        manager.requestLocation()
    }

    func resume() {
        refreshStatusHint()
        requestFullAccuracyIfNeeded()
        guard AppPrefs.shared.trackingEnabled, hasAnyLocationPermission else {
            isRecording = false
            return
        }
        manager.allowsBackgroundLocationUpdates = true
        if hasAlwaysPermission {
            manager.startMonitoringSignificantLocationChanges()
            armWakeRegion()
        }
        MotionActivityMonitor.shared.start()
        isRecording = true
        applyTier(sample: true)
        RecordingLiveActivity.startOrUpdate()
    }

    /// iOS woke the app for a location event. Keep the process alive long
    /// enough to save that fix and restart the timed stream. No screen opens.
    func handleLocationRelaunch() {
        beginRelaunchTask()
        relaunchSavePending = true
        resume()
        if let cached = manager.location, LocationFixPolicy.isAcceptableOnRelaunch(cached) {
            acceptAndSave(cached, relaunch: true)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in
            self?.finishRelaunchTask()
        }
    }

    func pause() {
        stopAccuracyBurst(saveBest: false)
        stopContinuousUpdates()
        stopIdleSampleTimer()
        manager.stopMonitoringSignificantLocationChanges()
        stopWakeRegion()
        MotionActivityMonitor.shared.stop()
        stopForegroundTimer()
        isRecording = false
        tier = .idle
        RecordingLiveActivity.end()
        refreshStatusHint()
    }

    func sampleNow() {
        guard hasAnyLocationPermission else { return }
        if accuracyBurstActive { return }
        // Short GPS burst, then stopAccuracyBurst turns the chip off.
        startAccuracyBurst()
    }

    @objc private func appDidBecomeActive() {
        foregroundSession = true
        guard AppPrefs.shared.trackingEnabled else {
            refreshStatusHint()
            return
        }
        resume()
        sampleNow()
    }

    @objc private func appWillResignActive() {
        foregroundSession = false
        stopForegroundTimer()
        // Keep the Android-style timed stream running after Home.
        if AppPrefs.shared.trackingEnabled, hasAnyLocationPermission {
            applyTier(sample: false)
        }
    }

    private func handleSuspectedMotion() {
        // Interval stays 60 s. Motion does not open GPS early.
    }

    /// One short GPS burst, then GPS off until the next 60 s sample.
    func applyTier(sample: Bool) {
        guard AppPrefs.shared.trackingEnabled, hasAnyLocationPermission else { return }
        tier = .idle
        stopForegroundTimer()
        stopContinuousUpdates()
        startIdleSampleTimer(after: TimeInterval(AppPrefs.defaultIntervalSeconds))
        if sample {
            sampleNow()
        }
    }

    /// Android samples on a clock, including while sitting still. A distance
    /// filter or auto-pause would skip those checks on iOS.
    private func startTimedUpdates() {
        stopAccuracyBurst(saveBest: false)
        continuousActive = true
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        manager.activityType = .other
        manager.showsBackgroundLocationIndicator = false
        startUpdates()
    }

    private func startIdleSampleTimer(after seconds: TimeInterval) {
        stopIdleSampleTimer()
        idleSampleTimer = Timer.scheduledTimer(withTimeInterval: max(seconds, 1), repeats: false) { [weak self] _ in
            guard let self else { return }
            guard AppPrefs.shared.trackingEnabled else { return }
            self.sampleNow()
        }
    }

    private func stopIdleSampleTimer() {
        idleSampleTimer?.invalidate()
        idleSampleTimer = nil
    }

    private func startUpdates() {
        updatesStartedAt = Date()
        manager.startUpdatingLocation()
    }

    private func restartUpdates() {
        manager.stopUpdatingLocation()
        startUpdates()
    }

    private func stopContinuousUpdates() {
        continuousActive = false
        if !accuracyBurstActive {
            manager.stopUpdatingLocation()
        }
    }

    private func foregroundStreamStalled() -> Bool {
        guard let anchor = lastDeliveryAt ?? updatesStartedAt else { return true }
        return Date().timeIntervalSince(anchor) > Self.foregroundStallSeconds
    }

    private func startForegroundTimer() {
        stopForegroundTimer()
        // Short tick so a stalled foreground stream is restarted within
        // foregroundStallSeconds. Point spacing is still shouldAccept.
        foregroundTimer = Timer.scheduledTimer(withTimeInterval: Self.foregroundWatchSeconds, repeats: true) { [weak self] _ in
            self?.sampleNow()
        }
    }

    private func stopForegroundTimer() {
        foregroundTimer?.invalidate()
        foregroundTimer = nil
    }

    private func startAccuracyBurst() {
        guard !accuracyBurstActive else { return }
        // Active / foreground stream already has continuous updates.
        if continuousActive { return }
        accuracyBurstActive = true
        accuracyBurstGeneration += 1
        bestBurstLocation = nil
        let generation = accuracyBurstGeneration
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.showsBackgroundLocationIndicator = false
        startUpdates()
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            guard let self, self.accuracyBurstGeneration == generation else { return }
            self.stopAccuracyBurst(saveBest: true)
        }
    }

    private func stopAccuracyBurst(saveBest: Bool) {
        guard accuracyBurstActive else { return }
        let best = bestBurstLocation
        accuracyBurstActive = false
        accuracyBurstGeneration += 1
        bestBurstLocation = nil
        if !continuousActive {
            manager.stopUpdatingLocation()
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.showsBackgroundLocationIndicator = false
        }
        if saveBest, let best {
            acceptAndSave(best)
        }
    }

    private func shouldAccept(_ location: CLLocation) -> Bool {
        if location.horizontalAccuracy < 0 { return false }
        let minInterval = TimeInterval(AppPrefs.shared.effectiveIntervalSeconds)
        if let last = lastAcceptedAt, location.timestamp.timeIntervalSince(last) < minInterval {
            if let prev = lastAcceptedCoord {
                let moved = CLLocation(latitude: prev.latitude, longitude: prev.longitude)
                    .distance(from: location)
                if moved < Geo.samePlaceRadiusM { return false }
            } else {
                return false
            }
            if location.timestamp.timeIntervalSince(last) < minInterval / 2 { return false }
        }
        return true
    }

    private func acceptAndSave(_ location: CLLocation, relaunch: Bool = false) {
        let acceptable = relaunch
            ? LocationFixPolicy.isAcceptableOnRelaunch(location)
            : LocationFixPolicy.isFresh(location) && LocationFixPolicy.isUsable(location)
        guard acceptable else {
            rescheduleIdleSampleIfNeeded()
            return
        }
        lastErrorText = nil
        if shouldAccept(location) {
            save(location)
        } else {
            RecordingLiveActivity.startOrUpdate()
            rescheduleIdleSampleIfNeeded()
        }
        if relaunchSavePending {
            finishRelaunchTask()
        }
        refreshStatusHint()
    }

    private func beginRelaunchTask() {
        finishRelaunchTask()
        relaunchSavePending = true
        relaunchTask = UIApplication.shared.beginBackgroundTask(withName: "DayAtlas.relaunch") { [weak self] in
            self?.finishRelaunchTask()
        }
    }

    private func finishRelaunchTask() {
        relaunchSavePending = false
        guard relaunchTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(relaunchTask)
        relaunchTask = .invalid
    }

    private func save(_ location: CLLocation) {
        lastAcceptedAt = location.timestamp
        lastAcceptedCoord = location.coordinate
        let taskId = UIApplication.shared.beginBackgroundTask(withName: "DayAtlas.save")
        DayStore.shared.append(location: location)
        StationaryBackoff.recordSample(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
        armWakeRegion()
        applyTier(sample: false)
        NotificationCenter.default.post(name: .dayAtlasPointSaved, object: nil)
        RecordingLiveActivity.startOrUpdate()
        if taskId != .invalid {
            UIApplication.shared.endBackgroundTask(taskId)
        }
    }

    private var wakeCoordinate: CLLocationCoordinate2D? {
        if let lastAcceptedCoord { return lastAcceptedCoord }
        if let lat = AppPrefs.shared.lastSampleLat, let lon = AppPrefs.shared.lastSampleLon {
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        return manager.location?.coordinate
    }

    private func armWakeRegion() {
        guard hasAlwaysPermission,
              CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self),
              let coordinate = wakeCoordinate else { return }
        let existing = manager.monitoredRegions
            .first { $0.identifier == WakeRegion.identifier } as? CLCircularRegion
        guard WakeRegion.shouldRecenter(monitoredCenter: existing?.center, next: coordinate) else { return }
        stopWakeRegion()
        let region = CLCircularRegion(
            center: coordinate,
            radius: WakeRegion.radiusMeters,
            identifier: WakeRegion.identifier,
        )
        region.notifyOnEntry = false
        region.notifyOnExit = true
        manager.startMonitoring(for: region)
        // If the circle is not registered, the 60 s timer in applyTier is the backup.
    }

    private func stopWakeRegion() {
        for region in manager.monitoredRegions where region.identifier == WakeRegion.identifier {
            manager.stopMonitoring(for: region)
        }
    }

    private func requestFullAccuracyIfNeeded() {
        guard hasAnyLocationPermission else { return }
        if manager.accuracyAuthorization == .reducedAccuracy {
            manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "DailyRoute")
        }
    }

    private func refreshStatusHint() {
        if !CLLocationManager.locationServicesEnabled() {
            statusHint = "Konum servisleri kapalı. Ayarlar → Gizlilik ve Güvenlik → Konum Servisleri."
            return
        }
        switch manager.authorizationStatus {
        case .denied, .restricted:
            statusHint = "Konum izni kapalı. Ayarlar → DayAtlas → Konum → Her Zaman, Tam Konum açık olsun."
            return
        case .notDetermined:
            statusHint = "Konum izni henüz verilmedi."
            return
        default:
            break
        }
        if manager.accuracyAuthorization == .reducedAccuracy {
            statusHint = "Tam Konum kapalı. Ayarlar → DayAtlas → Konum → Tam Konum’u açın."
            return
        }
        if let lastErrorText {
            statusHint = lastErrorText
            return
        }
        statusHint = ""
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        refreshStatusHint()
        requestFullAccuracyIfNeeded()
        if AppPrefs.shared.dailyMode || AppPrefs.shared.trackingEnabled {
            requestAlwaysAuthorizationIfNeeded()
        }
        if hasAnyLocationPermission, AppPrefs.shared.trackingEnabled {
            resume()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let handler = mapFixHandler,
           let location = locations.last,
           LocationFixPolicy.isUsable(location) {
            mapFixHandler = nil
            handler(location.coordinate)
        }
        guard AppPrefs.shared.trackingEnabled else { return }
        // A stale callback must not count as a live stream. Otherwise the
        // foreground watchdog thinks updates are flowing and never restarts,
        // and the open app stops recording after the cached fix.
        let fresh = locations.filter { location in
            if relaunchSavePending {
                return LocationFixPolicy.isAcceptableOnRelaunch(location)
            }
            return LocationFixPolicy.isFresh(location) && LocationFixPolicy.isUsable(location)
        }
        guard let location = fresh.last else {
            if foregroundStreamStalled() {
                restartUpdates()
            }
            return
        }
        lastDeliveryAt = Date()

        if accuracyBurstActive {
            if location.horizontalAccuracy > 0 {
                if bestBurstLocation == nil
                    || location.horizontalAccuracy < (bestBurstLocation?.horizontalAccuracy ?? .greatestFiniteMagnitude) {
                    bestBurstLocation = location
                }
            }
            if location.horizontalAccuracy > 0,
               location.horizontalAccuracy <= LocationFixPolicy.burstGoodAccuracyM {
                acceptAndSave(location, relaunch: relaunchSavePending)
                stopAccuracyBurst(saveBest: false)
            }
            return
        }

        if continuousActive {
            acceptAndSave(location, relaunch: relaunchSavePending)
            return
        }

        // Idle / SLC / one-shot: refine coarse fixes with a short GPS burst.
        if location.horizontalAccuracy < 0 || location.horizontalAccuracy > 100 {
            startAccuracyBurst()
            if bestBurstLocation == nil || location.horizontalAccuracy < (bestBurstLocation?.horizontalAccuracy ?? .greatestFiniteMagnitude) {
                if location.horizontalAccuracy >= 0 {
                    bestBurstLocation = location
                }
            }
            return
        }
        acceptAndSave(location, relaunch: relaunchSavePending)
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard region.identifier == WakeRegion.identifier else { return }
        guard AppPrefs.shared.dailyMode || AppPrefs.shared.trackingEnabled else { return }
        AppPrefs.shared.trackingEnabled = true
        // Primary wake: leaving the 200 m circle opens a short GPS burst.
        handleLocationRelaunch()
    }

    func locationManager(
        _ manager: CLLocationManager,
        monitoringDidFailFor region: CLRegion?,
        withError error: Error,
    ) {
        guard region?.identifier == WakeRegion.identifier else { return }
        // Circle could not stay armed. The 60 s timer remains the backup.
        if AppPrefs.shared.trackingEnabled {
            applyTier(sample: false)
        }
    }

    func locationManagerDidPauseLocationUpdates(_ manager: CLLocationManager) {
        // A paused stream skips the Android-style interval while the ladder
        // still wants GPS on. A long sit leaves the stream off.
        // The next fix is the 60 s burst. Do not reopen a continuous stream.
    }

    func locationManagerDidResumeLocationUpdates(_ manager: CLLocationManager) {}

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        mapFixHandler = nil
        let clError = error as? CLError
        if clError?.code == .denied {
            lastErrorText = "Konum izni reddedildi. Ayarlar → DayAtlas → Konum."
        } else if clError?.code != .locationUnknown {
            lastErrorText = "Konum alınamadı. Açık alanda birkaç saniye bekleyin."
        }
        refreshStatusHint()
        if accuracyBurstActive {
            stopAccuracyBurst(saveBest: true)
        }
        if AppPrefs.shared.trackingEnabled, hasAnyLocationPermission {
            stopContinuousUpdates()
            applyTier(sample: false)
        }
    }

    private func rescheduleIdleSampleIfNeeded() {
        guard AppPrefs.shared.trackingEnabled else { return }
        let effective = AppPrefs.shared.effectiveIntervalSeconds
        guard !StationaryBackoff.keepsGpsWarm(effective) else { return }
        startIdleSampleTimer(after: TimeInterval(effective))
    }
}
