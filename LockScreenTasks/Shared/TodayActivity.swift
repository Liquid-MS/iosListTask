import ActivityKit
import AppIntents
import Foundation
import WidgetKit

struct TodayActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var payload: WidgetPayload
        var showsCompleted: Bool
        var showsSkipped: Bool
        var listOffset: Int

        init(payload: WidgetPayload, showsCompleted: Bool = false, showsSkipped: Bool = false, listOffset: Int = 0) {
            self.payload = payload
            self.showsCompleted = showsCompleted
            self.showsSkipped = showsSkipped
            self.listOffset = listOffset
        }

        enum CodingKeys: String, CodingKey {
            case payload, showsCompleted, showsSkipped, listOffset
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            payload = try container.decode(WidgetPayload.self, forKey: .payload)
            showsCompleted = try container.decodeIfPresent(Bool.self, forKey: .showsCompleted) ?? false
            showsSkipped = try container.decodeIfPresent(Bool.self, forKey: .showsSkipped) ?? false
            listOffset = try container.decodeIfPresent(Int.self, forKey: .listOffset) ?? 0
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(payload, forKey: .payload)
            try container.encode(showsCompleted, forKey: .showsCompleted)
            try container.encode(showsSkipped, forKey: .showsSkipped)
            try container.encode(listOffset, forKey: .listOffset)
        }

        func clamped() -> ContentState {
            var next = self
            let count: Int
            let pageSize: Int
            if showsSkipped {
                count = payload.skippedTitles.count
                pageSize = LockScreenListPage.visibleCount
            } else if showsCompleted {
                count = payload.completedTitles.count
                pageSize = LockScreenListPage.visibleCount
            } else {
                count = payload.pendingTitles.count
                pageSize = LockScreenListPage.pageSize(for: count, compactWhenOverflow: true)
            }
            next.listOffset = LockScreenListPage.clampedOffset(listOffset, count: count, pageSize: pageSize)
            return next
        }
    }

    var name: String
}

enum TodayActivityController {
    private static let currentSchema = 5

