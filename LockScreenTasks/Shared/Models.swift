import Foundation

struct ReminderItem: Identifiable, Equatable, Codable {
    var id: String
    var title: String
    var listID: String
    var dueDate: Date?
    var dueHasTime: Bool = true
    var isCompleted: Bool
    var completionDate: Date?
    var creationDate: Date? = nil
}

enum EntryKind: String, Codable {
    case pinned
    case overdue
    case today
    case captured
}

struct TodayEntry: Identifiable, Equatable, Codable {
    var item: ReminderItem
    var kind: EntryKind
    var id: String { item.id }
}

struct TodayBoard: Equatable, Codable {
    var entries: [TodayEntry]
    var hiddenCount: Int
    var completedToday: Int
    var completedItems: [ReminderItem]
    var skippedItems: [ReminderItem]
    var generatedAt: Date

    var current: TodayEntry? { entries.first }

    init(
        entries: [TodayEntry],
        hiddenCount: Int,
        completedToday: Int,
        completedItems: [ReminderItem],
        skippedItems: [ReminderItem] = [],
        generatedAt: Date
    ) {
        self.entries = entries
        self.hiddenCount = hiddenCount
        self.completedToday = completedToday
        self.completedItems = completedItems
        self.skippedItems = skippedItems
        self.generatedAt = generatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entries = try container.decode([TodayEntry].self, forKey: .entries)
        hiddenCount = try container.decode(Int.self, forKey: .hiddenCount)
        completedToday = try container.decode(Int.self, forKey: .completedToday)
        completedItems = try container.decode([ReminderItem].self, forKey: .completedItems)
        skippedItems = try container.decodeIfPresent([ReminderItem].self, forKey: .skippedItems) ?? []
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
    }
}

enum LockScreenListPage {
    static let visibleCount = 3
    static let storedLimit = 24
    static let completedStoredLimit = 24

    static func pageSize(for count: Int, compactWhenOverflow: Bool = false) -> Int {
        if compactWhenOverflow && count > visibleCount { return 2 }
        return visibleCount
    }

    static func clampedOffset(_ offset: Int, count: Int, pageSize: Int = visibleCount) -> Int {
        guard count > pageSize else { return 0 }
        let maxStart = ((count - 1) / pageSize) * pageSize
        return min(max(offset, 0), maxStart)
    }
}

struct WidgetPayload: Codable, Equatable, Hashable {
    var headline: String
    var detail: String
    var pendingIDs: [String]
    var pendingTitles: [String]
    var pendingTimes: [String]
    var pendingPinned: [Bool]
    var pendingKinds: [EntryKind]
    var pendingDueDates: [Date?]
    var pendingDueHasTimes: [Bool]
    var pendingCreatedDates: [Date?]
    var pendingCount: Int
    var completedIDs: [String]
    var completedCount: Int
    var completedTitles: [String]
    var completedTimes: [String]
    var completedDates: [Date?]
    var skippedIDs: [String]
    var skippedTitles: [String]
    var skippedCount: Int
    var statusMessage: String?
    var showsSummary: Bool
    var generatedAt: Date
    var undoCompleteID: String?
    var undoCompleteTitle: String?
    var undoCompleteAt: Date?

