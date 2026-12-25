import AppIntents
import Foundation
import WidgetKit

struct RenderWallpaperIntent: AppIntent {
    static var title: LocalizedStringResource = "生成锁屏壁纸"
    static var description = IntentDescription("读取今日待办并生成锁屏图片。")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        do {
            try await RemindersStore.shared.requestAccess()
            let config = AppConfig.shared
            let board = try await RemindersStore.shared.loadBoard()
            let signature = TodayRules.signature(board: board, rowLimit: config.rowLimit, offset: config.verticalOffset)
            if let snapshot = config.snapshot, snapshot.applied, snapshot.signature == signature,
               let existing = Self.cachedPNG() {
                return .result(value: IntentFile(data: existing, filename: "lock-screen.png", type: .png))
            }
            let data = try WallpaperRenderer.render(
                board: board,
                rowLimit: config.rowLimit,
                offset: config.verticalOffset,
                countOnlyListIDs: Set(config.countOnlyListIDs)
            )
            try data.write(to: Self.cacheURL(), options: .atomic)
            config.snapshot = WallpaperSnapshot(
                id: UUID().uuidString,
                currentTaskID: board.current?.item.id,
                generatedAt: board.generatedAt,
                applied: false,
                signature: signature
            )
            config.lastError = nil
            return .result(value: IntentFile(data: data, filename: "lock-screen.png", type: .png))
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
            throw error
        }
    }

    private static func cacheURL() -> URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.suiteName)
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("lock-screen.png")
    }

    private static func cachedPNG() -> Data? {
        try? Data(contentsOf: cacheURL())
    }
}

struct ConfirmWallpaperAppliedIntent: AppIntent {
    static var title: LocalizedStringResource = "确认壁纸已应用"
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        guard var snapshot = AppConfig.shared.snapshot else {
            throw StoreError.wallpaperNotApplied
        }
        snapshot.applied = true
        AppConfig.shared.snapshot = snapshot
        return .result()
    }
}

struct CompleteCurrentTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "完成当前任务"
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            try await RemindersStore.shared.requestAccess()
            let title = try await RemindersStore.shared.completeCurrentTask()
            await TodayActivityController.refreshFromStore()
            return .result(dialog: "已完成：\(title)。")
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
            throw error
        }
    }
}

struct CompleteWidgetReminderIntent: AppIntent {
    static var title: LocalizedStringResource = "完成待办"
    static var description = IntentDescription("完成锁屏小组件上的这一条待办。")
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
        do {
            let board = try await RemindersStore.shared.loadBoard()
            AppConfig.shared.saveWidgetPayload(from: board, error: AppConfig.shared.lastError)
        } catch {
            AppConfig.shared.saveWidgetPayload(from: nil, error: error.localizedDescription)
        }
        LockScreenRefresh.post()
        return .result()
    }
}

struct AddReminderIntent: AppIntent {
    static var title: LocalizedStringResource = "快速记录"
    static var openAppWhenRun = false

    @Parameter(title: "待办")
    var titleText: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            try await RemindersStore.shared.requestAccess()
            _ = try RemindersStore.shared.addToInbox(title: titleText)
            await TodayActivityController.refreshFromStore()
            return .result(dialog: "已记下。")
        } catch {
            AppConfig.shared.lastError = error.localizedDescription
            throw error
        }
    }
}
