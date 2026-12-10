import CoreLocation
import Foundation
import UIKit

extension Notification.Name {
    static let dayAtlasPointSaved = Notification.Name("com.dayatlas.app.POINT_SAVED")
}

/// iOS analog of SampleScheduler + SampleService, via significant-location-change.
///
/// What works:
/// - App backgrounded (Home / switcher card still visible): SLC continues with
///   "Always" permission (~500 m movement).
/// - After reboot: iOS may relaunch us for SLC if Always was granted and the
///   user unlocks once — see `TrackingController.onAppLaunch`.
///
/// What Apple does not allow (cannot be coded around):
/// - Force-quit (swipe up in app switcher): iOS will not relaunch for location
///   until the user opens DayAtlas again by hand.
/// - Hiding from the app switcher: no public API (Android RecentsHider has no
///   iOS equivalent). Finishing the UI on suspend would look like a crash and
///   can interfere with background delivery.
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()

    @Published private(set) var authorizationStatus: CLAuthorizationStatus

    private let manager = CLLocationManager()
    private var foregroundTimer: Timer?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        manager.activityType = .other
        // Required for background delivery with UIBackgroundModes=location.
        manager.allowsBackgroundLocationUpdates = true
        // Blue status-bar pill while Always + monitoring (App Store expectation).
        manager.showsBackgroundLocationIndicator = true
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

    /// Call only after when-in-use is already granted; Apple requires the
    /// two-step flow and silently ignores an early "Always" request.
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

    /// Re-arms significant-location-change monitoring. Must be called again
    /// on every fresh process launch (including a location-triggered
    /// relaunch after reboot) — monitoring state does not survive process exit.
    func resume() {
        guard AppPrefs.shared.trackingEnabled, hasAnyLocationPermission else { return }
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = hasAlwaysPermission
        manager.startMonitoringSignificantLocationChanges()
        if UIApplication.shared.applicationState == .active {
            startForegroundTimer()
        }
    }

    func pause() {
        manager.stopMonitoringSignificantLocationChanges()
        stopForegroundTimer()
    }

    /// One-shot sample; meaningful in foreground (and during short BG tasks).
    func sampleNow() {
        guard hasAnyLocationPermission else { return }
        manager.requestLocation()
    }

    @objc private func appDidBecomeActive() {
        guard AppPrefs.shared.trackingEnabled else { return }
        resume()
        sampleNow()
    }

    @objc private func appWillResignActive() {
        stopForegroundTimer()
        // Keep SLC armed; do not call pause() here.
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
        guard let location = locations.last else { return }
        let taskId = UIApplication.shared.beginBackgroundTask(withName: "DayAtlas.save")
        DayStore.shared.append(location: location)
        NotificationCenter.default.post(name: .dayAtlasPointSaved, object: nil)
        if taskId != .invalid {
            UIApplication.shared.endBackgroundTask(taskId)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Best-effort, silent — matches LocationSampler.kt timeout-to-nil.
    }
}
