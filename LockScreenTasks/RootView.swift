import ActivityKit
import EventKit
import SwiftUI
import WidgetKit

struct RootView: View {
    @State private var model = AppModel()
    @State private var tab = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $tab) {
            TodayScreen(model: model)
                .tabItem { Label("今日", systemImage: "checklist") }
                .tag(0)
            ListsScreen(model: model)
                .tabItem { Label("列表", systemImage: "list.bullet") }
                .tag(1)
            SetupScreen(model: model)
                .tabItem { Label("锁屏", systemImage: "lock") }
                .tag(2)
        }
        .task {
            LockScreenRefresh.startObserving()
            guard scenePhase == .active else { return }
            await model.bootstrap()
            consumePendingAdd()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                consumePendingAdd()
                Task {
                    if model.board == nil {
                        await model.bootstrap()
                    } else {
                        await model.reload()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            Task {
                if scenePhase == .active {
                    await model.reload()
                } else {
                    await TodayActivityController.refreshFromStore(reloadWidgets: false)
                }
            }
        }
    }

    private func consumePendingAdd() {
        guard AppConfig.shared.consumeBeginAdd() else { return }
        tab = 0
        model.beginAdd()
    }
}

@MainActor
@Observable
final class AppModel {
    var authorization = EKEventStore.authorizationStatus(for: .reminder)
    var lists: [ListOption] = []
    var board: TodayBoard?
    var message: String?
    var notice: String?
    var selectedListIDs: [String] = AppConfig.shared.selectedListIDs
    var inboxListID: String? = AppConfig.shared.inboxListID
    var pinnedIDs: [String] = AppConfig.shared.pinnedIDs
    var countOnlyListIDs: [String] = AppConfig.shared.countOnlyListIDs
    var countOnlyAll = AppConfig.shared.countOnlyAll
    var rowLimit = AppConfig.shared.rowLimit
    var verticalOffset = AppConfig.shared.verticalOffset
    var isAdding = false
    var editingID: String?
    var showCompleted = false
    var undoCompleteID: String?
    var undoCompleteTitle: String?
    private var reloadGeneration = 0

    var needsPermission: Bool { authorization != .fullAccess }

    func bootstrap() async {
        authorization = RemindersStore.shared.authorization
        guard authorization == .fullAccess else { return }
        await reload()
    }

    func requestAccess() async {
        do {
            try await RemindersStore.shared.requestAccess()
            authorization = .fullAccess
            await reload()
        } catch {
            authorization = RemindersStore.shared.authorization
            message = error.localizedDescription
        }
    }

    func reload() async {
        AppConfig.shared.expireUndoIfNeeded()
        reloadGeneration += 1
        let generation = reloadGeneration
        let nextLists = RemindersStore.shared.lists()
        if lists != nextLists { lists = nextLists }
        if selectedListIDs != AppConfig.shared.selectedListIDs {
            selectedListIDs = AppConfig.shared.selectedListIDs
        }
        if pinnedIDs != AppConfig.shared.pinnedIDs {
            pinnedIDs = AppConfig.shared.pinnedIDs
        }
        if countOnlyAll != AppConfig.shared.countOnlyAll {
            countOnlyAll = AppConfig.shared.countOnlyAll
        }
        if undoCompleteID != AppConfig.shared.undoCompleteID {
            undoCompleteID = AppConfig.shared.undoCompleteID
            undoCompleteTitle = AppConfig.shared.undoCompleteTitle
        }
        let previousPayload = AppConfig.shared.widgetPayload
        do {
            let next = try await RemindersStore.shared.loadBoard()
            guard generation == reloadGeneration else { return }
            board = next
            let nextMessage = AppConfig.shared.lastError
            if message != nextMessage { message = nextMessage }
            AppConfig.shared.saveWidgetPayload(from: next, error: AppConfig.shared.lastError)
            AppConfig.shared.lastError = nil
        } catch {
            guard generation == reloadGeneration else { return }
            board = nil
            message = error.localizedDescription
            AppConfig.shared.saveWidgetPayload(from: nil, error: error.localizedDescription)
        }
        guard generation == reloadGeneration else { return }
        if let payload = AppConfig.shared.widgetPayload {
            let activityMissing = Activity<TodayActivityAttributes>.activities.isEmpty
            if activityMissing || payload.hasSameDisplay(as: previousPayload) == false {
                await TodayActivityController.sync(payload: payload)
                WidgetCenter.shared.reloadTimelines(ofKind: "com.liquid.LockScreenTasks.today")
            }
        }
    }

    func toggleList(_ id: String) {
        if let index = selectedListIDs.firstIndex(of: id) {
            selectedListIDs.remove(at: index)
        } else {
            selectedListIDs.append(id)
        }
        AppConfig.shared.selectedListIDs = selectedListIDs
        if inboxListID == nil { inboxListID = selectedListIDs.first }
        AppConfig.shared.inboxListID = inboxListID
        Task { await reload() }
    }

