import CoreLocation
import Foundation
import UIKit

extension Notification.Name {
    static let dayAtlasPointSaved = Notification.Name("com.dayatlas.app.POINT_SAVED")
}

/// myTracks-style background recording: continuous GPS while tracking is on,
/// plus significant-location-change as a wake backup if iOS suspends the process.
///
/// - Home / lock / other apps: `startUpdatingLocation` keeps the process warm
///   (blue indicator). Points are still throttled to `intervalSeconds` / ~80 m.
/// - Force-quit (swipe up): Apple still will not relaunch — same as myTracks docs.
final class LocationTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()

    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var isRecording = false

    private let manager = CLLocationManager()
    private var foregroundTimer: Timer?
    private var lastAcceptedAt: Date?
    private var lastAcceptedCoord: CLLocationCoordinate2D?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 40
        manager.pausesLocationUpdatesAutomatically = false
        manager.activityType = .otherNavigation
        manager.allowsBackgroundLocationUpdates = true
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
        manager.showsBackgroundLocationIndicator = true
        // Continuous GPS — myTracks “regular recording” path (works while
        // backgrounded; stops on force-quit).
        manager.startUpdatingLocation()
        // SLC wake backup if the OS later terminates us (not user force-quit).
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
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
        stopForegroundTimer()
        isRecording = false
        RecordingLiveActivity.end()
    }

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
        // Keep continuous GPS + SLC armed in background.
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

    private func shouldAccept(_ location: CLLocation) -> Bool {
        let minInterval = TimeInterval(AppPrefs.shared.intervalSeconds)
        if let last = lastAcceptedAt, location.timestamp.timeIntervalSince(last) < minInterval {
            // Allow same-place refresh only after half interval if we moved.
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
        guard shouldAccept(location) else {
            RecordingLiveActivity.startOrUpdate()
            return
        }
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

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
