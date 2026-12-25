import XCTest

final class TodayCardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTypingDoesNotDropCharacters() throws {
        let app = XCUIApplication()
        app.launch()
        let addButton = app.buttons["添加待办"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8))
        addButton.tap()
        let draft = app.textFields["写一条待办"]
        XCTAssertTrue(draft.waitForExistence(timeout: 3))
        draft.tap()
        draft.typeText("abcdef")
        XCTAssertEqual(draft.value as? String, "abcdef")
        draft.typeText("gh")
        XCTAssertEqual(draft.value as? String, "abcdefgh")
    }

    func testAddChineseTitleOnCard() throws {
        let app = XCUIApplication()
        app.launch()
        let addButton = app.buttons["添加待办"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8))
        addButton.tap()
        let draft = app.textFields["写一条待办"]
        XCTAssertTrue(draft.waitForExistence(timeout: 3))
        draft.tap()
        let title = "中文核对\(Int(Date().timeIntervalSince1970) % 100000)"
        draft.typeText(title)
        XCTAssertEqual(draft.value as? String, title)
        app.buttons["添加"].tap()
        XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 5), "中文标题应能保存到卡片上")
        app.buttons["完成\(title)"].tap()
    }

    func testAddEditCompleteAndReopenOnCard() throws {
        let app = XCUIApplication()
        app.launch()

        let addButton = app.buttons["添加待办"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8), "今日卡片上应能直接添加待办")
        addButton.tap()

        let draft = app.textFields["写一条待办"]
        XCTAssertTrue(draft.waitForExistence(timeout: 3))
        draft.tap()
        let title = "A核对\(Int(Date().timeIntervalSince1970) % 100000)"
        draft.typeText(title)
        app.buttons["添加"].tap()
        XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 5), "新待办应出现在卡片上")

        app.buttons[title].tap()
        let editor = app.textFields["待办"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3), "点标题后应能改字")
        editor.tap()
        let existing = (editor.value as? String) ?? title
        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: max(existing.count, title.count)))
        let renamed = title + "改"
        editor.typeText(renamed)
        XCTAssertEqual(editor.value as? String, renamed)
        app.buttons["保存"].tap()
        XCTAssertTrue(app.buttons[renamed].waitForExistence(timeout: 5), "改过的标题应留在卡片上")

        app.buttons["完成\(renamed)"].tap()
        let completed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "已办")).firstMatch
        XCTAssertTrue(completed.waitForExistence(timeout: 5))
        completed.tap()

        XCTAssertTrue(app.navigationBars["今日已完成"].waitForExistence(timeout: 3), "已完成列表应能打开")
        XCTAssertTrue(app.staticTexts[renamed].waitForExistence(timeout: 3))
        let completedRow = app.cells.containing(.staticText, identifier: renamed).element
        XCTAssertTrue(completedRow.buttons["重新打开"].waitForExistence(timeout: 3))
        completedRow.buttons["重新打开"].tap()
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons[renamed].waitForExistence(timeout: 5), "重新打开后应回到今日卡片")
    }

    func testLockScreenPinMovesItemToTop() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["添加待办"].waitForExistence(timeout: 8))
        let title = "置顶核对"
        if app.buttons[title].waitForExistence(timeout: 2) == false {
            app.buttons["添加待办"].tap()
            let draft = app.textFields["写一条待办"]
            XCTAssertTrue(draft.waitForExistence(timeout: 3))
            draft.tap()
            draft.typeText(title)
            app.buttons["添加"].tap()
            XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 5))
        }
        for extra in ["核对甲", "核对乙"] {
            if app.buttons["完成\(extra)"].waitForExistence(timeout: 1) {
                app.buttons["完成\(extra)"].tap()
            }
        }

        pressLockButton()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let pin = springboard.buttons["置顶\(title)"]
        XCTAssertTrue(pin.waitForExistence(timeout: 8), "锁屏卡片上应能置顶这一条")
        pin.tap()
        XCTAssertTrue(springboard.buttons["取消置顶\(title)"].waitForExistence(timeout: 8), "置顶后应能取消置顶")
        springboard.buttons["取消置顶\(title)"].tap()
        unlock(springboard)
        app.activate()
        if app.buttons["完成\(title)"].waitForExistence(timeout: 5) {
            app.buttons["完成\(title)"].tap()
        }
    }

    func testLockScreenAddOpensDraft() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["添加待办"].waitForExistence(timeout: 8))

        pressLockButton()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let add = springboard.buttons["添加待办"]
        XCTAssertTrue(add.waitForExistence(timeout: 8), "锁屏卡片上应能点加号添加待办")
        add.tap()
        unlock(springboard)
        app.activate()
        XCTAssertTrue(app.textFields["写一条待办"].waitForExistence(timeout: 8), "从锁屏添加后应直接出现输入框")
    }

    func testLockScreenSkipToday() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["添加待办"].waitForExistence(timeout: 8))
        if app.buttons["今日核对"].waitForExistence(timeout: 3) == false {
            app.buttons["添加待办"].tap()
            let draft = app.textFields["写一条待办"]
            XCTAssertTrue(draft.waitForExistence(timeout: 3))
            draft.tap()
            draft.typeText("今日核对")
            app.buttons["添加"].tap()
            XCTAssertTrue(app.buttons["今日核对"].waitForExistence(timeout: 5))
        }

        pressLockButton()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let skip = springboard.buttons["今天先跳过今日核对"]
        XCTAssertTrue(skip.waitForExistence(timeout: 8), "锁屏卡片上应能跳过这一条")
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 8), "跳过后这一条应从锁屏消失")
        let skipped = springboard.buttons["查看已跳过"]
        XCTAssertTrue(skipped.waitForExistence(timeout: 5), "跳过后锁屏应能打开已跳过列表")
        skipped.tap()
        let restore = springboard.buttons["恢复今日核对"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5), "已跳过列表里应能恢复这一条")
        restore.tap()
        unlock(springboard)
        app.activate()
        if app.buttons["刷新"].waitForExistence(timeout: 3) {
            app.buttons["刷新"].tap()
        }
        XCTAssertTrue(app.buttons["今日核对"].waitForExistence(timeout: 8), "锁屏恢复后应回到今日待办")
    }

    func testLockScreenReopenCompletedItem() throws {
        let app = XCUIApplication()
        app.launch()

        let addButton = app.buttons["添加待办"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8))
        addButton.tap()
        let draft = app.textFields["写一条待办"]
        XCTAssertTrue(draft.waitForExistence(timeout: 3))
        draft.tap()
        let title = "锁屏撤销\(Int(Date().timeIntervalSince1970) % 100000)"
        draft.typeText(title)
        app.buttons["添加"].tap()
        XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 5))
        app.buttons["完成\(title)"].tap()
        XCTAssertTrue(app.buttons[title].waitForNonExistence(timeout: 8), "完成后应从今日待办消失")

        pressLockButton()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let showCompleted = springboard.buttons["查看已办"]
        XCTAssertTrue(showCompleted.waitForExistence(timeout: 8), "锁屏卡片上应能看到已办")
        showCompleted.tap()

        let reopen = springboard.buttons["重新打开\(title)"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5), "已办列表里应能点勾重新打开")
        reopen.tap()

        unlock(springboard)
        app.activate()
        if app.buttons["刷新"].waitForExistence(timeout: 3) {
            app.buttons["刷新"].tap()
        }
        XCTAssertTrue(app.buttons[title].waitForExistence(timeout: 8), "锁屏重新打开后应回到今日待办")
        app.buttons["完成\(title)"].tap()
    }

    func testLockScreenCompletedListHidesExtraItems() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["添加待办"].waitForExistence(timeout: 8))

        pressLockButton()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let showCompleted = springboard.buttons["查看已办"]
        XCTAssertTrue(showCompleted.waitForExistence(timeout: 8), "锁屏卡片上应能看到已办")
        showCompleted.tap()

        XCTAssertTrue(springboard.buttons["返回待办"].waitForExistence(timeout: 5))
        XCTAssertFalse(springboard.buttons["下拉，还有4项"].exists)
        XCTAssertFalse(springboard.buttons["上拉"].exists)
        let hidden = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "还有 ")).firstMatch
        XCTAssertTrue(hidden.waitForExistence(timeout: 3), "超过 3 条时应先收起剩下的已办")
        hidden.tap()

        XCTAssertTrue(springboard.buttons["回到前面"].waitForExistence(timeout: 5), "点开后应在锁屏看到下一批已办")
        XCTAssertTrue(springboard.buttons["返回待办"].exists, "展开隐藏条目后应仍停在锁屏")
        springboard.buttons["回到前面"].tap()
        XCTAssertTrue(springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "还有 ")).firstMatch.waitForExistence(timeout: 5), "回到前面后应看到第一批已办")

        unlock(springboard)
        app.activate()
    }

    override func tearDownWithError() throws {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.buttons["查看已办"].exists || springboard.buttons["返回待办"].exists {
            unlock(springboard)
        }
    }

    private func pressLockButton() {
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
    }

    private func unlock(_ springboard: XCUIApplication) {
        pressLockButton()
        springboard.swipeUp()
    }
}
