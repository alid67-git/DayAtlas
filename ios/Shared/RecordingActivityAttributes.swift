import ActivityKit
import Foundation

/// Shared with the widget extension — Dynamic Island / Lock Screen “Trip” UI.
struct RecordingActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var distanceMeters: Double
        var pointCount: Int
        var statusText: String
    }

    var startedAt: Date
}
