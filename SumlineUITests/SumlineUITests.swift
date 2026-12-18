import XCTest
import AppKit

final class SumlineUITests: XCTestCase {
    private func launchApp(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // Pin settings the tests rely on, whatever the user chose in Settings.
        app.launchArguments = ["-ApplePersistenceIgnoreState", "YES", "-sidebarAtLaunch", "closed",
                               "-inspectorAtLaunch", "last",
                               "-uiTestWindowWidth", "1360"] + arguments
        app.launchEnvironment["SUMLINE_UI_TESTING"] = "1"
        app.launch()
        return app
    }

    @MainActor
    func testLaunchShowsCalculationWorkspace() throws {
        let app = launchApp()
        XCTAssertTrue(app.textViews["Calculation editor"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["newCalculation"].exists)
    }

    @MainActor
    func testMiniWindowCalculatesCopiesAndOpensANote() {
        let restore = restoreClipboardAfterTest()
        defer { restore() }
        let app = launchApp(arguments: ["-globalHotKey", "YES", "-fontSize", "24"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let original = editor.value as? String
        let field = app.textFields["quickExpression"]
        app.typeKey("n", modifierFlags: [.control, .option])
        guard field.waitForExistence(timeout: 5) else { return XCTFail("The mini window did not open") }
        field.typeText("12 * 4.5 kg")
        let result = app.staticTexts["quickResult"]
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        XCTAssertTrue(result.label == "54 kg" || result.value as? String == "54 kg")
        field.typeKey(.return, modifierFlags: [])
        XCTAssertEqual(NSPasteboard.general.string(forType: .string), "54 kg")
        let capture = XCTAttachment(screenshot: app.windows["quickCalculation"].screenshot())
        capture.name = "R04-mini-window-24pt"
        capture.lifetime = .keepAlways
        add(capture)
        field.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, original)

        app.typeKey("n", modifierFlags: [.control, .option])
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeKey(.return, modifierFlags: .command)
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertEqual(editor.value as? String, "12 * 4.5 kg")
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
        // Choosing a template shows its fields right on the receipt: no separate step.
        let card = app.buttons["template-tip-split"]
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        card.click()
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
    func testTemplateSearchWithNoMatchesDoesNotCreateANote() {
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        let original = editor.value as? String
        app.typeKey("n", modifierFlags: .command)
        let search = app.textFields["templateSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        search.click()
        search.typeText("zzzznotemplate")
        XCTAssertTrue(app.descendants(matching: .any)["templateNoResults"].firstMatch.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["chooseTemplate"].exists)
        search.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(search.exists)
        search.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(search.waitForNonExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, original)
    }

    @MainActor
    func testTemplateKeyboardNavigationAndFieldEntry() {
        let app = launchApp()
        app.typeKey("n", modifierFlags: .command)
        let budget = app.buttons["template-monthly-budget"]
        XCTAssertTrue(budget.waitForExistence(timeout: 3))
        budget.click()
        app.typeKey(.downArrow, modifierFlags: []) // Monthly budget → Tip and split the bill
        let bill = app.textFields["field-Bill"]
        XCTAssertTrue(bill.waitForExistence(timeout: 3))
        app.typeKey(.return, modifierFlags: [])
        app.typeText("84 EUR")
        XCTAssertEqual(bill.value as? String, "84 EUR")
        app.typeKey(.return, modifierFlags: [])
        app.typeText("15")
        XCTAssertEqual(app.textFields["field-Tip %"].value as? String, "15")
        app.typeKey(.return, modifierFlags: [])
        app.typeText("3")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(bill.waitForNonExistence(timeout: 3))
        XCTAssertTrue((app.textViews["Calculation editor"].value as? String)?.contains("People = 3") == true)
    }

    @MainActor
    func testDuplicateDeleteAndUndoFromTheNotesWorkspace() {
        let app = launchApp()
        let sidebar = app.descendants(matching: .any)["notesSidebar"]
        app.buttons["toggleNotes"].click()
        XCTAssertTrue(sidebar.waitForExistence(timeout: 3))
        app.typeKey("d", modifierFlags: .command)
        let duplicate = sidebar.staticTexts.matching(NSPredicate(format: "value BEGINSWITH %@", "My Calculations copy, modified ")).firstMatch
        XCTAssertTrue(duplicate.waitForExistence(timeout: 3))
        app.typeKey(.delete, modifierFlags: [.command, .shift])
        let delete = app.sheets.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        delete.click()
        XCTAssertTrue(duplicate.waitForNonExistence(timeout: 3))
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(duplicate.waitForExistence(timeout: 3))
    }

    @MainActor
    private func restoreClipboardAfterTest() -> () -> Void {
        let pasteboard = NSPasteboard.general
        let saved = (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
        return {
            pasteboard.clearContents()
            if !saved.isEmpty { pasteboard.writeObjects(saved) }
        }
    }

    @MainActor
    func testCaretSkipsHiddenHeadingPrefixAndBackspaceKeepsThePreviousLine() {
        let app = launchApp(arguments: ["-completionList", "NO"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("# Demo\n42 + 1\n## Section")

        editor.typeKey(.upArrow, modifierFlags: .command)
        editor.typeKey(.leftArrow, modifierFlags: [])
        editor.typeText("New ")
        XCTAssertEqual(editor.value as? String, "# New Demo\n42 + 1\n## Section")

        editor.typeKey(.downArrow, modifierFlags: .command)
        editor.typeKey(.leftArrow, modifierFlags: .command)
        editor.typeKey(.leftArrow, modifierFlags: [])
        editor.typeText("0")
        XCTAssertEqual(editor.value as? String, "# New Demo\n42 + 10\n## Section")

        editor.typeKey(.downArrow, modifierFlags: .command)
        editor.typeKey(.leftArrow, modifierFlags: .command)
        editor.typeKey(.delete, modifierFlags: [])
        XCTAssertEqual(editor.value as? String, "# New Demo\n42 + 10\nSection")
        editor.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(editor.value as? String, "# New Demo\n42 + 10\n## Section")
    }

    @MainActor
    func testWordSelectionReplacesOnlyTheSelectedOccurrenceAndCanBeUndone() {
        let app = launchApp(arguments: ["-completionList", "NO"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("rate = 42\nrate + 1")
        editor.typeKey(.upArrow, modifierFlags: .command)
        editor.typeKey(.rightArrow, modifierFlags: [.option, .shift])
        editor.typeText("cost")
        XCTAssertEqual(editor.value as? String, "cost = 42\nrate + 1")
        editor.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(editor.value as? String, "rate = 42\nrate + 1")
    }

    @MainActor
    func testCopyLineResultShortcutCopiesCurrentResult() throws {
        let restoreClipboard = restoreClipboardAfterTest()
        defer { restoreClipboard() }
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
        let restoreClipboard = restoreClipboardAfterTest()
        defer { restoreClipboard() }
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
        let search = app.textFields["notesSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 2))
        search.click()
        search.typeText("My Calculations")
        let note = sidebar.staticTexts.matching(NSPredicate(format: "value BEGINSWITH %@", "My Calculations, modified ")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 2))

        app.typeKey("s", modifierFlags: [.command, .control])
        XCTAssertTrue(sidebar.waitForNonExistence(timeout: 2))
    }

    @MainActor
    func testClipboardKeyboardActionUpdatesOpenEditor() throws {
        let restoreClipboard = restoreClipboardAfterTest()
        defer { restoreClipboard() }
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
    func testCopyExplanationSteps() {
        let restoreClipboard = restoreClipboardAfterTest()
        defer { restoreClipboard() }
        let app = launchApp(arguments: ["-aiEnabled", "NO"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("# Copy steps\n20 * 3")
        let result = app.descendants(matching: .any)["result-1"]
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        result.rightClick()
        app.descendants(matching: .any)["sumlineMenu"].firstMatch.buttons["Explain"].click()
        let copy = app.buttons["Copy steps"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        copy.click()
        let text = NSPasteboard.general.string(forType: .string) ?? ""
        XCTAssertTrue(text.contains("Calculated by Sumline."), text)
        XCTAssertTrue(text.contains("Result: 60"), text)
    }

    /// The error bar's button is the chip's twin: it repairs the active error line alone, straight into review.
    @MainActor
    func testFixWithSumToolsOnlyFollowsTheActiveError() {
        let app = launchApp(arguments: ["-aiEnabled", "NO", "-errorBar", "YES"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("tickets = 10 EUR\nfuel = tic * 2\nbroken = 5 +\n// End")
        let fix = app.buttons["Fix with SumTools"]
        XCTAssertFalse(fix.exists)
        editor.typeKey(.upArrow, modifierFlags: [])
        editor.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(fix.waitForExistence(timeout: 3))
        fix.click()
        let apply = app.buttons["applyProposal"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.click()
        let corrected = NSPredicate { _, _ in (editor.value as? String ?? "") == "tickets = 10 EUR\nfuel = tickets * 2\nbroken = 5 +\n// End" }
        wait(for: [expectation(for: corrected, evaluatedWith: nil)], timeout: 3)
    }

    /// Sheet S2 · A: right-click on an error line offers Fix This Line (that line alone, into review) and SumTools…;
    /// on a line that is not an error only SumTools… is there.
    @MainActor
    func testEditorMenuOffersFixThisLineOnlyOnAnErrorLine() {
        let app = launchApp(arguments: ["-aiEnabled", "NO"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("tickets = 10 EUR\nfuel = tic * 2\nbroken = 5 +")
        let menu = app.descendants(matching: .any)["sumlineMenu"].firstMatch
        // Rows are 32 pt apart under a 26 pt top inset.
        func line(_ number: Int) -> XCUICoordinate {
            editor.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 160, dy: 26 + 32 * CGFloat(number - 1) + 16))
        }
        // The first line is fine: no Fix, but the panel is one row away.
        line(1).rightClick()
        XCTAssertTrue(menu.buttons["SumTools…"].waitForExistence(timeout: 3))
        XCTAssertFalse(menu.buttons["Fix This Line"].exists)
        app.typeKey(.escape, modifierFlags: [])
        // The second line is an error: Fix This Line repairs it alone.
        line(2).rightClick()
        let fix = menu.buttons["Fix This Line"]
        XCTAssertTrue(fix.waitForExistence(timeout: 3))
        fix.click()
        XCTAssertTrue(app.buttons["applyProposal"].waitForExistence(timeout: 5))
        app.buttons["applyProposal"].click()
        let corrected = NSPredicate { _, _ in (editor.value as? String ?? "") == "tickets = 10 EUR\nfuel = tickets * 2\nbroken = 5 +" }
        wait(for: [expectation(for: corrected, evaluatedWith: nil)], timeout: 3)
        // SumTools… opens the panel, as ⌘J does.
        line(1).rightClick()
        menu.buttons["SumTools…"].click()
        XCTAssertTrue(app.descendants(matching: .any)["sumToolsPanel"].firstMatch.waitForExistence(timeout: 3))
    }

    /// Sheet S2 · A: the chip sits on the caret's error line only and repairs that line alone, ⌘↩ included.
    @MainActor
    func testFixChipRepairsOnlyTheActiveErrorLine() {
        let app = launchApp(arguments: ["-aiEnabled", "NO"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("tickets = 10 EUR\nfuel = tic * 2\nbroken = 5 +")
        let chip = app.buttons["fixLine"]
        // The caret is on the last line, itself an error: the chip names that line.
        XCTAssertTrue(chip.waitForExistence(timeout: 3))
        XCTAssertEqual(chip.label, "Fix line 3 with SumTools")
        editor.typeKey(.upArrow, modifierFlags: [])
        let onSecondLine = NSPredicate { _, _ in chip.exists && chip.label == "Fix line 2 with SumTools" }
        wait(for: [expectation(for: onSecondLine, evaluatedWith: nil)], timeout: 3)
        chip.click()
        XCTAssertTrue(app.buttons["applyProposal"].waitForExistence(timeout: 5))
        XCTAssertFalse(chip.exists, "no chip while a proposal is under review")
        app.buttons["applyProposal"].click()
        let corrected = NSPredicate { _, _ in (editor.value as? String ?? "") == "tickets = 10 EUR\nfuel = tickets * 2\nbroken = 5 +" }
        wait(for: [expectation(for: corrected, evaluatedWith: nil)], timeout: 3)
        // ⌘↩ does the same from the keyboard, on the line the caret is on.
        editor.typeKey(.downArrow, modifierFlags: .command)
        editor.typeKey(.return, modifierFlags: .command)
        XCTAssertTrue(app.buttons["applyProposal"].waitForExistence(timeout: 5))
        app.buttons["discardProposal"].click()
        XCTAssertEqual(editor.value as? String, "tickets = 10 EUR\nfuel = tickets * 2\nbroken = 5 +")
    }

    /// Sheet S3 · E: while a tool works the note stays readable but cannot be edited, and Esc stops the tool.
    @MainActor
    func testEditorIsLockedWhileSumToolsWorks() {
        let app = launchApp(arguments: ["-aiEnabled", "NO", "-uiTestSlowSumTools", "YES"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        let note = "a = 5 +\nb = 2\nc = 3\nd = 4\ne = 5\nf = 6\ng = 7\nh = 8\ni = 9\nj = 10"
        editor.typeText(note)
        app.typeKey("j", modifierFlags: .command)
        let fixAll = app.buttons["Fix All"]
        XCTAssertTrue(fixAll.waitForExistence(timeout: 3))
        fixAll.click()
        // A click outside closes the panel while the tool keeps working; the next one puts the caret back in the note.
        editor.click()
        XCTAssertTrue(app.descendants(matching: .any)["sumToolsPanel"].firstMatch.waitForNonExistence(timeout: 3))
        editor.click()
        editor.typeText("zzz")
        XCTAssertEqual(editor.value as? String, note, "typing is ignored while SumTools works")
        editor.typeKey(.escape, modifierFlags: [])
        editor.click()
        editor.typeText("zzz")
        let typed = NSPredicate { _, _ in (editor.value as? String ?? "").contains("zzz") }
        wait(for: [expectation(for: typed, evaluatedWith: nil)], timeout: 3)
    }

    /// Tidy Up stopped: the card counts the results and "Show which" closes the panel to mark them in the note.
    @MainActor
    func testTidyUpStoppedOffersShowWhich() {
        let app = launchApp(arguments: ["-aiEnabled", "NO", "-uiTestSumToolsAnswers", "YES", "-uiTestTidyStops", "YES"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("flight = 2 * 189 EUR\ntaxi = 3 * 18 EUR\ntotal = flight + taxi")
        app.typeKey("j", modifierFlags: .command)
        let tidy = app.buttons["Tidy Up"]
        XCTAssertTrue(tidy.waitForExistence(timeout: 3))
        tidy.click()
        let showWhich = app.buttons["Show which"]
        XCTAssertTrue(showWhich.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["It would have changed 2 results, so the note was left as it is."].exists)
        showWhich.click()
        XCTAssertTrue(app.descendants(matching: .any)["sumToolsPanel"].firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertEqual(editor.value as? String, "flight = 2 * 189 EUR\ntaxi = 3 * 18 EUR\ntotal = flight + taxi", "marking never edits the note")
    }

    /// The editor's right-click menu keeps the system's Writing Tools and Services next to Sumline's own rows.
    @MainActor
    func testEditorMenuHasWritingToolsAndServices() throws {
        // Needs a Mac where Writing Tools is available and some service takes text; a CI runner may have neither.
        try XCTSkipIf(ProcessInfo.processInfo.environment["CI"] != nil, "Writing Tools and Services depend on the machine")
        let app = launchApp()
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("width = 30 cm + 12 mm")
        editor.typeKey("a", modifierFlags: .command)
        editor.rightClick()
        let menu = app.descendants(matching: .any)["sumlineMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertTrue(menu.buttons["Writing Tools"].exists, menu.debugDescription)
        XCTAssertTrue(menu.buttons["Services"].exists, menu.debugDescription)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(menu.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func testSidebarFiltersByDisplayedTotal() {
        let app = launchApp(arguments: ["-inspectorAtLaunch", "hidden"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("# Heavy luggage\n20 kg\n40 kg\nsum")
        app.typeKey("n", modifierFlags: .command)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.textFields["templateSearch"].waitForNonExistence(timeout: 3))
        editor.click()
        editor.typeText("# Light luggage\n20 kg\n15 kg\nsum")
        app.typeKey("s", modifierFlags: [.command, .control])
        let sidebar = app.descendants(matching: .any)["notesSidebar"]
        let heavy = sidebar.staticTexts.matching(NSPredicate(format: "value BEGINSWITH 'Heavy luggage, modified '")).firstMatch
        let light = sidebar.staticTexts.matching(NSPredicate(format: "value BEGINSWITH 'Light luggage, modified '")).firstMatch
        XCTAssertTrue(heavy.waitForExistence(timeout: 3))
        XCTAssertTrue(light.exists)
        let search = app.textFields["notesSearch"]
        search.click()
        search.typeText("< 50 kg")
        XCTAssertTrue(heavy.waitForNonExistence(timeout: 3))
        XCTAssertTrue(light.exists)
        search.typeKey("a", modifierFlags: .command)
        search.typeText("> 50 kg")
        XCTAssertTrue(heavy.waitForExistence(timeout: 3))
        XCTAssertTrue(light.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func testSidebarOrganizesNotesByFolderPinAndTag() {
        let app = launchApp(arguments: ["-uiTestOrganizedNotes", "YES"])
        app.buttons["toggleNotes"].click()
        let sidebar = app.descendants(matching: .any)["notesSidebar"]
        func card(_ title: String) -> XCUIElement {
            sidebar.staticTexts.matching(NSPredicate(format: "value BEGINSWITH %@", "\(title), modified ")).firstMatch
        }
        let tagged = card("Tagged budget")
        let plain = card("Plain note")
        XCTAssertTrue(tagged.waitForExistence(timeout: 5))
        XCTAssertTrue(plain.exists)
        app.buttons["newFolder"].firstMatch.click()
        let name = app.textFields["folderName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.click()
        name.typeKey("a", modifierFlags: .command)
        name.typeText("Trip ledger")
        name.typeKey(.return, modifierFlags: [])
        let folder = sidebar.descendants(matching: .any)["noteFolder"].firstMatch
        XCTAssertTrue(folder.waitForExistence(timeout: 5))
        tagged.rightClick()
        let move = app.descendants(matching: .any)["sumlineMenu"].firstMatch.buttons["Move to Folder"]
        XCTAssertTrue(move.waitForExistence(timeout: 3))
        move.click()
        let destination = app.descendants(matching: .any)["sumlineMenu"].firstMatch.buttons["Trip ledger"]
        XCTAssertTrue(destination.waitForExistence(timeout: 3))
        destination.click()
        XCTAssertTrue(tagged.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(tagged.frame.minY, folder.frame.minY)

        // The sidebar's own drag gesture reacts to element drags; `coordinate.press(thenDragTo:)` doesn't reach it.
        func drag(_ note: XCUIElement, to destination: XCUIElement) {
            note.click(forDuration: 0.1, thenDragTo: destination)
        }
        drag(plain, to: folder)
        let isInsideFolder = NSPredicate { _, _ in plain.frame.minY > folder.frame.minY }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: isInsideFolder, object: nil)], timeout: 4), .completed)
        folder.click()
        XCTAssertTrue(plain.waitForNonExistence(timeout: 3))
        XCTAssertTrue(tagged.waitForNonExistence(timeout: 3))
        folder.click()
        XCTAssertTrue(plain.waitForExistence(timeout: 3))
        XCTAssertTrue(tagged.waitForExistence(timeout: 3))

        let root = sidebar.staticTexts["sidebarRootNotes"]
        drag(plain, to: root)
        let isOutsideFolder = NSPredicate { _, _ in plain.frame.minY < folder.frame.minY }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: isOutsideFolder, object: nil)], timeout: 4), .completed)
        drag(plain, to: folder)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: isInsideFolder, object: nil)], timeout: 4), .completed)

        tagged.rightClick()
        app.descendants(matching: .any)["sumlineMenu"].firstMatch.buttons["Pin Note"].click()
        XCTAssertTrue(sidebar.staticTexts["Pinned"].waitForExistence(timeout: 3))
        XCTAssertLessThan(tagged.frame.minY, plain.frame.minY)

        app.descendants(matching: .any)["organizeNotes"].firstMatch.click()
        let tagMenu = app.menuItems["Filter by Tag"]
        if tagMenu.exists { tagMenu.hover() }
        let budget = app.menuItems["Budget"]
        XCTAssertTrue(budget.waitForExistence(timeout: 3))
        budget.click()
        XCTAssertTrue(plain.waitForNonExistence(timeout: 3))
        XCTAssertTrue(tagged.exists)
    }

    @MainActor
    func testToolbarActionsKeepTheirPositionsWhenPanelsToggle() {
        let app = launchApp(arguments: ["-inspectorAtLaunch", "hidden"])
        let notes = app.buttons["toggleNotes"]
        let inspector = app.buttons["toggleInspector"]
        let actions = [notes, app.buttons["newCalculation"], app.buttons["sumTools"],
                       app.descendants(matching: .any)["moreActions"].firstMatch]
        XCTAssertTrue(inspector.waitForExistence(timeout: 5))
        XCTAssertTrue(actions.allSatisfy(\.exists))
        let positions = actions.map { $0.frame.midX }
        inspector.click()
        XCTAssertTrue(app.descendants(matching: .any)["inspector"].waitForExistence(timeout: 3))
        for (action, x) in zip(actions, positions) { XCTAssertEqual(action.frame.midX, x, accuracy: 1) }
        notes.click()
        XCTAssertTrue(app.descendants(matching: .any)["notesSidebar"].waitForExistence(timeout: 3))
        for (action, x) in zip(actions, positions) { XCTAssertEqual(action.frame.midX, x, accuracy: 1) }
    }

    @MainActor
    func testHighlightLeavesCalculationTextAndResultIntact() {
        let app = launchApp(arguments: ["-fontSize", "24", "-appearance", "dark"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("Museum: 18 EUR")
        editor.typeKey("h", modifierFlags: [.command, .shift])
        XCTAssertEqual(editor.value as? String, "Museum: 18 EUR")
        XCTAssertTrue(app.descendants(matching: .any)["result-0"].waitForExistence(timeout: 3))
        let image = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        image.name = "Highlighted calculation at 24 pt"
        image.lifetime = .keepAlways
        add(image)
    }

    @MainActor
    func testUpdateECBUsesFakeRates() {
        for fails in ["NO", "YES"] {
            let app = launchApp(arguments: ["-uiTestECBFailure", fails,
                                            "-inspectorAtLaunch", "hidden", "-inspectorVisible", "YES"])
            defer { app.terminate() }
            XCTAssertTrue(app.textViews["Calculation editor"].waitForExistence(timeout: 3))
            XCTAssertFalse(app.descendants(matching: .any)["inspector"].exists)
            app.typeKey(",", modifierFlags: .command)
            // Settings opens on General.
            let update = app.windows["Sumline Settings"].buttons["Update now"]
            XCTAssertTrue(update.waitForExistence(timeout: 3))
            update.click()
            let text = fails == "YES" ? "Couldn’t update ECB rates." : "ECB rates"
            let status = app.windows["Sumline Settings"].staticTexts.matching(
                NSPredicate(format: "label BEGINSWITH %@ OR value BEGINSWITH %@", text, text)
            ).firstMatch
            XCTAssertTrue(status.waitForExistence(timeout: 3), app.windows["Sumline Settings"].debugDescription)
        }
    }

    @MainActor
    func testGeneralPreviewUsesEditorDisplaySettings() {
        for (size, precision, notation, total) in [
            ("15", "2", "standard", "443.3 EUR"),
            ("24", "1", "scientific", "4.4 × 10² EUR"),
            ("24", "0", "standard", "443 EUR"),
        ] {
            let app = launchApp(arguments: ["-fontSize", size, "-precision", precision, "-notation", notation])
            defer { app.terminate() }
            XCTAssertTrue(app.textViews["Calculation editor"].waitForExistence(timeout: 3))
            app.typeKey(",", modifierFlags: .command)
            // General is the first tab of the Settings window, so it is already showing.
            let preview = app.descendants(matching: .any)["displayPreview"].firstMatch
            XCTAssertTrue(preview.waitForExistence(timeout: 5))
            let window = app.windows.containing(.any, identifier: "displayPreview").firstMatch
            let result = preview.staticTexts[total]
            XCTAssertTrue(result.exists, preview.debugDescription)
            let screenshot = XCTAttachment(screenshot: window.screenshot())
            screenshot.name = "Phase-D-\(size)pt-\(precision)-\(notation)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
        }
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
        XCTAssertTrue(app.descendants(matching: .any)["sumlineMenu"].firstMatch.buttons["Copy Result"].exists)
        app.typeKey(.escape, modifierFlags: [])

        app.descendants(matching: .any)["moreActions"].firstMatch.click()
        XCTAssertTrue(app.menuItems["Import Receipt or Document…"].waitForExistence(timeout: 2))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.descendants(matching: .any)["sumTools"].firstMatch.exists)
    }

    /// The glass list lives in its own panel that XCUI can't query, so these check what it does to the text.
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
        XCTAssertEqual(typeWithCompletion([.tab], in: launchApp()), "hotel = 120\nhotpot = 3\nhotel")
    }

    @MainActor
    func testCompletionListChoosesAnotherNameWithArrows() throws {
        XCTAssertEqual(typeWithCompletion([.downArrow, .return], in: launchApp()), "hotel = 120\nhotpot = 3\nhotpot")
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

    /// Fix All with Sumline's own rules: the proposal is reviewed in the inspector's column and applied from there.
    @MainActor
    func testSumToolsProposalIsReviewedAndAppliedFromTheInspectorColumn() throws {
        let app = launchApp(arguments: ["-aiEnabled", "NO", "-inlineSuggestions", "NO", "-completionList", "NO"])
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("fuel = 450 km * 0.08 EUR\nhotel = 90 EUR")

        app.descendants(matching: .any)["sumTools"].firstMatch.click()
        let fixAll = app.buttons["Fix All"]
        XCTAssertTrue(fixAll.waitForExistence(timeout: 2))
        fixAll.click()

        let apply = app.buttons["applyProposal"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        // The editor shows the old line above its fix until the proposal is applied.
        XCTAssertEqual(editor.value as? String, "fuel = 450 km * 0.08 EUR\nfuel = 450 km * 0.08 EUR/km\nhotel = 90 EUR")
        apply.click()
        let applied = NSPredicate { _, _ in editor.value as? String == "fuel = 450 km * 0.08 EUR/km\nhotel = 90 EUR" }
        wait(for: [expectation(for: applied, evaluatedWith: nil)], timeout: 3)
        XCTAssertFalse(apply.exists)
    }

    /// Screenshots for design/redesign/checklist.md. Skipped unless a run sets SHOT_NAME (and optionally SHOT_ARGS,
    /// space-separated launch arguments), e.g. TEST_RUNNER_SHOT_NAME=A-dark TEST_RUNNER_SHOT_ARGS="-AppleInterfaceStyle Dark".
    @MainActor
    func testRedesignScreenshot() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let name = environment["SHOT_NAME"] else { throw XCTSkip("SHOT_NAME not set") }
        let extraArguments = (environment["SHOT_ARGS"] ?? "").split(separator: " ").map(String.init)
        let app = launchApp(arguments: ["-completionList", "NO"] + extraArguments)
        let editor = app.textViews["Calculation editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText("""
        # Expenses
        flights = 2 * 189 EUR
        hotel = 3 * 120 EUR
        tram = 6 * 3.10 EUR
        dinners = 3 * 2 * 28 EUR
        // tips and surprises
        extra = 10% of (flights + hotel)
        total = sum
        each = total / 2
        """)
        let total = app.buttons["result-7"]
        XCTAssertTrue(total.waitForExistence(timeout: 2))
        XCTAssertTrue(total.label.contains("998.4 EUR"), total.label)

        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
