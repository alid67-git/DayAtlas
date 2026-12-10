import CoreMotion
import Foundation

/// Low-power motion hints (Android MotionWakeTrigger analogue via CMMotionActivity).
final class MotionActivityMonitor {
    static let shared = MotionActivityMonitor()

    private let manager = CMMotionActivityManager()
    private var running = false
    var onSuspectedMotion: (() -> Void)?

    var isAvailable: Bool { CMMotionActivityManager.isActivityAvailable() }

    func start() {
        guard isAvailable, !running else { return }
        running = true
        manager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let activity, let self else { return }
            let moving = activity.walking || activity.running || activity.automotive
                || activity.cycling
            guard moving, activity.confidence != .low else { return }
            self.onSuspectedMotion?()
        }
    }

    func stop() {
        guard running else { return }
        running = false
        manager.stopActivityUpdates()
    }
}
