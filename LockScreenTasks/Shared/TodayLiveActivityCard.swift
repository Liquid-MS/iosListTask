import AppIntents
import SwiftUI

struct TodayLiveActivityCard: View {
    var payload: WidgetPayload
    var showsCompleted = false
    var showsSkipped = false
    var listOffset = 0

    private var live: WidgetPayload { payload.refreshingLabels() }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Text(headerTitle)
                    .font(.headline)
                Spacer()
                Text(headerTrailing)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !showsCompleted && !showsSkipped {
                    Button(intent: OpenAddReminderIntent()) {
                        Image(systemName: "plus")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("添加待办")
                }
            }

            if showsSkipped {
                skippedList
            } else if showsCompleted {
                completedList
            } else if !payload.showsSummary {
                Text(payload.headline)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(payload.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if payload.pendingTitles.isEmpty {
                Text(payload.headline)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                if payload.pendingCount > 0 {
                    Text(payload.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                pendingList
            }

            Divider().overlay(.white.opacity(0.18))

            TimelineView(.periodic(from: .now, by: 1)) { context in
                footer(now: context.date)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .foregroundStyle(.white)
        .transaction { $0.disablesAnimations = true }
    }

    private var remainingLabel: String {
        if payload.pendingCount == 0 && payload.completedCount > 0 {
            return "已完成"
        }
        return "剩余 \(payload.pendingCount) 项"
    }

    private var headerTitle: String {
        if showsSkipped { return "已跳过" }
        if showsCompleted { return "已办" }
        return "今日"
    }

    private var headerTrailing: String {
        if let status = payload.statusMessage, !status.isEmpty {
            return "失败"
        }
        if showsSkipped { return "\(payload.skippedCount) 项" }
        return showsCompleted ? "\(payload.completedCount) 项" : remainingLabel
    }

    private var pendingPageSize: Int {
        LockScreenListPage.pageSize(for: payload.pendingTitles.count, compactWhenOverflow: true)
    }

    private var pendingStart: Int {
        LockScreenListPage.clampedOffset(listOffset, count: payload.pendingTitles.count, pageSize: pendingPageSize)
    }

    private var completedStart: Int {
        LockScreenListPage.clampedOffset(listOffset, count: payload.completedTitles.count)
    }

    private var skippedStart: Int {
        LockScreenListPage.clampedOffset(listOffset, count: payload.skippedTitles.count)
    }

    @ViewBuilder
    private func footer(now: Date) -> some View {
        if showsSkipped {
            Button(intent: ToggleSkippedListIntent()) {
                backToPendingLabel
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回待办")
        } else if showsCompleted {
            Button(intent: ToggleCompletedListIntent()) {
                backToPendingLabel
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回待办")
        } else if payload.isUndoAvailable(now: now) {
            HStack(spacing: 8) {
                Text("已完成 \(payload.undoCompleteTitle ?? "")")
                    .lineLimit(1)
                Spacer()
                Button(intent: UndoCompleteIntent()) {
                    Text("撤销")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("撤销完成")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        } else {
            HStack(spacing: 8) {
                Button(intent: ToggleCompletedListIntent()) {
                    HStack(spacing: 6) {
                        Text("已办 \(payload.completedCount)")
                        if let title = payload.completedTitles.first {
                            Image(systemName: "checkmark.circle.fill")
                            Text(title)
                                .strikethrough()
                                .lineLimit(1)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看已办")
                Spacer()
                if payload.skippedCount > 0 {
                    Button(intent: ToggleSkippedListIntent()) {
                        Text("跳过 \(payload.skippedCount)")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("查看已跳过")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var backToPendingLabel: some View {
        HStack {
            Text("返回待办")
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var pendingList: some View {
        let start = pendingStart
        let pageSize = pendingPageSize
        let end = min(start + pageSize, payload.pendingTitles.count)
        ForEach(start..<end, id: \.self) { index in
            pendingRow(
                payload.pendingTitles[index],
                time: timeText(at: index),
                current: index == 0 && start == 0,
                pinned: pendingPinned(at: index),
                reminderID: reminderID(at: index)
            )
        }
        hiddenCountControls(
            start: start,
            stored: payload.pendingTitles.count,
            total: payload.pendingTitles.count,
            pageSize: pageSize
        )
    }

    @ViewBuilder
    private var skippedList: some View {
        if payload.skippedTitles.isEmpty {
            Text("今天没有跳过的待办")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            let start = skippedStart
            let end = min(start + LockScreenListPage.visibleCount, payload.skippedTitles.count)
            ForEach(start..<end, id: \.self) { index in
                skippedRow(
                    payload.skippedTitles[index],
                    reminderID: skippedID(at: index)
                )
            }
            hiddenCountControls(
                start: start,
                stored: payload.skippedTitles.count,
                total: payload.skippedCount,
                pageSize: LockScreenListPage.visibleCount
            )
        }
    }

    @ViewBuilder
    private var completedList: some View {
        if payload.completedTitles.isEmpty {
            Text("今天还没有完成的待办")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            let start = completedStart
            let end = min(start + LockScreenListPage.visibleCount, payload.completedTitles.count)
            ForEach(start..<end, id: \.self) { index in
                completedRow(
                    payload.completedTitles[index],
                    time: completedTime(at: index),
                    reminderID: completedID(at: index),
                    index: index
                )
            }
            hiddenCountControls(
                start: start,
                stored: payload.completedTitles.count,
                total: payload.completedCount,
                pageSize: LockScreenListPage.visibleCount
            )
        }
    }

    @ViewBuilder
    private func hiddenCountControls(start: Int, stored: Int, total: Int, pageSize: Int) -> some View {
        let hidden = max(total - start - pageSize, 0)
        let canAdvance = start + pageSize < stored
        if start > 0 || hidden > 0 {
            HStack {
                if start > 0 {
                    Button(intent: ShiftLockScreenListIntent(delta: -1)) {
                        Text("回到前面")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("回到前面")
                }
                Spacer()
                if hidden > 0, canAdvance {
                    Button(intent: ShiftLockScreenListIntent(delta: 1)) {
                        Text("还有 \(hidden) 项")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("还有 \(hidden) 项")
                } else if hidden > 0 {
                    Text("还有 \(hidden) 项")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func pendingRow(_ title: String, time: String, current: Bool, pinned: Bool, reminderID: String?) -> some View {
        HStack(alignment: current ? .top : .center, spacing: 8) {
            completeControl(title: title, current: current, reminderID: reminderID)
            if current {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("当前任务")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.7))
                        Spacer(minLength: 4)
                        rowActions(title: title, time: time, pinned: pinned, reminderID: reminderID)
                    }
                    Text(title)
                        .font(.body.weight(.semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text(title)
                    .font(.subheadline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                rowActions(title: title, time: time, pinned: pinned, reminderID: reminderID)
            }
        }
        .padding(.vertical, current ? 5 : 2)
        .padding(.horizontal, 6)
        .background(current ? Color.white.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private func completeControl(title: String, current: Bool, reminderID: String?) -> some View {
        if let reminderID {
            Button(intent: CompleteReminderIntent(reminderID: reminderID)) {
                Image(systemName: current ? "largecircle.fill.circle" : "circle")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("完成\(title)")
        } else {
            Image(systemName: current ? "largecircle.fill.circle" : "circle")
                .font(.caption)
        }
    }

    @ViewBuilder
    private func rowActions(title: String, time: String, pinned: Bool, reminderID: String?) -> some View {
        if !time.isEmpty {
            Text(time)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
        }
        if let reminderID {
            Button(intent: PinReminderIntent(reminderID: reminderID)) {
                Image(systemName: pinned ? "pin.fill" : "pin")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(pinned ? "取消置顶\(title)" : "置顶\(title)")
        }
        if let reminderID {
            Button(intent: SkipReminderIntent(reminderID: reminderID)) {
                Text("跳过")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("今天先跳过\(title)")
        }
    }

    private func timeText(at index: Int) -> String {
        guard live.pendingTimes.indices.contains(index) else { return "" }
        return live.pendingTimes[index]
    }

    private func reminderID(at index: Int) -> String? {
        guard payload.pendingIDs.indices.contains(index) else { return nil }
        return payload.pendingIDs[index]
    }

    private func pendingPinned(at index: Int) -> Bool {
        guard payload.pendingPinned.indices.contains(index) else { return false }
        return payload.pendingPinned[index]
    }

    private func completedID(at index: Int) -> String? {
        guard payload.completedIDs.indices.contains(index) else { return nil }
        return payload.completedIDs[index]
    }

    private func skippedID(at index: Int) -> String? {
        guard payload.skippedIDs.indices.contains(index) else { return nil }
        return payload.skippedIDs[index]
    }

    @ViewBuilder
    private func skippedRow(_ title: String, reminderID: String?) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.subheadline)
                .lineLimit(1)
            Spacer()
            if let reminderID {
                Button(intent: UnskipReminderIntent(reminderID: reminderID)) {
                    Text("恢复")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("恢复\(title)")
            }
        }
        .foregroundStyle(.white.opacity(0.85))
    }

    private func completedTime(at index: Int) -> String {
        guard live.completedTimes.indices.contains(index) else { return "" }
        return live.completedTimes[index]
    }

    @ViewBuilder
    private func completedRow(_ title: String, time: String, reminderID: String?, index: Int) -> some View {
        let label = HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption)
            Text(title)
                .font(.subheadline)
                .strikethrough()
                .lineLimit(1)
            Spacer()
            if !time.isEmpty {
                Text(time)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .foregroundStyle(.white.opacity(0.85))

        if let reminderID {
            Button(intent: ReopenReminderIntent(reminderID: reminderID)) {
                label
            }
            .buttonStyle(.plain)
            .accessibilityLabel("重新打开\(title)")
            .accessibilityHint("第 \(index + 1) 条")
        } else {
            label
        }
    }
}
