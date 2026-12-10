import ActivityKit
import Foundation

/// Starts/updates/ends the myTracks-style “Trip” Live Activity while recording.
enum RecordingLiveActivity {
    private static var current: Activity<RecordingActivityAttributes>? {
        Activity<RecordingActivityAttributes>.activities.first
    }

    static func startOrUpdate() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard AppPrefs.shared.trackingEnabled else {
            end()
            return
        }
        let today = DayStore.shared.loadToday()
        let state = RecordingActivityAttributes.ContentState(
            distanceMeters: today.distanceMeters,
            pointCount: today.points.count,
            statusText: AppPrefs.shared.dailyMode ? "Günlük" : "Kayıt",
        )
        if let existing = current {
            Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }
        let attributes = RecordingActivityAttributes(startedAt: Date())
        do {
            _ = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: nil),
                pushType: nil,
            )
        } catch {
            // Live Activities can be disabled by the user — ignore.
        }
    }

    static func end() {
        for activity in Activity<RecordingActivityAttributes>.activities {
            Task {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