    @MainActor
    static func sync(payload: WidgetPayload) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if AppConfig.shared.activitySchema < currentSchema {
            await endAll()
            AppConfig.shared.activitySchema = currentSchema
        }
        let live = payload.refreshingLabels()
        if let activity = Activity<TodayActivityAttributes>.activities.first {
            var page = AppConfig.shared.lockScreenListState
            if page.showsSkipped && live.skippedCount == 0 {
                page.showsSkipped = false
                page.listOffset = 0
            }
            if page.showsCompleted && live.completedCount == 0 {
                page.showsCompleted = false
                page.listOffset = 0
            }
            let state = TodayActivityAttributes.ContentState(
                payload: live,
                showsCompleted: page.showsCompleted,
                showsSkipped: page.showsSkipped,
                listOffset: page.listOffset
            ).clamped()
            AppConfig.shared.lockScreenListState = LockScreenListState(
                showsCompleted: state.showsCompleted,
                showsSkipped: state.showsSkipped,
                listOffset: state.listOffset
            )
            await activity.update(ActivityContent(state: state, staleDate: Self.staleDate(for: live)))
            return
        }
        AppConfig.shared.lockScreenListState = LockScreenListState()
        await request(TodayActivityAttributes.ContentState(payload: live))
    }

    @MainActor
    static func toggleCompletedList() async {
        guard let activity = Activity<TodayActivityAttributes>.activities.first else { return }
        var page = AppConfig.shared.lockScreenListState
        page.showsCompleted.toggle()
        page.showsSkipped = false
        page.listOffset = 0
        await publish(page, payload: activity.content.state.payload, on: activity)
    }

    @MainActor
    static func toggleSkippedList() async {
        guard let activity = Activity<TodayActivityAttributes>.activities.first else { return }
        var page = AppConfig.shared.lockScreenListState
        page.showsSkipped.toggle()
        page.showsCompleted = false
        page.listOffset = 0
        await publish(page, payload: activity.content.state.payload, on: activity)
    }

    @MainActor
    static func shiftVisibleList(by delta: Int) async {
        guard let activity = Activity<TodayActivityAttributes>.activities.first else { return }
        var page = AppConfig.shared.lockScreenListState
        let payload = AppConfig.shared.widgetPayload ?? activity.content.state.payload
        let count: Int
        let pageSize: Int
        if page.showsSkipped {
            count = payload.skippedTitles.count
            pageSize = LockScreenListPage.visibleCount
        } else if page.showsCompleted {
            count = payload.completedTitles.count
            pageSize = LockScreenListPage.visibleCount
        } else {
            count = payload.pendingTitles.count
            pageSize = LockScreenListPage.pageSize(for: count, compactWhenOverflow: true)
        }
        page.listOffset += delta * pageSize
        await publish(page, payload: payload, on: activity)
    }

    @MainActor
    private static func publish(
        _ page: LockScreenListState,
        payload: WidgetPayload,
        on activity: Activity<TodayActivityAttributes>
    ) async {
        let state = TodayActivityAttributes.ContentState(
            payload: payload,
            showsCompleted: page.showsCompleted,
            showsSkipped: page.showsSkipped,
            listOffset: page.listOffset
        ).clamped()
        AppConfig.shared.lockScreenListState = LockScreenListState(
            showsCompleted: state.showsCompleted,
            showsSkipped: state.showsSkipped,
            listOffset: state.listOffset
        )
        let staleDate = activity.content.staleDate ?? Self.staleDate(for: state.payload)
        await activity.update(
            ActivityContent(state: state, staleDate: staleDate, relevanceScore: 100),
            alertConfiguration: AlertConfiguration(
                title: "锁屏任务",
                body: "列表已更新",
                sound: .named("Silent.wav")
            )
        )
    }

    @MainActor
    private static func endAll() async {
        for activity in Activity<TodayActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    @MainActor
    private static func request(_ state: TodayActivityAttributes.ContentState) async {
        _ = try? Activity.request(
            attributes: TodayActivityAttributes(name: "今日待办"),
            content: ActivityContent(state: state, staleDate: Self.staleDate(for: state.payload)),
            pushType: nil
        )
    }

    @MainActor
    static func resetListOffset() async {
        guard let activity = Activity<TodayActivityAttributes>.activities.first else { return }
        var page = AppConfig.shared.lockScreenListState
        page.listOffset = 0
        await publish(page, payload: activity.content.state.payload, on: activity)
    }

    @MainActor
    static func refreshFromStore(reloadWidgets: Bool = true) async {
        do {
            let board = try await RemindersStore.shared.loadBoard()
            AppConfig.shared.saveWidgetPayload(from: board, error: AppConfig.shared.lastError)
        } catch {
            AppConfig.shared.saveWidgetPayload(from: nil, error: error.localizedDescription)
        }
        if let payload = AppConfig.shared.widgetPayload {
            await sync(payload: payload)
        }
        if reloadWidgets {
            WidgetCenter.shared.reloadTimelines(ofKind: "com.liquid.LockScreenTasks.today")
        }
    }

    private static func staleDate(for payload: WidgetPayload, now: Date = Date()) -> Date {
        var next = min(payload.nextLabelRefresh(now: now), now.addingTimeInterval(15 * 60))
        if payload.isUndoAvailable(now: now), let started = payload.undoCompleteAt {
            next = min(next, started.addingTimeInterval(AppConfig.undoDuration))
        }
        return next
    }

}

struct ToggleCompletedListIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "查看已办"
    static var description = IntentDescription("在锁屏卡片上展开或收起今日已办。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await TodayActivityController.toggleCompletedList()
        return .result(dialog: IntentDialog(""))
    }
}

struct ToggleSkippedListIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "查看已跳过"
    static var description = IntentDescription("在锁屏卡片上展开或收起今天先跳过的待办。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await TodayActivityController.toggleSkippedList()
        return .result(dialog: IntentDialog(""))
    }
}

struct UnskipReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "恢复跳过"
    static var description = IntentDescription("把今天先跳过的这一条重新放回锁屏。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "待办")
    var reminderID: String

    init() {
        reminderID = ""
    }

    init(reminderID: String) {
        self.reminderID = reminderID
    }

    func perform() async throws -> some IntentResult {
        AppConfig.shared.unskip(reminderID)
        await TodayActivityController.refreshFromStore()
        return .result()
    }
}

