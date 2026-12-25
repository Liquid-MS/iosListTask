import Foundation

struct LockScreenListState: Codable, Equatable {
    var showsCompleted = false
    var showsSkipped = false
    var listOffset = 0
}

final class AppConfig {
    static let shared = AppConfig()
    static let suiteName = "group.com.liquid.LockScreenTasks"

    private let defaults: UserDefaults

    private init() {
        defaults = UserDefaults(suiteName: Self.suiteName) ?? .standard
        migrateLegacyDefaultsIfNeeded()
    }

    private func migrateLegacyDefaultsIfNeeded() {
        guard defaults.stringArray(forKey: "selectedListIDs") == nil else { return }
        let legacyURL = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Preferences/\(Self.suiteName).plist")
        guard let legacy = NSDictionary(contentsOf: legacyURL) as? [String: Any] else { return }
        for (key, value) in legacy where defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
        }
    }

    var selectedListIDs: [String] {
        get { defaults.stringArray(forKey: "selectedListIDs") ?? [] }
        set { defaults.set(newValue, forKey: "selectedListIDs") }
    }

    var inboxListID: String? {
        get { defaults.string(forKey: "inboxListID") }
        set { defaults.set(newValue, forKey: "inboxListID") }
    }

    var pinnedIDs: [String] {
        get { defaults.stringArray(forKey: "pinnedIDs") ?? [] }
        set { defaults.set(newValue, forKey: "pinnedIDs") }
    }

    var activitySchema: Int {
        get { defaults.integer(forKey: "activitySchema") }
        set { defaults.set(newValue, forKey: "activitySchema") }
    }

    var shouldBeginAdd: Bool {
        get { defaults.bool(forKey: "shouldBeginAdd") }
        set { defaults.set(newValue, forKey: "shouldBeginAdd") }
    }

    func consumeBeginAdd() -> Bool {
        guard shouldBeginAdd else { return false }
        shouldBeginAdd = false
        return true
    }

    var countOnlyListIDs: [String] {
        get { defaults.stringArray(forKey: "countOnlyListIDs") ?? [] }
        set { defaults.set(newValue, forKey: "countOnlyListIDs") }
    }

    var countOnlyAll: Bool {
        get { defaults.bool(forKey: "countOnlyAll") }
        set { defaults.set(newValue, forKey: "countOnlyAll") }
    }

    static let undoDuration: TimeInterval = 30

    var undoCompleteID: String? {
        get { defaults.string(forKey: "undoCompleteID") }
        set { defaults.set(newValue, forKey: "undoCompleteID") }
    }

    var undoCompleteTitle: String? {
        get { defaults.string(forKey: "undoCompleteTitle") }
        set { defaults.set(newValue, forKey: "undoCompleteTitle") }
    }

    var undoCompleteAt: Date? {
        get { defaults.object(forKey: "undoCompleteAt") as? Date }
        set { defaults.set(newValue, forKey: "undoCompleteAt") }
    }

    func rememberUndo(id: String, title: String?) {
        undoCompleteID = id
        undoCompleteTitle = title
        undoCompleteAt = Date()
        UndoExpiryScheduler.schedule()
    }

    func clearUndo() {
        undoCompleteID = nil
        undoCompleteTitle = nil
        undoCompleteAt = nil
    }

    func isUndoAvailable(now: Date = Date()) -> Bool {
        guard undoCompleteID != nil, let started = undoCompleteAt else { return false }
        return now.timeIntervalSince(started) < Self.undoDuration
    }

    @discardableResult
    func expireUndoIfNeeded(now: Date = Date()) -> Bool {
        guard undoCompleteID != nil else { return false }
        guard isUndoAvailable(now: now) == false else { return false }
        clearUndo()
        return true
    }

    var rowLimit: Int {
        get {
            let value = defaults.integer(forKey: "rowLimit")
            return value == 0 ? 4 : min(max(value, 3), 5)
        }
        set { defaults.set(min(max(newValue, 3), 5), forKey: "rowLimit") }
    }

    var verticalOffset: Double {
        get { defaults.object(forKey: "verticalOffset") as? Double ?? 12 }
        set { defaults.set(newValue, forKey: "verticalOffset") }
    }

    var capturedIDs: [String] {
        get {
            let day = defaults.string(forKey: "capturedDay")
            let today = Self.dayStamp(Date())
            guard day == today else { return [] }
            return defaults.stringArray(forKey: "capturedIDs") ?? []
        }
        set {
            defaults.set(Self.dayStamp(Date()), forKey: "capturedDay")
            defaults.set(newValue, forKey: "capturedIDs")
        }
    }

    var skippedIDs: [String] {
        get {
            let day = defaults.string(forKey: "skippedDay")
            let today = Self.dayStamp(Date())
            guard day == today else { return [] }
            return defaults.stringArray(forKey: "skippedIDs") ?? []
        }
        set {
            defaults.set(Self.dayStamp(Date()), forKey: "skippedDay")
            defaults.set(newValue, forKey: "skippedIDs")
        }
    }

    var snapshot: WallpaperSnapshot? {
        get {
            guard let data = defaults.data(forKey: "snapshot") else { return nil }
            return try? JSONDecoder().decode(WallpaperSnapshot.self, from: data)
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: "snapshot")
        }
    }

    var lastError: String? {
        get { defaults.string(forKey: "lastError") }
        set { defaults.set(newValue, forKey: "lastError") }
    }

    var lockScreenListState: LockScreenListState {
        get {
            guard let data = sharedData(named: "lock-screen-list.json") ?? defaults.data(forKey: "lockScreenListState"),
                  let state = try? JSONDecoder().decode(LockScreenListState.self, from: data) else {
                return LockScreenListState()
            }
            return state
        }
        set {
            let data = try? JSONEncoder().encode(newValue)
            defaults.set(data, forKey: "lockScreenListState")
            writeSharedData(data, named: "lock-screen-list.json")
        }
    }

    var widgetPayload: WidgetPayload? {
        get {
            guard let data = sharedData(named: "widget-payload.json") ?? defaults.data(forKey: "widgetPayload") else {
                return nil
            }
            return try? JSONDecoder().decode(WidgetPayload.self, from: data)
        }
        set {
            let data = newValue.flatMap { try? JSONEncoder().encode($0) }
            defaults.set(data, forKey: "widgetPayload")
            writeSharedData(data, named: "widget-payload.json")
        }
    }

    func saveWidgetPayload(from board: TodayBoard?, error: String?) {
        var payload = WidgetPayload.make(
            board: board,
            error: error,
            countOnlyListIDs: Set(countOnlyListIDs),
            countOnlyAll: countOnlyAll
        )
        expireUndoIfNeeded()
        payload.undoCompleteID = undoCompleteID
        payload.undoCompleteTitle = undoCompleteTitle
        payload.undoCompleteAt = undoCompleteAt
        widgetPayload = payload
    }

    private func sharedData(named name: String) -> Data? {
        guard let url = Self.groupFile(named: name) else { return nil }
        return try? Data(contentsOf: url)
    }

    private func writeSharedData(_ data: Data?, named name: String) {
        guard let url = Self.groupFile(named: name) else { return }
        if let data {
            try? data.write(to: url, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func groupFile(named name: String) -> URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: suiteName)?
            .appendingPathComponent(name)
    }

    func togglePin(_ id: String) {
        var ids = pinnedIDs
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
        } else {
            ids.append(id)
        }
        pinnedIDs = ids
    }

    func skipToday(_ id: String) {
        var ids = skippedIDs
        if !ids.contains(id) { ids.append(id) }
        skippedIDs = ids
    }

    func unskip(_ id: String) {
        skippedIDs = skippedIDs.filter { $0 != id }
    }

    func rememberCapture(_ id: String) {
        var ids = capturedIDs
        if !ids.contains(id) { ids.append(id) }
        capturedIDs = ids
    }

    private static func dayStamp(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}

enum UndoExpiryScheduler {
    private static var task: Task<Void, Never>?

    static func schedule() {
        task?.cancel()
        task = Task {
            try? await Task.sleep(for: .seconds(AppConfig.undoDuration))
            guard Task.isCancelled == false else { return }
            guard AppConfig.shared.expireUndoIfNeeded() else { return }
            await TodayActivityController.refreshFromStore()
        }
    }
}

enum LockScreenRefresh {
    static let darwinName = CFNotificationName("com.liquid.LockScreenTasks.refresh" as CFString)
    private static var observing = false

    static func post() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            darwinName,
            nil,
            nil,
            true
        )
    }

    static func startObserving() {
        guard observing == false else { return }
        observing = true
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            { _, _, _, _, _ in
                Task { @MainActor in
                    await TodayActivityController.refreshFromStore(reloadWidgets: false)
                }
            },
            darwinName.rawValue,
            nil,
            .deliverImmediately
        )
    }
}
