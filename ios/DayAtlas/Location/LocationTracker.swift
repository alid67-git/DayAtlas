import CoreLocation
import Foundation
import UIKit

extension Notification.Name {
    static let dayAtlasPointSaved = Notification.Name("com.dayatlas.app.POINT_SAVED")
}

/// Whether a Core Location fix is fresh enough to record.
enum LocationFixPolicy {
    /// Cached fixes older than this are ignored so yesterday's coordinate
    /// is not stored as today's first point.
    static let staleAfterSeconds: TimeInterval = 180
    /// A burst may stop early once accuracy is this good.
    static let burstGoodAccuracyM = 65.0

    static func isFresh(_ location: CLLocation, now: Date = Date()) -> Bool {
        now.timeIntervalSince(location.timestamp) <= staleAfterSeconds
    }

    static func isUsable(_ location: CLLocation) -> Bool {
        location.horizontalAccuracy >= 0
    }
}

/// Automatic GPS tiers (Android StationaryBackoff + MotionWake):
///
/// - **Idle** (sit-still, coarsened interval): SLC + short GPS accuracy bursts.
/// - **Active** (moving / motion floor ~10–30 s): lightweight continuous updates
///   (`hundredMeters`, distance filter, auto-pause) until backoff coarsens again.
/// - **Foreground**: while the app is open, keep updates flowing even when
///   standing still, and save the best fix if a GPS burst never reaches 65 m.
///
/// Force-quit still stops relaunch until the user opens the app.
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()

    /// At or below this effective interval, keep continuous GPS warm.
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

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50
        manager.pausesLocationUpdatesAutomatically = true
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
        }
        MotionActivityMonitor.shared.start()
        isRecording = true
        applyTier(sample: false)
        RecordingLiveActivity.startOrUpdate()
        if foregroundSession || UIApplication.shared.applicationState == .active {
            startForegroundTimer()
        }
    }

    func pause() {
        stopAccuracyBurst(saveBest: false)
        stopContinuousUpdates()
        manager.stopMonitoringSignificantLocationChanges()
        MotionActivityMonitor.shared.stop()
        stopForegroundTimer()
        isRecording = false
        tier = .idle
        RecordingLiveActivity.end()
        refreshStatusHint()
    }

    func sampleNow() {
        guard hasAnyLocationPermission else { return }
        // requestLocation fails or returns only a cached fix while updates run.
        if continuousActive || accuracyBurstActive {
            if foregroundSession, foregroundStreamStalled() {
                restartUpdates()
            }
            return
        }
        manager.requestLocation()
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
        // Keep SLC + current tier GPS policy in background.
        if AppPrefs.shared.trackingEnabled, hasAnyLocationPermission {
            applyTier(sample: false)
        }
    }

    private func handleSuspectedMotion() {
        guard AppPrefs.shared.trackingEnabled else { return }
        StationaryBackoff.speedUpForSuspectedMotion()
        applyTier(sample: true)
    }

    /// Switch idle ↔ active from current effective interval.
    func applyTier(sample: Bool) {
        guard AppPrefs.shared.trackingEnabled, hasAnyLocationPermission else { return }
        let effective = AppPrefs.shared.effectiveIntervalSeconds
        let wantActive = effective <= Self.activeTierCeilingSeconds
        if wantActive {
            enterActiveTier()
        } else {
            enterIdleTier()
        }
        if sample {
            sampleNow()
        }
        if foregroundSession || UIApplication.shared.applicationState == .active {
            startForegroundTimer()
        }
    }

    private func enterActiveTier() {
        tier = .active
        stopAccuracyBurst(saveBest: false)
        continuousActive = true
        manager.desiredAccuracy = foregroundSession
            ? kCLLocationAccuracyNearestTenMeters
            : kCLLocationAccuracyHundredMeters
        // A 40 m filter plus auto-pause stops callbacks while the phone sits still.
        manager.distanceFilter = foregroundSession ? kCLDistanceFilterNone : 40
        manager.pausesLocationUpdatesAutomatically = !foregroundSession
        manager.activityType = foregroundSession ? .other : .automotiveNavigation
        // Do not show the blue system location bar while tracking in background.
        manager.showsBackgroundLocationIndicator = false
        startUpdates()
    }

    private func enterIdleTier() {
        tier = .idle
        if foregroundSession {
            // Open app must keep receiving fixes, including Wi-Fi / cell fixes indoors.
            stopAccuracyBurst(saveBest: false)
            continuousActive = true
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.distanceFilter = kCLDistanceFilterNone
            manager.pausesLocationUpdatesAutomatically = false
            manager.activityType = .other
            manager.showsBackgroundLocationIndicator = false
            startUpdates()
            return
        }
        stopContinuousUpdates()
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = true
        manager.activityType = .other
        manager.showsBackgroundLocationIndicator = false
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

    private func acceptAndSave(_ location: CLLocation) {
        guard LocationFixPolicy.isFresh(location), LocationFixPolicy.isUsable(location) else { return }
        lastErrorText = nil
        if shouldAccept(location) {
            save(location)
        } else {
            RecordingLiveActivity.startOrUpdate()
        }
        refreshStatusHint()
    }

    private func save(_ location: CLLocation) {
        lastAcceptedAt = location.timestamp
        lastAcceptedCoord = location.coordinate
        let taskId = UIApplication.shared.beginBackgroundTask(withName: "DayAtlas.save")
        DayStore.shared.append(location: location)
        StationaryBackoff.recordSample(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
        applyTier(sample: false)
        NotificationCenter.default.post(name: .dayAtlasPointSaved, object: nil)
        RecordingLiveActivity.startOrUpdate()
        if taskId != .invalid {
            UIApplication.shared.endBackgroundTask(taskId)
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
        guard AppPrefs.shared.trackingEnabled else { return }
        // A stale callback must not count as a live stream. Otherwise the
        // foreground watchdog thinks updates are flowing and never restarts,
        // and the open app stops recording after the cached fix.
        let fresh = locations.filter { LocationFixPolicy.isFresh($0) && LocationFixPolicy.isUsable($0) }
        guard let location = fresh.last else {
            if foregroundSession, foregroundStreamStalled() {
                restartUpdates()
            }
            return
        }
        lastDeliveryAt = Date()

        // Speed hint: fast movement tips to motion floor even before backoff.
        if location.speed >= 2.5 { // ~9 km/h
            StationaryBackoff.speedUpForSuspectedMotion()
        }

        if accuracyBurstActive {
            if location.horizontalAccuracy > 0 {
                if bestBurstLocation == nil
                    || location.horizontalAccuracy < (bestBurstLocation?.horizontalAccuracy ?? .greatestFiniteMagnitude) {
                    bestBurstLocation = location
                }
            }
            if location.horizontalAccuracy > 0,
               location.horizontalAccuracy <= LocationFixPolicy.burstGoodAccuracyM {
                acceptAndSave(location)
                stopAccuracyBurst(saveBest: false)
            }
            return
        }

        if continuousActive {
            acceptAndSave(location)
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
        acceptAndSave(location)
    }

    func locationManagerDidPauseLocationUpdates(_ manager: CLLocationManager) {
        // Auto-pause while stationary in background — good for battery.
        // Foreground keeps pauses disabled so a still phone still records.
        if foregroundSession {
            startUpdates()
        }
    }

    func locationManagerDidResumeLocationUpdates(_ manager: CLLocationManager) {}

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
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
        if foregroundSession, AppPrefs.shared.trackingEnabled, hasAnyLocationPermission {
            startUpdates()
        }
    }
}
