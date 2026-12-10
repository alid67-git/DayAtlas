import CoreLocation
import Foundation
import UIKit

extension Notification.Name {
    static let dayAtlasPointSaved = Notification.Name("com.dayatlas.app.POINT_SAVED")
}

/// Automatic GPS tiers (Android StationaryBackoff + MotionWake):
///
/// - **Idle** (sit-still, coarsened interval): SLC + short GPS accuracy bursts.
/// - **Active** (moving / motion floor ~10–30 s): lightweight continuous updates
///   (`hundredMeters`, distance filter, auto-pause) until backoff coarsens again.
///
/// Force-quit still stops relaunch until the user opens the app.
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()

    /// At or below this effective interval, keep continuous GPS warm.
    private static let activeTierCeilingSeconds = 30

    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var isRecording = false
    @Published private(set) var tier: Tier = .idle

    enum Tier: String {
        case idle
        case active
    }

    private let manager = CLLocationManager()
    private var foregroundTimer: Timer?
    private var accuracyBurstActive = false
    private var accuracyBurstGeneration = 0
    private var continuousActive = false
    private var lastAcceptedAt: Date?
    private var lastAcceptedCoord: CLLocationCoordinate2D?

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
        if UIApplication.shared.applicationState == .active {
            startForegroundTimer()
        }
    }

    func pause() {
        stopAccuracyBurst()
        stopContinuousUpdates()
        manager.stopMonitoringSignificantLocationChanges()
        MotionActivityMonitor.shared.stop()
        stopForegroundTimer()
        isRecording = false
        tier = .idle
        RecordingLiveActivity.end()
    }

    func sampleNow() {
        guard hasAnyLocationPermission else { return }
        if continuousActive {
            // Continuous stream will deliver; still nudge one-shot if stale.
            if let last = lastAcceptedAt, Date().timeIntervalSince(last) < 5 { return }
        }
        manager.requestLocation()
    }

    @objc private func appDidBecomeActive() {
        guard AppPrefs.shared.trackingEnabled else { return }
        resume()
        sampleNow()
    }

    @objc private func appWillResignActive() {
        stopForegroundTimer()
        // Keep SLC + current tier GPS policy in background.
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
        if UIApplication.shared.applicationState == .active {
            startForegroundTimer()
        }
    }

    private func enterActiveTier() {
        tier = .active
        stopAccuracyBurst()
        continuousActive = true
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 40
        manager.pausesLocationUpdatesAutomatically = true
        manager.activityType = .automotiveNavigation
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
    }

    private func enterIdleTier() {
        tier = .idle
        stopContinuousUpdates()
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = true
        manager.activityType = .other
        manager.showsBackgroundLocationIndicator = false
    }

    private func stopContinuousUpdates() {
        continuousActive = false
        if !accuracyBurstActive {
            manager.stopUpdatingLocation()
        }
    }

    private func startForegroundTimer() {
        stopForegroundTimer()
        let interval = TimeInterval(max(10, AppPrefs.shared.effectiveIntervalSeconds))
        foregroundTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.sampleNow()
        }
    }

    private func stopForegroundTimer() {
        foregroundTimer?.invalidate()
        foregroundTimer = nil
    }

    private func startAccuracyBurst() {
        guard !accuracyBurstActive else { return }
        // Active tier already has continuous GPS.
        if continuousActive { return }
        accuracyBurstActive = true
        accuracyBurstGeneration += 1
        let generation = accuracyBurstGeneration
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            guard let self, self.accuracyBurstGeneration == generation else { return }
            self.stopAccuracyBurst()
        }
    }

    private func stopAccuracyBurst() {
        guard accuracyBurstActive else { return }
        accuracyBurstActive = false
        accuracyBurstGeneration += 1
        if !continuousActive {
            manager.stopUpdatingLocation()
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.showsBackgroundLocationIndicator = false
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

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if AppPrefs.shared.dailyMode || AppPrefs.shared.trackingEnabled {
            requestAlwaysAuthorizationIfNeeded()
        }
        if hasAnyLocationPermission, AppPrefs.shared.trackingEnabled {
            resume()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard AppPrefs.shared.trackingEnabled else { return }
        guard let location = locations.last else { return }

        // Speed hint: fast movement tips to motion floor even before backoff.
        if location.speed >= 2.5 { // ~9 km/h
            StationaryBackoff.speedUpForSuspectedMotion()
        }

        if accuracyBurstActive {
            if location.horizontalAccuracy > 0, location.horizontalAccuracy <= 65 {
                if shouldAccept(location) {
                    save(location)
                } else {
                    RecordingLiveActivity.startOrUpdate()
                }
                stopAccuracyBurst()
            }
            return
        }

        if continuousActive {
            if shouldAccept(location) {
                save(location)
            } else {
                RecordingLiveActivity.startOrUpdate()
            }
            return
        }

        // Idle / SLC / one-shot: refine coarse fixes with a short GPS burst.
        if location.horizontalAccuracy < 0 || location.horizontalAccuracy > 100 {
            startAccuracyBurst()
            return
        }
        if shouldAccept(location) {
            save(location)
        } else {
            RecordingLiveActivity.startOrUpdate()
        }
    }

    func locationManagerDidPauseLocationUpdates(_ manager: CLLocationManager) {
        // Auto-pause while stationary in active tier — good for battery.
    }

    func locationManagerDidResumeLocationUpdates(_ manager: CLLocationManager) {}

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if accuracyBurstActive {
            stopAccuracyBurst()
        }
    }
}
