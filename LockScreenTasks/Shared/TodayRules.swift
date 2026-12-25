import Foundation

enum TodayRules {
    static func board(
        items: [ReminderItem],
        selectedListIDs: Set<String>,
        pinnedIDs: Set<String>,
        capturedIDs: Set<String>,
        countOnlyListIDs: Set<String>,
        skippedIDs: Set<String> = [],
        now: Date,
        calendar: Calendar = .current
    ) -> TodayBoard {
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? now
        let scoped = items.filter { selectedListIDs.contains($0.listID) }

        let completedItems = scoped.filter { item in
            guard item.isCompleted else { return false }
            if let done = item.completionDate {
                return done >= start && done < end
            }
            if let due = item.dueDate {
                let day = calendar.startOfDay(for: due)
                return day >= start && day < end
            }
            return pinnedIDs.contains(item.id) || capturedIDs.contains(item.id)
        }.sorted { lhs, rhs in
            let left = lhs.completionDate ?? .distantPast
            let right = rhs.completionDate ?? .distantPast
            if left != right { return left > right }
            return lhs.id < rhs.id
        }

        var visible: [TodayEntry] = []
        var skipped: [ReminderItem] = []
        var hidden = 0

        for item in scoped where !item.isCompleted {
            guard let kind = kind(
                for: item,
                pinnedIDs: pinnedIDs,
                capturedIDs: capturedIDs,
                start: start,
                end: end,
                calendar: calendar
            ) else { continue }

            if skippedIDs.contains(item.id) {
                skipped.append(item)
                continue
            }

            if countOnlyListIDs.contains(item.listID) {
                hidden += 1
                continue
            }
            visible.append(TodayEntry(item: item, kind: kind))
        }

        visible.sort { lhs, rhs in
            let left = rank(lhs)
            let right = rank(rhs)
            if left != right { return left < right }
            switch (lhs.item.dueDate, rhs.item.dueDate) {
            case let (l?, r?) where l != r:
                return l < r
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                if lhs.item.title != rhs.item.title { return lhs.item.title < rhs.item.title }
                return lhs.item.id < rhs.item.id
            }
        }
        reserveTodaySlot(&visible, start: start, end: end, calendar: calendar)

        skipped.sort { $0.title == $1.title ? $0.id < $1.id : $0.title < $1.title }

        return TodayBoard(
            entries: visible,
            hiddenCount: hidden,
            completedToday: completedItems.count,
            completedItems: completedItems,
            skippedItems: skipped,
            generatedAt: now
        )
    }

    static func timeLabel(for entry: TodayEntry, now: Date) -> String {
        timeLabel(
            kind: entry.kind,
            due: entry.item.dueDate,
            dueHasTime: entry.item.dueHasTime,
            created: entry.item.creationDate,
            now: now
        )
    }

    static func timeLabel(kind: EntryKind, due: Date?, dueHasTime: Bool = true, created: Date?, now: Date) -> String {
        switch kind {
        case .pinned: return "置顶"
        case .overdue: return "逾期"
        case .captured: return capturedLabel(created: created, now: now)
        case .today:
            guard let due, dueHasTime else { return "今天" }
            return clock.string(from: due)
        }
    }

    static func nextLabelRefresh(
        capturedDates: [Date?],
        completedDates: [Date?],
        now: Date,
        calendar: Calendar = .current
    ) -> Date {
        let midnight = calendar.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 1),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(15 * 60)
        var next = midnight
        for date in capturedDates + completedDates {
            guard let date else { continue }
            let age = now.timeIntervalSince(date)
            if age < 10 * 60 {
                next = min(next, date.addingTimeInterval(10 * 60))
            } else if age < 60 * 60 {
                next = min(next, date.addingTimeInterval(60 * 60))
            }
        }
        return next
    }

    static func capturedLabel(created: Date?, now: Date) -> String {
        guard let created else { return "刚记下" }
        let elapsed = now.timeIntervalSince(created)
        if elapsed < 10 * 60 { return "刚记下" }
        if elapsed < 60 * 60 { return "半小时前" }
        return clock.string(from: created)
    }

    static func completedLabel(done: Date?, now: Date) -> String {
        guard let done else { return "" }
        let elapsed = now.timeIntervalSince(done)
        if elapsed < 10 * 60 { return "刚完成" }
        if elapsed < 60 * 60 { return "半小时前" }
        return clock.string(from: done)
    }

    static func signature(board: TodayBoard, rowLimit: Int, offset: Double, calendar: Calendar = .current) -> String {
        let day = calendar.startOfDay(for: board.generatedAt).timeIntervalSince1970
        let rows = board.entries.prefix(rowLimit).map { "\($0.item.id):\($0.item.title):\($0.kind.rawValue)" }.joined(separator: "|")
        return "\(day)#\(rowLimit)#\(offset)#\(board.hiddenCount)#\(board.completedToday)#\(rows)"
    }

    private static func kind(
        for item: ReminderItem,
        pinnedIDs: Set<String>,
        capturedIDs: Set<String>,
        start: Date,
        end: Date,
        calendar: Calendar
    ) -> EntryKind? {
        if pinnedIDs.contains(item.id) { return .pinned }
        if let due = item.dueDate {
            let day = calendar.startOfDay(for: due)
            if day < start {
                let overdueDays = calendar.dateComponents([.day], from: day, to: start).day ?? 0
                return overdueDays == 1 ? .overdue : nil
            }
            if day < end { return .today }
            return nil
        }
        if capturedIDs.contains(item.id) { return .captured }
        return nil
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static func rank(_ entry: TodayEntry) -> Int {
        switch entry.kind {
        case .pinned: return 0
        case .overdue: return 1
        case .today: return 2
        case .captured: return 3
        }
    }

    private static func reserveTodaySlot(
        _ entries: inout [TodayEntry],
        start: Date,
        end: Date,
        calendar: Calendar
    ) {
        guard entries.count >= 2 else { return }
        guard needsTodayFill(entries[0], start: start, end: end, calendar: calendar) else { return }
        guard let index = entries.dropFirst().firstIndex(where: { isDueToday($0, start: start, end: end, calendar: calendar) }) else {
            return
        }
        let today = entries.remove(at: index)
        entries.insert(today, at: 1)
    }

    private static func needsTodayFill(
        _ entry: TodayEntry,
        start: Date,
        end: Date,
        calendar: Calendar
    ) -> Bool {
        switch entry.kind {
        case .overdue, .captured:
            return true
        case .today:
            return false
        case .pinned:
            return !isDueToday(entry, start: start, end: end, calendar: calendar)
        }
    }

    private static func isDueToday(
        _ entry: TodayEntry,
        start: Date,
        end: Date,
        calendar: Calendar
    ) -> Bool {
        guard let due = entry.item.dueDate else { return false }
        let day = calendar.startOfDay(for: due)
        return day >= start && day < end
    }
}
