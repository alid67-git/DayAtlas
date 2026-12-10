import CoreLocation
import Foundation
import UIKit

extension Notification.Name {
    static let dayAtlasPointSaved = Notification.Name("com.dayatlas.app.POINT_SAVED")
}

/// myTracks **diary mode** style — battery-first daily logging.
///
/// - Background: `significant-location-change` (cell/Wi‑Fi). On each wake,
///   briefly turn on GPS for one accurate fix, then stop continuous updates.
/// - Foreground: timer + `requestLocation()` at `intervalSeconds`.
/// - Force-quit: Apple still will not relaunch until the user opens the app.
///
/// Continuous `startUpdatingLocation` (myTracks regular “Trip” GPS) drains
/// battery; DayAtlas günlük mod deliberately does not use that path.
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()

    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var isRecording = false

    private let manager = CLLocationManager()
    private var foregroundTimer: Timer?
    private var accuracyBurstActive = false
    private var accuracyBurstGeneration = 0
    private var lastAcceptedAt: Date?
    private var lastAcceptedCoord: CLLocationCoordinate2D?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        // Coarse until a short accuracy burst; diary should not keep GPS hot.
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = true
        manager.activityType = .other
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = false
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
        // Diary: no continuous GPS — only SLC + short accuracy bursts.
        manager.stopUpdatingLocation()
        manager.showsBackgroundLocationIndicator = false
        if hasAlwaysPermission {
            manager.startMonitoringSignificantLocationChanges()
        }
        isRecording = true
        RecordingLiveActivity.startOrUpdate()
        if UIApplication.shared.applicationState == .active {
            startForegroundTimer()
        }
    }

    func pause() {
        stopAccuracyBurst()
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
        stopForegroundTimer()
        isRecording = false
        RecordingLiveActivity.end()
    }

    func sampleNow() {
        guard hasAnyLocationPermission else { return }
        // One-shot fix — lighter than leaving GPS running.
        manager.requestLocation()
    }

    @objc private func appDidBecomeActive() {
        guard AppPrefs.shared.trackingEnabled else { return }
        resume()
        sampleNow()
    }

    @objc private func appWillResignActive() {
        stopForegroundTimer()
        // Keep SLC armed; do not leave continuous GPS on in background.
        stopAccuracyBurst()
    }

    private func startForegroundTimer() {
        stopForegroundTimer()
        let interval = TimeInterval(AppPrefs.shared.intervalSeconds)
        foregroundTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.sampleNow()
        }
    }

    private func stopForegroundTimer() {
        foregroundTimer?.invalidate()
        foregroundTimer = nil
    }

    /// myTracks diary: after SLC (or a coarse fix), briefly use GPS for accuracy.
    private func startAccuracyBurst() {
        guard !accuracyBurstActive else { return }
        accuracyBurstActive = true
        accuracyBurstGeneration += 1
        let generation = accuracyBurstGeneration
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        // Dispatch works in background location wake; RunLoop Timer may not.
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            guard let self, self.accuracyBurstGeneration == generation else { return }
            self.stopAccuracyBurst()
        }
    }

    private func stopAccuracyBurst() {
        guard accuracyBurstActive else { return }
        accuracyBurstActive = false
        accuracyBurstGeneration += 1
        manager.stopUpdatingLocation()
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.showsBackgroundLocationIndicator = false
    }

    private func shouldAccept(_ location: CLLocation) -> Bool {
        // Prefer a usable fix; SLC coarse points often have large accuracy.
        if location.horizontalAccuracy < 0 { return false }
        let minInterval = TimeInterval(AppPrefs.shared.intervalSeconds)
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

        if accuracyBurstActive {
            // Wait for a decent GPS fix, then shut GPS off again.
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

        // SLC / one-shot requestLocation delivery: refine with a short GPS burst
        // when accuracy is poor; otherwise accept immediately.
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

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if accuracyBurstActive {
            stopAccuracyBurst()
        }
    }
}