struct ShiftLockScreenListIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "查看隐藏条目"
    static var description = IntentDescription("在锁屏卡片上展开或收回被隐藏的条目。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "方向")
    var delta: Int

    init() {
        delta = 1
    }

    init(delta: Int) {
        self.delta = delta
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await TodayActivityController.shiftVisibleList(by: delta)
        return .result(dialog: IntentDialog(""))
    }
}

struct OpenAddReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "添加待办"
    static var description = IntentDescription("打开今日页并开始添加一条待办。")
    static var openAppWhenRun = true
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        AppConfig.shared.shouldBeginAdd = true
        return .result()
    }
}

struct CompleteReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "完成待办"
    static var description = IntentDescription("完成锁屏卡片上的这一条待办。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "待办")
    var reminderID: String

    init() {
        reminderID = ""
    }

    init(reminderID: String) {
        self.reminderID = reminderID
    }

    func perform() async throws -> some IntentResult {
        do {
            try await RemindersStore.shared.requestAccess()
            let title = try await RemindersStore.shared.completeVisible(id: reminderID)
            AppConfig.shared.rememberUndo(id: reminderID, title: title)
            AppConfig.shared.lastError = nil
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
        }
        await TodayActivityController.refreshFromStore()
        return .result()
    }
}

struct UndoCompleteIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "撤销完成"
    static var description = IntentDescription("把刚刚完成的这一条重新打开。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        guard AppConfig.shared.isUndoAvailable(), let reminderID = AppConfig.shared.undoCompleteID else {
            AppConfig.shared.expireUndoIfNeeded()
            await TodayActivityController.refreshFromStore()
            return .result()
        }
        do {
            try await RemindersStore.shared.requestAccess()
            _ = try await RemindersStore.shared.reopenVisible(id: reminderID)
            AppConfig.shared.clearUndo()
            AppConfig.shared.lastError = nil
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
        }
        await TodayActivityController.refreshFromStore()
        return .result()
    }
}

struct PinReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "置顶待办"
    static var description = IntentDescription("把锁屏卡片上的这一条置顶或取消置顶。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "待办")
    var reminderID: String

    init() {
        reminderID = ""
    }

    init(reminderID: String) {
        self.reminderID = reminderID
    }

    func perform() async throws -> some IntentResult {
        do {
            try await RemindersStore.shared.requestAccess()
            _ = try await RemindersStore.shared.pinVisible(id: reminderID)
            AppConfig.shared.lastError = nil
            await TodayActivityController.resetListOffset()
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
        }
        await TodayActivityController.refreshFromStore()
        return .result()
    }
}

struct SkipReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "今天先跳过"
    static var description = IntentDescription("把锁屏卡片上的这一条今天先跳过。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "待办")
    var reminderID: String

    init() {
        reminderID = ""
    }

    init(reminderID: String) {
        self.reminderID = reminderID
    }

    func perform() async throws -> some IntentResult {
        do {
            try await RemindersStore.shared.requestAccess()
            _ = try await RemindersStore.shared.skipVisible(id: reminderID)
            AppConfig.shared.lastError = nil
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
        }
        await TodayActivityController.refreshFromStore()
        return .result()
    }
}

struct ReopenReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "重新打开"
    static var description = IntentDescription("把锁屏已办列表里的这一条重新打开。")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "待办")
    var reminderID: String

    init() {
        reminderID = ""
    }

    init(reminderID: String) {
        self.reminderID = reminderID
    }

    func perform() async throws -> some IntentResult {
        do {
            try await RemindersStore.shared.requestAccess()
            _ = try await RemindersStore.shared.reopenVisible(id: reminderID)
            if AppConfig.shared.undoCompleteID == reminderID {
                AppConfig.shared.clearUndo()
            }
            AppConfig.shared.lastError = nil
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
        }
        await TodayActivityController.refreshFromStore()
        return .result()
    }
}