    init(
        headline: String,
        detail: String,
        pendingIDs: [String] = [],
        pendingTitles: [String] = [],
        pendingTimes: [String] = [],
        pendingPinned: [Bool] = [],
        pendingKinds: [EntryKind] = [],
        pendingDueDates: [Date?] = [],
        pendingDueHasTimes: [Bool] = [],
        pendingCreatedDates: [Date?] = [],
        pendingCount: Int = 0,
        completedIDs: [String] = [],
        completedCount: Int = 0,
        completedTitles: [String] = [],
        completedTimes: [String] = [],
        completedDates: [Date?] = [],
        skippedIDs: [String] = [],
        skippedTitles: [String] = [],
        skippedCount: Int = 0,
        statusMessage: String? = nil,
        showsSummary: Bool = false,
        generatedAt: Date,
        undoCompleteID: String? = nil,
        undoCompleteTitle: String? = nil,
        undoCompleteAt: Date? = nil
    ) {
        self.headline = headline
        self.detail = detail
        self.pendingIDs = pendingIDs
        self.pendingTitles = pendingTitles
        self.pendingTimes = pendingTimes
        self.pendingPinned = pendingPinned
        self.pendingKinds = pendingKinds
        self.pendingDueDates = pendingDueDates
        self.pendingDueHasTimes = pendingDueHasTimes
        self.pendingCreatedDates = pendingCreatedDates
        self.pendingCount = pendingCount
        self.completedIDs = completedIDs
        self.completedCount = completedCount
        self.completedTitles = completedTitles
        self.completedTimes = completedTimes
        self.completedDates = completedDates
        self.skippedIDs = skippedIDs
        self.skippedTitles = skippedTitles
        self.skippedCount = skippedCount
        self.statusMessage = statusMessage
        self.showsSummary = showsSummary
        self.generatedAt = generatedAt
        self.undoCompleteID = undoCompleteID
        self.undoCompleteTitle = undoCompleteTitle
        self.undoCompleteAt = undoCompleteAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        headline = try container.decode(String.self, forKey: .headline)
        detail = try container.decode(String.self, forKey: .detail)
        pendingIDs = try container.decodeIfPresent([String].self, forKey: .pendingIDs) ?? []
        pendingTitles = try container.decodeIfPresent([String].self, forKey: .pendingTitles) ?? []
        pendingTimes = try container.decodeIfPresent([String].self, forKey: .pendingTimes) ?? []
        pendingPinned = try container.decodeIfPresent([Bool].self, forKey: .pendingPinned) ?? []
        pendingKinds = try container.decodeIfPresent([EntryKind].self, forKey: .pendingKinds) ?? []
        pendingDueDates = try container.decodeIfPresent([Date?].self, forKey: .pendingDueDates) ?? []
        pendingDueHasTimes = try container.decodeIfPresent([Bool].self, forKey: .pendingDueHasTimes) ?? []
        pendingCreatedDates = try container.decodeIfPresent([Date?].self, forKey: .pendingCreatedDates) ?? []
        pendingCount = try container.decodeIfPresent(Int.self, forKey: .pendingCount) ?? pendingTitles.count
        completedIDs = try container.decodeIfPresent([String].self, forKey: .completedIDs) ?? []
        completedCount = try container.decodeIfPresent(Int.self, forKey: .completedCount) ?? 0
        completedTitles = try container.decodeIfPresent([String].self, forKey: .completedTitles) ?? []
        completedTimes = try container.decodeIfPresent([String].self, forKey: .completedTimes) ?? []
        completedDates = try container.decodeIfPresent([Date?].self, forKey: .completedDates) ?? []
        skippedIDs = try container.decodeIfPresent([String].self, forKey: .skippedIDs) ?? []
        skippedTitles = try container.decodeIfPresent([String].self, forKey: .skippedTitles) ?? []
        skippedCount = try container.decodeIfPresent(Int.self, forKey: .skippedCount) ?? skippedTitles.count
        statusMessage = try container.decodeIfPresent(String.self, forKey: .statusMessage)
        showsSummary = try container.decodeIfPresent(Bool.self, forKey: .showsSummary) ?? false
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        undoCompleteID = try container.decodeIfPresent(String.self, forKey: .undoCompleteID)
        undoCompleteTitle = try container.decodeIfPresent(String.self, forKey: .undoCompleteTitle)
        undoCompleteAt = try container.decodeIfPresent(Date.self, forKey: .undoCompleteAt)
    }

    func isUndoAvailable(now: Date = Date()) -> Bool {
        guard undoCompleteID != nil, let started = undoCompleteAt else { return false }
        return now.timeIntervalSince(started) < AppConfig.undoDuration
    }

    static func make(
        board: TodayBoard?,
        error: String?,
        countOnlyListIDs: Set<String>,
        countOnlyAll: Bool = false
    ) -> WidgetPayload {
        if countOnlyAll {
            return countOnlyPayload(board: board, error: error, countOnlyListIDs: countOnlyListIDs)
        }
        let visible = Array(board?.entries.prefix(LockScreenListPage.storedLimit) ?? [])
        let pendingIDs = visible.map(\.item.id)
        let pendingTitles = visible.map(\.item.title)
        let pendingTimes = visible.map { TodayRules.timeLabel(for: $0, now: board?.generatedAt ?? Date()) }
        let pendingCount = (board?.entries.count ?? 0) + (board?.hiddenCount ?? 0)
        let completedVisible = (board?.completedItems ?? [])
            .filter { !countOnlyListIDs.contains($0.listID) }
        let completedStored = Array(completedVisible.prefix(LockScreenListPage.completedStoredLimit))
        let skippedVisible = (board?.skippedItems ?? [])
            .filter { !countOnlyListIDs.contains($0.listID) }
        let skippedStored = Array(skippedVisible.prefix(LockScreenListPage.storedLimit))
        let now = board?.generatedAt ?? Date()
        return WidgetPayload(
            headline: headline(board: board, error: error, countOnlyListIDs: countOnlyListIDs),
            detail: detail(board: board, error: error, countOnlyListIDs: countOnlyListIDs),
            pendingIDs: pendingIDs,
            pendingTitles: pendingTitles,
            pendingTimes: pendingTimes,
            pendingPinned: visible.map { $0.kind == .pinned },
            pendingKinds: visible.map(\.kind),
            pendingDueDates: visible.map(\.item.dueDate),
            pendingDueHasTimes: visible.map(\.item.dueHasTime),
            pendingCreatedDates: visible.map(\.item.creationDate),
            pendingCount: pendingCount,
            completedIDs: completedStored.map(\.id),
            completedCount: completedVisible.count,
            completedTitles: completedStored.map(\.title),
            completedTimes: completedStored.map { TodayRules.completedLabel(done: $0.completionDate, now: now) },
            completedDates: completedStored.map(\.completionDate),
            skippedIDs: skippedStored.map(\.id),
            skippedTitles: skippedStored.map(\.title),
            skippedCount: skippedVisible.count,
            statusMessage: error,
            showsSummary: board != nil,
            generatedAt: now
        )
    }

