import XCTest
import AppKit

final class SumlineUITests: XCTestCase {
    private func launchApp(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Pin settings the tests rely on, whatever the user chose in Settings.
        app.launchArguments = ["-ApplePersistenceIgnoreState", "YES", "-sidebarAtLaunch", "closed"] + arguments
        app.launchEnvironment["SUMLINE_UI_TESTING"] = "1"
        app.launch()
        return app
    }

    @MainActor
    func testLaunchShowsCalculationWorkspaceWithoutCommandBar() throws {
        let app = launchApp()
        XCTAssertTrue(app.textViews["Calculation editor"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["newCalculation"].exists)
        XCTAssertFalse(app.textFields["Input rapido"].exists)
    }

    @MainActor
    func testCalculationUpdatesResultAndNewNoteClearsEditor() throws {
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("2 + 2")

        let result = app.descendants(matching: .any)["result-0"]
        XCTAssertTrue(result.waitForExistence(timeout: 2))
        XCTAssertEqual(result.label, "Result: 4")

        // The gallery opens with Blank selected, so Return still makes an empty note.
        app.buttons["newCalculation"].click()
        XCTAssertTrue(app.buttons["chooseTemplate"].waitForExistence(timeout: 2))
        app.typeKey(.return, modifierFlags: [])
        XCTAssertFalse(app.buttons["chooseTemplate"].waitForExistence(timeout: 1))
        XCTAssertEqual(editor.value as? String, "")
    }

    @MainActor
    func testGalleryCreatesNoteFromTemplate() throws {
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        app.typeKey("n", modifierFlags: .command)
        let row = app.staticTexts["Tip and split the bill"]
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        row.click()
        app.buttons["chooseTemplate"].click()
        let create = app.buttons["createFromTemplate"]
        XCTAssertTrue(create.waitForExistence(timeout: 2))
        XCTAssertFalse(create.isEnabled)
        for (name, value) in [("Bill", "84 EUR"), ("Tip %", "15"), ("People", "3")] {
            let field = app.textFields["field-\(name)"]
            XCTAssertTrue(field.waitForExistence(timeout: 2), name)
            field.click()
            field.typeText(value)
        }
        XCTAssertTrue(create.isEnabled)
        create.click()
        let filled = NSPredicate { _, _ in (editor.value as? String)?.contains("Bill = 84 EUR\nTip = 15%\nPeople = 3") == true }
        wait(for: [expectation(for: filled, evaluatedWith: nil)], timeout: 3)
    }

    @MainActor
    func testCopyLineResultShortcutCopiesCurrentResult() throws {
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("6 * 7")
        XCTAssertTrue(app.descendants(matching: .any)["result-0"].waitForExistence(timeout: 2))
        NSPasteboard.general.clearContents()
        editor.typeKey("c", modifierFlags: [.command, .shift])
        let copied = expectation(for: NSPredicate { _, _ in NSPasteboard.general.string(forType: .string) == "42" }, evaluatedWith: nil)
        wait(for: [copied], timeout: 3)
    }

    @MainActor
    func testClickingResultCopiesValueWithUnit() throws {
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("10 kg + 2.5 kg")
        let result = app.descendants(matching: .any)["result-0"]
        XCTAssertTrue(result.waitForExistence(timeout: 2))
        NSPasteboard.general.clearContents()
        result.click()
        let copied = expectation(for: NSPredicate { _, _ in NSPasteboard.general.string(forType: .string) == "12.5 kg" }, evaluatedWith: nil)
        wait(for: [copied], timeout: 3)
    }

    @MainActor
    func testSidebarCanOpenSearchAndClose() throws {
        let app = launchApp()
        XCTAssertTrue(app.textViews["Calculation editor"].waitForExistence(timeout: 3))
        let sidebar = app.descendants(matching: .any)["notesSidebar"]
        // The sidebar always starts closed.
        XCTAssertFalse(sidebar.exists)
        app.typeKey("s", modifierFlags: [.command, .control])

        XCTAssertTrue(sidebar.waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["result-2"].exists)
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 2))
        search.click()
        search.typeText("My Calculations")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "My Calculations")).firstMatch.waitForExistence(timeout: 2))

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(sidebar.waitForNonExistence(timeout: 2))
    }

    @MainActor
    func testClipboardKeyboardActionUpdatesOpenEditor() throws {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        XCTAssertTrue(pasteboard.setString("Bonus = 7 EUR", forType: .string))

        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))

        app.typeKey("v", modifierFlags: [.command, .option])

        let predicate = NSPredicate { object, _ in
            guard let element = object as? XCUIElement,
                  let value = element.value as? String else { return false }
            return value.contains("Bonus = 7 EUR")
        }
        expectation(for: predicate, evaluatedWith: editor)
        waitForExpectations(timeout: 3)
    }

    @MainActor
    func testContextualActionsReplaceTheRemovedCommandBar() throws {
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("Missing + 1")

        let correction = app.buttons["correct-0"]
        XCTAssertTrue(correction.waitForExistence(timeout: 2))

        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("2 + 2")
        let result = app.descendants(matching: .any)["result-0"]
        XCTAssertTrue(result.waitForExistence(timeout: 2))
        result.rightClick()
        XCTAssertTrue(app.descendants(matching: .any)["Explain"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.menuItems["Copy Result"].exists)
        app.typeKey(.escape, modifierFlags: [])

        app.descendants(matching: .any)["moreActions"].firstMatch.click()
        XCTAssertTrue(app.menuItems["Import Receipt or Document…"].waitForExistence(timeout: 2))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any)["sumTools"].firstMatch.exists)
    }

    /// AppKit's completion list lives in its own panel that XCUI can't query, so these check what it does to the text.
    @MainActor
    private func typeWithCompletion(_ keys: [XCUIKeyboardKey], in app: XCUIApplication) -> String? {
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("hotel = 120\nhotpot = 3\nho")
        Thread.sleep(forTimeInterval: 1) // the list opens after the typed letter
        for key in keys { editor.typeKey(key, modifierFlags: []) }
        Thread.sleep(forTimeInterval: 0.5)
        return editor.value as? String
    }

    @MainActor
    func testCompletionListAcceptsTheChosenNameWithTab() throws {
        XCTAssertEqual(typeWithCompletion([.downArrow, .tab], in: launchApp()), "hotel = 120\nhotpot = 3\nhotel")
    }

    @MainActor
    func testCompletionListChoosesAnotherNameWithArrows() throws {
        XCTAssertEqual(typeWithCompletion([.downArrow, .downArrow, .return], in: launchApp()), "hotel = 120\nhotpot = 3\nhotpot")
    }

    @MainActor
    func testEscapeClosesTheListAndKeepsWhatWasTyped() throws {
        XCTAssertEqual(typeWithCompletion([.escape], in: launchApp()), "hotel = 120\nhotpot = 3\nho")
    }

    @MainActor
    func testCompletionListStaysClosedWhenSwitchedOff() throws {
        // Tab would pick a name if the list were open; with it off it is just a tab.
        let value = typeWithCompletion([.downArrow, .tab], in: launchApp(arguments: ["-completionList", "NO"]))
        XCTAssertFalse(value?.hasSuffix("hotel") == true)
        XCTAssertTrue(value?.hasPrefix("hotel = 120\nhotpot = 3\nho") == true)
    }

    @MainActor
    func testReturnWithNothingChosenOnlyClosesTheList() throws {
        // Never completes `ho` behind the user's back (`sin` must not become `sinh`); the next Return is the line break.
        XCTAssertEqual(typeWithCompletion([.return], in: launchApp()), "hotel = 120\nhotpot = 3\nho")
    }
}
