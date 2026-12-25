import Foundation

/// Mirrors Android TrackingController — daily mode / start / stop / launch resume.
enum TrackingController {
    /// Every process start: cold open, reboot SLC wake, or location relaunch.
    static func onAppLaunch(launchedFromLocation: Bool = false) {
        let prefs = AppPrefs.shared
        if prefs.dailyMode {
            prefs.trackingEnabled = true
        }
        // Location-keyed relaunches must re-arm SLC even if UI never appears.
        if launchedFromLocation {
            prefs.trackingEnabled = true
            LocationTracker.shared.handleLocationRelaunch()
            return
        }
        if prefs.trackingEnabled {
            LocationTracker.shared.resume()
        }
    }

    static func start(sampleSoon: Bool = true) {
        let prefs = AppPrefs.shared
        let wasOff = !prefs.trackingEnabled
        prefs.trackingEnabled = true
        if wasOff {
            prefs.resetStationaryBackoff()
        }
        LocationTracker.shared.requestWhenInUseAuthorization()
        LocationTracker.shared.requestAlwaysAuthorizationIfNeeded()
        LocationTracker.shared.resume()
        if sampleSoon {
            LocationTracker.shared.sampleNow()
        }
    }

    static func stop() {
        AppPrefs.shared.trackingEnabled = false
        AppPrefs.shared.resetStationaryBackoff()
        LocationTracker.shared.pause()
    }

    static func setDailyMode(_ enabled: Bool) {
        AppPrefs.shared.dailyMode = enabled
        if enabled {
            start(sampleSoon: true)
        } else {
            stop()
        }
    }
}