    private static func headline(board: TodayBoard?, error: String?, countOnlyListIDs: Set<String>) -> String {
        if let current = board?.current {
            return current.item.title
        }
        if let board, board.hiddenCount > 0 {
            return "未完成 \(board.hiddenCount) 项"
        }
        if let board, visibleCompleted(board, countOnlyListIDs: countOnlyListIDs).isEmpty == false {
            return "今天的待办已完成"
        }
        if board != nil {
            return "今天暂无待办"
        }
        return error ?? "打开 App 查看今日待办"
    }

    private static func detail(board: TodayBoard?, error: String?, countOnlyListIDs: Set<String>) -> String {
        guard let board else { return error ?? "点按打开今日清单" }
        if board.entries.count > 1 {
            return board.entries[1].item.title
        }
        let remaining = board.entries.count + board.hiddenCount
        if remaining > 0 {
            return "剩余 \(remaining) 项"
        }
        let visibleDone = visibleCompleted(board, countOnlyListIDs: countOnlyListIDs)
        if let done = visibleDone.first {
            return done.title
        }
        return "点按打开今日清单"
    }

    private static func visibleCompleted(_ board: TodayBoard, countOnlyListIDs: Set<String>) -> [ReminderItem] {
        board.completedItems.filter { !countOnlyListIDs.contains($0.listID) }
    }

    private static func countOnlyPayload(
        board: TodayBoard?,
        error: String?,
        countOnlyListIDs: Set<String>
    ) -> WidgetPayload {
        let pendingCount = (board?.entries.count ?? 0) + (board?.hiddenCount ?? 0)
        let completedCount = board.map { visibleCompleted($0, countOnlyListIDs: countOnlyListIDs).count } ?? 0
        let headline: String
        if board == nil {
            headline = error ?? "打开 App 查看今日待办"
        } else if pendingCount > 0 {
            headline = "未完成 \(pendingCount) 项"
        } else if completedCount > 0 {
            headline = "今天的待办已完成"
        } else {
            headline = "今天暂无待办"
        }
        return WidgetPayload(
            headline: headline,
            detail: pendingCount > 0 ? "标题已隐藏" : "点按打开今日清单",
            pendingCount: pendingCount,
            completedCount: completedCount,
            statusMessage: error,
            showsSummary: board != nil,
            generatedAt: board?.generatedAt ?? Date()
        )
    }

    func hasSameDisplay(as other: WidgetPayload?) -> Bool {
        guard let other else { return false }
        var left = self
        var right = other
        left.generatedAt = .distantPast
        right.generatedAt = .distantPast
        return left == right
    }

    func refreshingLabels(now: Date = Date()) -> WidgetPayload {
        var next = self
        if pendingKinds.count == pendingTitles.count {
            next.pendingTimes = pendingKinds.indices.map { index in
                TodayRules.timeLabel(
                    kind: pendingKinds[index],
                    due: pendingDueDates.indices.contains(index) ? pendingDueDates[index] : nil,
                    dueHasTime: pendingDueHasTimes.indices.contains(index) ? pendingDueHasTimes[index] : true,
                    created: pendingCreatedDates.indices.contains(index) ? pendingCreatedDates[index] : nil,
                    now: now
                )
            }
            next.pendingPinned = pendingKinds.map { $0 == .pinned }
        }
        if completedDates.count == completedTitles.count {
            next.completedTimes = completedDates.map { TodayRules.completedLabel(done: $0, now: now) }
        }
        next.generatedAt = now
        return next
    }

    func nextLabelRefresh(now: Date = Date(), calendar: Calendar = .current) -> Date {
        var captured: [Date?] = []
        for index in pendingKinds.indices where pendingKinds[index] == .captured {
            captured.append(pendingCreatedDates.indices.contains(index) ? pendingCreatedDates[index] : nil)
        }
        return TodayRules.nextLabelRefresh(
            capturedDates: captured,
            completedDates: completedDates,
            now: now,
            calendar: calendar
        )
    }

}

struct WallpaperSnapshot: Codable, Equatable {
    var id: String
    var currentTaskID: String?
    var generatedAt: Date
    var applied: Bool
    var signature: String
}

struct ListOption: Identifiable, Equatable {
    var id: String
    var title: String
}
