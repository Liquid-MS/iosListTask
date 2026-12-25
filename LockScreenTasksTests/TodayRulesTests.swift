import XCTest
@testable import LockScreenTasks

final class TodayRulesTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)
    private let list = "list-a"

    func testFutureDueDateStaysHiddenUntilThatDay() {
        let now = date(2026, 12, 23, 9)
        let board = makeBoard(
            items: [item("future", due: date(2026, 12, 25, 10))],
            now: now
        )
        XCTAssertTrue(board.entries.isEmpty)
    }

    func testDueTodayAppearsAndUndatedStaysHiddenUnlessPinned() {
        let now = date(2026, 12, 23, 9)
        let board = makeBoard(
            items: [
                item("today", due: date(2026, 12, 23, 18)),
                item("plain", due: nil),
                item("pin", due: nil),
            ],
            pinned: ["pin"],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["pin", "today"])
        XCTAssertEqual(board.current?.item.id, "pin")
    }

    func testOverdueSortsBeforeTodayAndCompletedCountUsesLocalDay() {
        let now = date(2026, 12, 23, 15)
        let board = makeBoard(
            items: [
                item("late", due: date(2026, 12, 22, 8)),
                item("soon", due: date(2026, 12, 23, 11)),
                item("done", due: date(2026, 12, 23, 8), completed: true, completedAt: date(2026, 12, 23, 10)),
                item("old", due: date(2026, 12, 22, 8), completed: true, completedAt: date(2026, 12, 22, 10)),
            ],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["late", "soon"])
        XCTAssertEqual(board.completedToday, 1)
    }

    func testTodayTaskFillsSecondRowWhenFirstIsOverdue() {
        let now = date(2026, 12, 23, 9)
        let board = makeBoard(
            items: [
                item("late-a", due: date(2026, 12, 22, 8)),
                item("late-b", due: date(2026, 12, 22, 10)),
                item("today", due: date(2026, 12, 23, 18)),
            ],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["late-a", "today", "late-b"])
    }

    func testTodayTaskFillsSecondRowWhenFirstIsUndatedPin() {
        let now = date(2026, 12, 23, 9)
        let board = makeBoard(
            items: [
                item("pin", due: nil),
                item("late", due: date(2026, 12, 22, 8)),
                item("today", due: date(2026, 12, 23, 18)),
            ],
            pinned: ["pin"],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["pin", "today", "late"])
    }

    func testTodayFillKeepsDefaultOrderWhenNoTodayTask() {
        let now = date(2026, 12, 23, 9)
        let board = makeBoard(
            items: [
                item("late-a", due: date(2026, 12, 22, 8)),
                item("late-b", due: date(2026, 12, 22, 10)),
            ],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["late-a", "late-b"])
    }

    func testOverdueShowsOnlyOneDay() {
        let now = date(2026, 12, 27, 9)
        let board = makeBoard(
            items: [
                item("yesterday", due: date(2026, 12, 26, 14)),
                item("older", due: date(2026, 12, 25, 10)),
                item("today", due: date(2026, 12, 27, 18)),
            ],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["yesterday", "today"])
    }

    func testPinnedOverdueStillShowsAfterOneDay() {
        let now = date(2026, 12, 27, 9)
        let board = makeBoard(
            items: [item("older", due: date(2026, 12, 25, 10))],
            pinned: ["older"],
            now: now
        )
        XCTAssertEqual(board.entries.map(\.item.id), ["older"])
        XCTAssertEqual(board.entries.first?.kind, .pinned)
    }

    func testWidgetPayloadShowsPendingAndCompleted() {
        let now = date(2026, 12, 23, 15)
        let board = makeBoard(
            items: [
                item("开发", due: date(2026, 12, 23, 11)),
                item("测试", due: date(2026, 12, 23, 18)),
                item("已写完", due: date(2026, 12, 23, 8), completed: true, completedAt: date(2026, 12, 23, 10)),
            ],
            now: now
        )
        let payload = WidgetPayload.make(board: board, error: nil, countOnlyListIDs: [])
        XCTAssertTrue(payload.showsSummary)
        XCTAssertEqual(payload.pendingCount, 2)
        XCTAssertEqual(payload.pendingIDs, ["开发", "测试"])
        XCTAssertEqual(payload.pendingTitles, ["开发", "测试"])
        XCTAssertEqual(payload.pendingTimes, ["11:00", "18:00"])
        XCTAssertEqual(payload.pendingPinned, [false, false])
        XCTAssertEqual(payload.completedCount, 1)
        XCTAssertEqual(payload.completedIDs, ["已写完"])
        XCTAssertEqual(payload.completedTitles, ["已写完"])
        XCTAssertEqual(payload.completedTimes, ["10:00"])
    }

    func testDateOnlyReminderDoesNotShowMidnight() {
        let now = date(2026, 12, 23, 15)
        let board = makeBoard(
            items: [
                ReminderItem(
                    id: "allday",
                    title: "全天",
                    listID: list,
                    dueDate: date(2026, 12, 23, 0),
                    dueHasTime: false,
                    isCompleted: false,
                    completionDate: nil
                ),
            ],
            now: now
        )
        XCTAssertEqual(TodayRules.timeLabel(for: board.entries[0], now: now), "今天")
        let payload = WidgetPayload.make(board: board, error: nil, countOnlyListIDs: [])
        XCTAssertEqual(payload.pendingTimes, ["今天"])
        XCTAssertEqual(payload.refreshingLabels(now: now).pendingTimes, ["今天"])
    }

    func testWidgetPayloadIncludesSkippedItems() {
        let now = date(2026, 12, 23, 15)
        let board = TodayRules.board(
            items: [
                item("留下", due: date(2026, 12, 23, 11)),
                item("先跳过", due: date(2026, 12, 23, 18)),
            ],
            selectedListIDs: [list],
            pinnedIDs: [],
            capturedIDs: [],
            countOnlyListIDs: [],
            skippedIDs: ["先跳过"],
            now: now,
            calendar: calendar
        )
        let payload = WidgetPayload.make(board: board, error: nil, countOnlyListIDs: [])
        XCTAssertEqual(payload.pendingTitles, ["留下"])
        XCTAssertEqual(payload.skippedCount, 1)
        XCTAssertEqual(payload.skippedIDs, ["先跳过"])
        XCTAssertEqual(payload.skippedTitles, ["先跳过"])
    }

    func testCompletedWithoutDateStillCountsIfDueToday() {
        let now = date(2026, 12, 23, 15)
        let board = makeBoard(
            items: [
                item("nodate", due: date(2026, 12, 23, 8), completed: true, completedAt: nil),
                item("old", due: date(2026, 12, 20, 8), completed: true, completedAt: nil),
            ],
            now: now
        )
        XCTAssertEqual(board.completedItems.map(\.id), ["nodate"])
        XCTAssertEqual(board.completedToday, 1)
    }

    func testCountOnlyCompletedStayOutOfLockScreenPayload() {
        let now = date(2026, 12, 23, 15)
        let board = TodayRules.board(
            items: [
                item("公开完成", due: date(2026, 12, 23, 8), completed: true, completedAt: date(2026, 12, 23, 10)),
                ReminderItem(
                    id: "secret",
                    title: "隐藏完成",
                    listID: "secret-list",
                    dueDate: date(2026, 12, 23, 9),
                    isCompleted: true,
                    completionDate: date(2026, 12, 23, 11)
                ),
            ],
            selectedListIDs: [list, "secret-list"],
            pinnedIDs: [],
            capturedIDs: [],
            countOnlyListIDs: ["secret-list"],
            skippedIDs: [],
            now: now,
            calendar: calendar
        )
        let payload = WidgetPayload.make(board: board, error: nil, countOnlyListIDs: ["secret-list"])
        XCTAssertEqual(board.completedToday, 2)
        XCTAssertEqual(payload.completedCount, 1)
        XCTAssertEqual(payload.completedTitles, ["公开完成"])
        XCTAssertEqual(payload.detail, "公开完成")
        XCTAssertFalse(payload.completedTitles.contains("隐藏完成"))
        XCTAssertNotEqual(payload.detail, "隐藏完成")
    }

    func testCompletedLabelUsesAgeBuckets() {
        let now = date(2026, 12, 23, 15)
        XCTAssertEqual(TodayRules.completedLabel(done: now.addingTimeInterval(-9 * 60), now: now), "刚完成")
        XCTAssertEqual(TodayRules.completedLabel(done: now.addingTimeInterval(-10 * 60), now: now), "半小时前")
        XCTAssertEqual(TodayRules.completedLabel(done: date(2026, 12, 23, 13), now: now), "13:00")
        XCTAssertEqual(TodayRules.completedLabel(done: nil, now: now), "")
    }

    @MainActor
    func testWallpaperRenderProducesPNG() throws {
        let now = date(2026, 12, 23, 15)
        let board = makeBoard(
            items: [
                item("开发", due: nil),
                item("测试", due: nil),
                item("已写完", due: date(2026, 12, 23, 8), completed: true, completedAt: date(2026, 12, 23, 10)),
            ],
            pinned: ["开发", "测试"],
            now: now
        )
        let data = try WallpaperRenderer.render(board: board, rowLimit: 4, offset: 12)
        XCTAssertGreaterThan(data.count, 1000)
        XCTAssertEqual(Array(data.prefix(8)), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    }

    func testCapturedTimeLabelUsesAgeBuckets() {
        let now = date(2026, 12, 23, 15)
        XCTAssertEqual(TodayRules.capturedLabel(created: now.addingTimeInterval(-9 * 60), now: now), "刚记下")
        XCTAssertEqual(TodayRules.capturedLabel(created: now.addingTimeInterval(-10 * 60), now: now), "半小时前")
        XCTAssertEqual(TodayRules.capturedLabel(created: now.addingTimeInterval(-59 * 60), now: now), "半小时前")
        XCTAssertEqual(TodayRules.capturedLabel(created: date(2026, 12, 23, 13), now: now), "13:00")
        XCTAssertEqual(TodayRules.capturedLabel(created: nil, now: now), "刚记下")
    }

    func testPayloadRefreshesAgedTimeLabels() {
        let created = date(2026, 12, 24, 10, 27)
        let later = date(2026, 12, 24, 14, 52)
        var payload = WidgetPayload(
            headline: "核对乙",
            detail: "核对乙",
            pendingTitles: ["核对乙"],
            pendingTimes: ["半小时前"],
            pendingKinds: [.captured],
            pendingCreatedDates: [created],
            pendingCount: 1,
            completedCount: 1,
            completedTitles: ["测试4"],
            completedTimes: ["半小时前"],
            completedDates: [date(2026, 12, 24, 10, 39)],
            showsSummary: true,
            generatedAt: created
        )
        payload = payload.refreshingLabels(now: later)
        XCTAssertEqual(payload.pendingTimes, ["10:27"])
        XCTAssertEqual(payload.completedTimes, ["10:39"])
        XCTAssertEqual(
            payload.nextLabelRefresh(now: later),
            date(2026, 12, 25, 0, 1)
        )
    }

    func testUndoBannerExpiresAfterThirtySeconds() {
        let started = date(2026, 12, 25, 17, 0)
        var payload = WidgetPayload(
            headline: "今日核对",
            detail: "今日核对",
            pendingTitles: ["今日核对"],
            pendingCount: 1,
            completedCount: 1,
            completedTitles: ["多条测试"],
            showsSummary: true,
            generatedAt: started,
            undoCompleteID: "done-1",
            undoCompleteTitle: "多条测试",
            undoCompleteAt: started
        )
        XCTAssertTrue(payload.isUndoAvailable(now: started.addingTimeInterval(29)))
        XCTAssertFalse(payload.isUndoAvailable(now: started.addingTimeInterval(30)))
        payload.undoCompleteAt = nil
        XCTAssertFalse(payload.isUndoAvailable(now: started.addingTimeInterval(1)))
    }

    func testNextLabelRefreshWaitsForAgeBuckets() {
        let now = date(2026, 12, 24, 10, 30)
        let created = date(2026, 12, 24, 10, 27)
        let next = TodayRules.nextLabelRefresh(
            capturedDates: [created],
            completedDates: [],
            now: now
        )
        XCTAssertEqual(next, created.addingTimeInterval(10 * 60))
    }

    func testSkipTodayHidesItemFromBoard() {
        let now = date(2026, 12, 23, 9)
        let items = [
            item("keep", due: date(2026, 12, 23, 11)),
            item("later", due: date(2026, 12, 23, 18)),
        ]
        let skipped = TodayRules.board(
            items: items,
            selectedListIDs: [list],
            pinnedIDs: ["later"],
            capturedIDs: [],
            countOnlyListIDs: [],
            skippedIDs: ["later"],
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(skipped.entries.map(\.item.id), ["keep"])
        XCTAssertEqual(skipped.skippedItems.map(\.id), ["later"])
        XCTAssertEqual(skipped.current?.item.id, "keep")

        let restored = makeBoard(items: items, now: now)
        XCTAssertEqual(restored.entries.map(\.item.id), ["keep", "later"])
        XCTAssertTrue(restored.skippedItems.isEmpty)
    }

    func testCountOnlyListHidesTitles() {
        let now = date(2026, 12, 23, 9)
        let board = TodayRules.board(
            items: [item("secret", due: date(2026, 12, 23, 12))],
            selectedListIDs: [list],
            pinnedIDs: [],
            capturedIDs: [],
            countOnlyListIDs: [list],
            skippedIDs: [],
            now: now,
            calendar: calendar
        )
        XCTAssertTrue(board.entries.isEmpty)
        XCTAssertEqual(board.hiddenCount, 1)
        XCTAssertNil(board.current)
    }

    private func makeBoard(items: [ReminderItem], pinned: Set<String> = [], now: Date) -> TodayBoard {
        TodayRules.board(
            items: items,
            selectedListIDs: [list],
            pinnedIDs: pinned,
            capturedIDs: [],
            countOnlyListIDs: [],
            skippedIDs: [],
            now: now,
            calendar: calendar
        )
    }

    private func item(
        _ id: String,
        due: Date?,
        completed: Bool = false,
        completedAt: Date? = nil
    ) -> ReminderItem {
        ReminderItem(
            id: id,
            title: id,
            listID: list,
            dueDate: due,
            isCompleted: completed,
            completionDate: completedAt
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
}
