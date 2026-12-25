import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil,
    ) -> Bool {
        // Ensure CLLocationManager exists before any queued location event.
        _ = LocationTracker.shared
        let fromLocation = launchOptions?[.location] != nil
        TrackingController.onAppLaunch(launchedFromLocation: fromLocation)
        return true
    }

    func application(
        _ application: UIApplication,
        willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil,
    ) -> Bool {
        // Location relaunch can deliver the event before the first scene.
        // Creating the tracker here arms the delegate before that callback.
        _ = LocationTracker.shared
        return true
    }

    /// Info.plist lists every orientation so App Store validation (ITMS-90474)
    /// accepts the iPhone-on-iPad slice. The diary itself stays portrait.
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?,
    ) -> UIInterfaceOrientationMask {
        .portrait
    }
}
