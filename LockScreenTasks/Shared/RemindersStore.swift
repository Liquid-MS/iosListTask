import EventKit
import Foundation

enum StoreError: LocalizedError {
    case denied
    case missingList
    case missingReminder
    case snapshotMismatch
    case wallpaperNotApplied
    case emptyTitle
    case noCurrentTask
    case noLongerCompleted

    var errorDescription: String? {
        switch self {
        case .denied: return "没有提醒事项权限。请到系统设置里打开。"
        case .missingList: return "还没有选择要展示的列表。"
        case .missingReminder: return "这条任务已经不在了。请刷新后再试。"
        case .snapshotMismatch: return "锁屏上的当前任务已经变了。请先刷新，避免完成下一项。"
        case .wallpaperNotApplied: return "新壁纸还没有确认应用。请先刷新锁屏。"
        case .emptyTitle: return "标题是空的，没有保存。"
        case .noCurrentTask: return "今天没有可完成的当前任务。"
        case .noLongerCompleted: return "这条已经不是今日已完成。请刷新后再试。"
        }
    }
}

final class RemindersStore {
    static let shared = RemindersStore()
    private let store = EKEventStore()

    var authorization: EKAuthorizationStatus {
        EKEventStore.authorizationStatus(for: .reminder)
    }

    func requestAccess() async throws {
        let granted = try await store.requestFullAccessToReminders()
        if !granted { throw StoreError.denied }
    }

    func lists() -> [ListOption] {
        store.calendars(for: .reminder).map { ListOption(id: $0.calendarIdentifier, title: $0.title) }
    }

    func loadBoard(now: Date = Date()) async throws -> TodayBoard {
        if authorization != .fullAccess { throw StoreError.denied }
        let config = AppConfig.shared
        var selected = Set(config.selectedListIDs)
        if selected.isEmpty {
            selected = Set(store.calendars(for: .reminder).map(\.calendarIdentifier))
        }
        if selected.isEmpty { throw StoreError.missingList }
        let calendars = store.calendars(for: .reminder).filter { selected.contains($0.calendarIdentifier) }
        let reminders = await fetch(calendars)
        let items = reminders.map(Self.item(from:))
        return TodayRules.board(
            items: items,
            selectedListIDs: selected,
            pinnedIDs: Set(config.pinnedIDs),
            capturedIDs: Set(config.capturedIDs),
            countOnlyListIDs: Set(config.countOnlyListIDs),
            skippedIDs: Set(config.skippedIDs),
            now: now
        )
    }

    func completeCurrentTask() async throws -> String {
        let board = try await loadBoard()
        let expectedID = AppConfig.shared.widgetPayload?.pendingIDs.first ?? board.current?.item.id
        guard let taskID = expectedID else { throw StoreError.noCurrentTask }
        guard board.current?.item.id == taskID else { throw StoreError.snapshotMismatch }
        return try completeVisible(id: taskID, board: board)
    }

    func completeVisible(id: String) async throws -> String {
        let board = try await loadBoard()
        return try completeVisible(id: id, board: board)
    }

