import ActivityKit
import SwiftUI
import WidgetKit

struct TodayLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TodayActivityAttributes.self) { context in
            TodayLiveActivityCard(
                payload: context.state.payload,
                showsCompleted: context.state.showsCompleted,
                showsSkipped: context.state.showsSkipped,
                listOffset: context.state.listOffset
            )
            .activityBackgroundTint(Color.black.opacity(0.55))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("今日")
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("剩余 \(context.state.payload.pendingCount)")
                        .font(.caption)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TodayLiveActivityCard(
                        payload: context.state.payload,
                        showsCompleted: context.state.showsCompleted,
                        showsSkipped: context.state.showsSkipped,
                        listOffset: context.state.listOffset
                    )
                }
            } compactLeading: {
                Image(systemName: "checklist")
            } compactTrailing: {
                Text("\(context.state.payload.pendingCount)")
                    .font(.caption2)
            } minimal: {
                Image(systemName: "checklist")
            }
        }
    }
}
