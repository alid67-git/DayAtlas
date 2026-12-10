import ActivityKit
import SwiftUI
import WidgetKit

struct RecordingLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RecordingActivityAttributes.self) { context in
            lockScreen(context)
                .padding(12)
                .activityBackgroundTint(Color(red: 0.06, green: 0.18, blue: 0.16))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("DayAtlas", systemImage: "map.fill")
                        .font(.caption.bold())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(distance(context.state.distanceMeters))
                        .font(.caption.bold())
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.statusText)
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(context.state.pointCount) nokta · Home’a dönünce devam")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            } compactLeading: {
                Image(systemName: "map.fill")
            } compactTrailing: {
                Text(distance(context.state.distanceMeters))
                    .font(.caption2.monospacedDigit())
                    .minimumScaleFactor(0.7)
            } minimal: {
                Image(systemName: "map.fill")
            }
        }
    }

    @ViewBuilder
    private func lockScreen(_ context: ActivityViewContext<RecordingActivityAttributes>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("DayAtlas · \(context.state.statusText)")
                    .font(.headline)
                    .foregroundColor(.white)
                Text("\(context.state.pointCount) nokta")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
            }
            Spacer()
            Text(distance(context.state.distanceMeters))
                .font(.title3.bold().monospacedDigit())
                .foregroundColor(.white)
        }
    }

    private func distance(_ meters: Double) -> String {
        if meters >= 1000 {
            return String(format: "%.1f km", meters / 1000)
        }
        return String(format: "%.0f m", meters)
    }
}