    private func completeVisible(id: String, board: TodayBoard) throws -> String {
        guard let entry = board.entries.first(where: { $0.item.id == id }) else {
            throw StoreError.snapshotMismatch
        }
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw StoreError.missingReminder
        }
        guard !reminder.isCompleted else { throw StoreError.snapshotMismatch }
        try complete(id: id)
        return entry.item.title
    }

    func pinVisible(id: String) async throws -> String {
        let board = try await loadBoard()
        guard let entry = board.entries.first(where: { $0.item.id == id }) else {
            throw StoreError.snapshotMismatch
        }
        AppConfig.shared.togglePin(id)
        return entry.item.title
    }

    func skipVisible(id: String) async throws -> String {
        let board = try await loadBoard()
        guard let entry = board.entries.first(where: { $0.item.id == id }) else {
            throw StoreError.snapshotMismatch
        }
        AppConfig.shared.skipToday(id)
        return entry.item.title
    }

    func addToInbox(title: String, due: Date? = nil, hasTime: Bool = false) throws -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { throw StoreError.emptyTitle }
        guard let listID = AppConfig.shared.inboxListID ?? AppConfig.shared.selectedListIDs.first,
              let calendar = store.calendar(withIdentifier: listID) else {
            throw StoreError.missingList
        }
        var selected = AppConfig.shared.selectedListIDs
        if !selected.contains(listID) {
            selected.append(listID)
            AppConfig.shared.selectedListIDs = selected
        }
        let reminder = EKReminder(eventStore: store)
        reminder.title = trimmed
        reminder.calendar = calendar
        if let due {
            var components = Calendar.current.dateComponents([.year, .month, .day], from: due)
            if hasTime {
                let time = Calendar.current.dateComponents([.hour, .minute], from: due)
                components.hour = time.hour
                components.minute = time.minute
            }
            reminder.dueDateComponents = components
        }
        try store.save(reminder, commit: true)
        if due == nil {
            AppConfig.shared.rememberCapture(reminder.calendarItemIdentifier)
        }
        return reminder.calendarItemIdentifier
    }

    func complete(id: String) throws {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw StoreError.missingReminder
        }
        reminder.isCompleted = true
        reminder.completionDate = Date()
        try store.save(reminder, commit: true)
    }

    func rename(id: String, title: String) throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { throw StoreError.emptyTitle }
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw StoreError.missingReminder
        }
        reminder.title = trimmed
        try store.save(reminder, commit: true)
    }

    func reopen(id: String) async throws {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw StoreError.missingReminder
        }
        guard reminder.isCompleted else { throw StoreError.noLongerCompleted }
        if let sibling = await advancedSibling(of: reminder) {
            sibling.dueDateComponents = reminder.dueDateComponents
            try store.save(sibling, commit: false)
            try store.remove(reminder, commit: true)
            return
        }
        reminder.isCompleted = false
        reminder.completionDate = nil
        try store.save(reminder, commit: true)
    }

    func reopenVisible(id: String) async throws -> String {
        let board = try await loadBoard()
        guard let item = board.completedItems.first(where: { $0.id == id }) else {
            throw StoreError.noLongerCompleted
        }
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder, reminder.isCompleted else {
            throw StoreError.noLongerCompleted
        }
        try await reopen(id: id)
        return item.title
    }

    private func advancedSibling(of completed: EKReminder) async -> EKReminder? {
        let reminders = await fetch([completed.calendar])
        let title = completed.title ?? ""
        let completedDue = completed.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
        let candidates = reminders.filter { other in
            other.calendarItemIdentifier != completed.calendarItemIdentifier
                && !other.isCompleted
                && other.hasRecurrenceRules
                && (other.title ?? "") == title
        }
        let later = candidates.filter { other in
            guard let completedDue,
                  let due = other.dueDateComponents.flatMap({ Calendar.current.date(from: $0) }) else {
                return true
            }
            return due > completedDue
        }
        return (later.isEmpty ? candidates : later).min { lhs, rhs in
            let left = lhs.dueDateComponents.flatMap { Calendar.current.date(from: $0) } ?? .distantFuture
            let right = rhs.dueDateComponents.flatMap { Calendar.current.date(from: $0) } ?? .distantFuture
            return left < right
        }
    }

    private func fetch(_ calendars: [EKCalendar]) async -> [EKReminder] {
        guard !calendars.isEmpty else { return [] }
        return await withCheckedContinuation { continuation in
            let predicate = store.predicateForReminders(in: calendars)
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders ?? [])
            }
        }
    }

    private static func item(from reminder: EKReminder) -> ReminderItem {
        ReminderItem(
            id: reminder.calendarItemIdentifier,
            title: reminder.title ?? "",
            listID: reminder.calendar.calendarIdentifier,
            dueDate: reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) },
            dueHasTime: reminder.dueDateComponents?.hour != nil || reminder.dueDateComponents?.minute != nil,
            isCompleted: reminder.isCompleted,
            completionDate: reminder.completionDate,
            creationDate: reminder.creationDate
        )
    }
}
