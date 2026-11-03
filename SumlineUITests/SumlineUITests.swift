import XCTest
import AppKit

final class SumlineUITests: XCTestCase {
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        // Pin settings the tests rely on, whatever the user chose in Settings.
        app.launchArguments = ["-ApplePersistenceIgnoreState", "YES", "-sidebarAtLaunch", "closed"]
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

        app.buttons["newCalculation"].click()
        XCTAssertEqual(editor.value as? String, "")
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
}