    func toggleCountOnly(_ id: String) {
        if let index = countOnlyListIDs.firstIndex(of: id) {
            countOnlyListIDs.remove(at: index)
        } else {
            countOnlyListIDs.append(id)
        }
        AppConfig.shared.countOnlyListIDs = countOnlyListIDs
        Task { await reload() }
    }

    func setCountOnlyAll(_ enabled: Bool) {
        guard countOnlyAll != enabled else { return }
        countOnlyAll = enabled
        AppConfig.shared.countOnlyAll = enabled
        Task { await reload() }
    }

    func togglePin(_ id: String) {
        AppConfig.shared.togglePin(id)
        pinnedIDs = AppConfig.shared.pinnedIDs
        Task { await reload() }
    }

    func skipToday(_ id: String) {
        AppConfig.shared.skipToday(id)
        Task { await reload() }
    }

    func unskip(_ id: String) {
        AppConfig.shared.unskip(id)
        Task { await reload() }
    }

    func complete(_ id: String) {
        let title = board?.entries.first(where: { $0.item.id == id })?.item.title
        Task {
            do {
                _ = try await RemindersStore.shared.completeVisible(id: id)
                AppConfig.shared.lastError = nil
                AppConfig.shared.rememberUndo(id: id, title: title)
                undoCompleteID = id
                undoCompleteTitle = title
                await reload()
            } catch {
                message = error.localizedDescription
            }
        }
    }

    func undoComplete() {
        guard AppConfig.shared.isUndoAvailable(), let id = undoCompleteID else {
            AppConfig.shared.expireUndoIfNeeded()
            undoCompleteID = nil
            undoCompleteTitle = nil
            Task { await reload() }
            return
        }
        undoCompleteID = nil
        undoCompleteTitle = nil
        AppConfig.shared.clearUndo()
        reopen(id)
    }

    func completeCurrent() async {
        do {
            _ = try await RemindersStore.shared.completeCurrentTask()
            await reload()
        } catch {
            message = error.localizedDescription
        }
    }

    func beginAdd() {
        editingID = nil
        isAdding = true
        notice = nil
    }

    func addDraft(_ title: String, due: Date?, hasTime: Bool) async {
        do {
            _ = try RemindersStore.shared.addToInbox(title: title, due: due, hasTime: hasTime)
            isAdding = false
            if let due, Calendar.current.startOfDay(for: due) > Calendar.current.startOfDay(for: Date()) {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "zh_CN")
                formatter.dateFormat = "M月d日"
                notice = "已记下，\(formatter.string(from: due))会出现在今日列表。"
            } else {
                notice = nil
            }
            await reload()
        } catch {
            message = error.localizedDescription
        }
    }

    func beginEdit(_ item: ReminderItem) {
        isAdding = false
        editingID = item.id
    }

    func commitEdit(_ title: String) {
        guard let id = editingID else { return }
        do {
            try RemindersStore.shared.rename(id: id, title: title)
            editingID = nil
            Task { await reload() }
        } catch {
            message = error.localizedDescription
        }
    }

    func reopen(_ id: String) {
        Task {
            do {
                _ = try await RemindersStore.shared.reopenVisible(id: id)
                AppConfig.shared.lastError = nil
                if undoCompleteID == id {
                    undoCompleteID = nil
                    undoCompleteTitle = nil
                    AppConfig.shared.clearUndo()
                }
                await reload()
            } catch {
                message = error.localizedDescription
                await reload()
            }
        }
    }

    func saveLayout() {
        AppConfig.shared.rowLimit = rowLimit
        AppConfig.shared.verticalOffset = verticalOffset
        AppConfig.shared.inboxListID = inboxListID
    }

    func exportPreview() async -> URL? {
        do {
            let board = try await RemindersStore.shared.loadBoard()
            let data = try WallpaperRenderer.render(
                board: board,
                rowLimit: AppConfig.shared.rowLimit,
                offset: AppConfig.shared.verticalOffset,
                countOnlyListIDs: Set(AppConfig.shared.countOnlyListIDs)
            )
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("lock-screen.png")
            try data.write(to: url, options: .atomic)
            let signature = TodayRules.signature(
                board: board,
                rowLimit: AppConfig.shared.rowLimit,
                offset: AppConfig.shared.verticalOffset
            )
            AppConfig.shared.snapshot = WallpaperSnapshot(
                id: UUID().uuidString,
                currentTaskID: board.current?.item.id,
                generatedAt: board.generatedAt,
                applied: false,
                signature: signature
            )
            message = "已生成壁纸。用快捷指令设为锁屏后，再点确认。"
            return url
        } catch {
            message = error.localizedDescription
            return nil
        }
    }

    func confirmApplied() {
        guard var snapshot = AppConfig.shared.snapshot else {
            message = "还没有生成壁纸。"
            return
        }
        snapshot.applied = true
        AppConfig.shared.snapshot = snapshot
        message = "已确认这张壁纸。锁屏完成只会打中这张快照里的当前任务。"
    }
}
