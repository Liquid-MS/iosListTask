import SwiftUI
import WidgetKit

struct TodayWidgetEntry: TimelineEntry {
    let date: Date
    let payload: WidgetPayload
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayWidgetEntry {
        TodayWidgetEntry(
            date: Date(),
            payload: WidgetPayload(
                headline: "当前任务",
                detail: "下一项",
                pendingTitles: ["当前任务", "下一项"],
                pendingTimes: ["刚记下", "18:00"],
                pendingCount: 2,
                completedCount: 1,
                completedTitles: ["已完成事项"],
                showsSummary: true,
                generatedAt: Date()
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWidgetEntry) -> Void) {
        Task { completion(await loadEntry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWidgetEntry>) -> Void) {
        Task {
            let entry = await loadEntry()
            completion(Timeline(entries: [entry], policy: .after(entry.payload.nextLabelRefresh())))
        }
    }

    private func loadEntry() async -> TodayWidgetEntry {
        let now = Date()
        if let payload = AppConfig.shared.widgetPayload {
            return TodayWidgetEntry(date: now, payload: payload.refreshingLabels(now: now))
        }
        if RemindersStore.shared.authorization == .fullAccess {
            do {
                let board = try await RemindersStore.shared.loadBoard(now: now)
                AppConfig.shared.saveWidgetPayload(from: board, error: AppConfig.shared.lastError)
            } catch {
                AppConfig.shared.saveWidgetPayload(from: nil, error: error.localizedDescription)
            }
        }
        if let payload = AppConfig.shared.widgetPayload {
            return TodayWidgetEntry(date: now, payload: payload.refreshingLabels(now: now))
        }
        if RemindersStore.shared.authorization != .fullAccess {
            return TodayWidgetEntry(
                date: now,
                payload: WidgetPayload(
                    headline: "需要提醒事项权限",
                    detail: "打开 App 允许访问",
                    generatedAt: now
                )
            )
        }
        return TodayWidgetEntry(
            date: now,
            payload: WidgetPayload(
                headline: "打开 App 同步今日待办",
                detail: "同步后这里会显示待办和已办",
                generatedAt: now
            )
        )
    }
}

struct TodayWidgetView: View {
    var entry: TodayWidgetEntry

    var body: some View {
        TodayWidgetCard(payload: entry.payload, interactive: true)
            .containerBackground(.clear, for: .widget)
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.liquid.LockScreenTasks.today", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("今日待办")
        .description("在锁屏时钟下方显示今日待办、剩余数量和已办。")
        .supportedFamilies([.accessoryRectangular])
    }
}
