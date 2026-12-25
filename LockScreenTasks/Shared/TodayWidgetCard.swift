import AppIntents
import SwiftUI
import WidgetKit

struct TodayWidgetCard: View {
    var payload: WidgetPayload
    var interactive = false

    var body: some View {
        Group {
            if payload.showsSummary {
                summary
            } else {
                status
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            if payload.pendingTitles.isEmpty {
                Text(payload.headline)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if payload.detail.isEmpty == false {
                    Text(payload.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                ForEach(Array(payload.pendingTitles.prefix(2).enumerated()), id: \.offset) { index, title in
                    pendingRow(
                        title,
                        time: timeText(at: index),
                        current: index == 0,
                        reminderID: reminderID(at: index)
                    )
                }
            }

            completedFooter
        }
    }

    private var completedFooter: some View {
        HStack(spacing: 6) {
            Text("已办 \(payload.completedCount)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if payload.pendingTitles.isEmpty == false, payload.pendingCount > 2 {
                Text("还有 \(payload.pendingCount - 2) 项")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.secondary)
        .widgetAccentable()
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(payload.headline)
                .font(.headline)
                .lineLimit(1)
            Text(payload.detail)
                .font(.caption)
                .lineLimit(1)
        }
    }

    private func pendingRow(_ title: String, time: String, current: Bool, reminderID: String?) -> some View {
        HStack(spacing: 4) {
            if interactive, current, let reminderID {
                Button(intent: CompleteWidgetReminderIntent(reminderID: reminderID)) {
                    Image(systemName: "largecircle.fill.circle")
                        .font(.caption2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("完成\(title)")
            } else {
                Image(systemName: current ? "largecircle.fill.circle" : "circle")
                    .font(.caption2)
            }
            Text(title)
                .font(.caption2)
                .fontWeight(current ? .semibold : .regular)
                .lineLimit(current ? 2 : 1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 4)
            if !time.isEmpty {
                Text(time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private func reminderID(at index: Int) -> String? {
        guard payload.pendingIDs.indices.contains(index) else { return nil }
        return payload.pendingIDs[index]
    }

    private func timeText(at index: Int) -> String {
        let live = payload.refreshingLabels()
        guard live.pendingTimes.indices.contains(index) else { return "" }
        return live.pendingTimes[index]
    }
}
