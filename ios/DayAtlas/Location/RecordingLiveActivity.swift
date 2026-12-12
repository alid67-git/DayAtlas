import ActivityKit
import Foundation

/// Live Activity / Dynamic Island is intentionally disabled — status stays in-app only.
/// `end()` still clears any leftover activities from older builds.
enum RecordingLiveActivity {
    static func startOrUpdate() {
        end()
    }

    static func end() {
        for activity in Activity<RecordingActivityAttributes>.activities {
            Task {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
