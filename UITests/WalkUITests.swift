import XCTest

/// One screen test per screen; things are found by their identifier. Invented data only (`-demo`), a fixed clock
/// (Tuesday 8 Dec 2026, 20:31), never iCloud.
final class WalkUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @discardableResult
    private func launch(_ extra: [String] = [], look: String = "light") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoTime", "2026-12-08T20:31", "-look", look] + extra
        app.launch()
        return app
    }
    private func find(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 8) -> XCUIElement {
        let e = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "missing: \(id)")
        return e
    }

    func testWelcomeStartsWithExamples() {
        let app = launch(["-empty"])
        find(app, "welcome-examples").tap()
        XCTAssertEqual(find(app, "today-title").label, "Tuesday evening")
        find(app, "today-start")
    }

    func testWalkThroughTicksSkipsAndFinishes() {
        let app = launch()
        find(app, "today-start").tap()
        // Tracking has nothing open in the sample: it ticked by itself, PARAGON is up as step 2 of 6.
        XCTAssertEqual(find(app, "run-title").label, "PARAGON")
        XCTAssertTrue(find(app, "run-place").label.hasPrefix("About "))   // 0.6.4: no "Step 2 of 6"
        find(app, "run-done").tap()
        XCTAssertEqual(find(app, "run-title").label, "Calendar")
        find(app, "run-not-done").tap()                       // the tick is taken back: PARAGON is up again
        XCTAssertEqual(find(app, "run-title").label, "PARAGON")
        find(app, "run-skip").tap(); find(app, "skip-question"); find(app, "skip-step").tap()
        for _ in 0..<4 { find(app, "run-done").tap() }
        XCTAssertEqual(find(app, "finished-title").label, "Done for tonight")
    }

    /// 0.6.8: a new step — type in the search above the app grid, pick, and see the app on the card.
    func testSearchAboveTheGrids() {
        let app = launch()
        find(app, "today-start").tap(); find(app, "run-add-step").tap(); find(app, "today-new-step").tap()
        let field = app.textFields["step-app-search"]
        XCTAssertTrue(field.waitForExistence(timeout: 8)); field.tap(); field.typeText("gar")
        let cell = find(app, "step-app-garage")
        XCTAssertFalse(app.buttons["step-app-none"].exists)
        XCTAssertTrue(app.buttons["step-app-other"].exists)
        let x = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); x.name = "appgrid"; x.lifetime = .keepAlways; add(x)
        cell.tap()
        XCTAssertEqual(find(app, "step-title").value as? String, "Garage")
    }

    /// 0.6.8: "Walk another list now" — type, pick, and that list runs.
    func testWalkAnotherList() {
        let app = launch()
        find(app, "today-other-list").tap()
        let field = app.textFields["today-list-search"]
        XCTAssertTrue(field.waitForExistence(timeout: 8)); field.typeText("sund")
        let row = find(app, "today-list-row-Sunday review")
        row.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        find(app, "run-done")
    }

    func testBoardShowsTilesAndChooser() {
        let app = launch(["-tab", "board"])
        find(app, "board-screen")
        for key in ["wealth", "budget", "calendar", "seedboard"] { find(app, "tile-\(key)") }
        find(app, "board-choose").tap()
        find(app, "tiles-row-wealth")
        find(app, "tiles-save").tap()
    }

    func testPlanPlaceSheetAndList() {
        let app = launch(["-tab", "plan"])
        find(app, "week-cell-2e").tap()
        find(app, "place-list-list_workeve")
        find(app, "place-cancel").tap()
        find(app, "plan-list-list_workeve").tap()
        find(app, "list-step-step_tasks")
    }

    func testHistoryMonth() {
        let app = launch(["-tab", "history"])
        XCTAssertEqual(find(app, "history-month-title").label, "December 2026")
        find(app, "history-skipped-card")
        find(app, "history-prev").tap()
        XCTAssertEqual(find(app, "history-month-title").label, "November 2026")
    }

    func testSettingsGuideAndVersion() {
        let app = launch(["-settings"])
        find(app, "settings-reminders")
        app.swipeUp()                                   // How it works sits below the fold
        find(app, "settings-guide")
        app.staticTexts["How it works"].firstMatch.tap()   // the link's own id sits on a frame that takes no tap
        find(app, "guide-screen")
    }

    /// 0.2: the new screens open and close (copy a day, Try it, Year, evening Board, Test all links).
    func testNewScreensOf02() {
        var app = launch(["-tab", "plan"])
        find(app, "week-day-1").tap(); find(app, "copy-day-5").tap(); find(app, "copy-cancel").tap()
        find(app, "plan-away-add")
        find(app, "plan-list-list_workeve").tap(); find(app, "list-try").tap()
        find(app, "try-next").tap(); find(app, "try-done").tap()
        app = launch(["-tab", "history"])
        app.segmentedControls["history-span"].buttons["Year"].tap(); find(app, "history-year-title")
        app = launch(["-tab", "board"])
        app.segmentedControls["board-part"].buttons.element(boundBy: 0).tap(); find(app, "tile-wealth")
        app = launch(["-running"])
        find(app, "run-skip").tap(); find(app, "run-reason-busy").tap(); find(app, "skip-step").tap()
        find(app, "run-pause").tap(); find(app, "run-carry-on")
    }

    /// 0.4: day letters, Back, skip the whole walk-through, New step for today, Settings as a tab.
    func testNewOf04() {
        var app = launch(["-tab", "plan"])
        let sat = find(app, "plan-day-list_sunday-6")
        sat.tap()                                            // Sunday review now also runs on Saturday evening
        XCTAssertTrue(find(app, "week-cell-6e").label.contains("Sunday review"))
        find(app, "plan-day-list_sunday-6").tap()            // and off again
        XCTAssertTrue(find(app, "week-cell-6e").label.contains("empty"))
        app.tabBars.buttons["Settings"].tap(); find(app, "settings-calendar-app")
        app = launch()
        find(app, "today-start").tap()
        find(app, "run-done").tap()
        XCTAssertEqual(find(app, "run-title").label, "Calendar")
        find(app, "run-back").tap()
        XCTAssertEqual(find(app, "run-title").label, "PARAGON")
        find(app, "run-add-step").tap(); find(app, "today-new-step"); find(app, "add-today-cancel").tap()
        find(app, "run-skip").tap(); find(app, "run-reason-later").tap(); find(app, "skip-all").tap()
        XCTAssertEqual(find(app, "finished-title").label, "Done for tonight")
    }

    /// 0.6: the live Board — Now card, progress ring, "Needs you" first, change arrows, the card a tap opens.
    func testLiveBoard06() {
        let app = launch(["-tab", "board", "-running"])
        find(app, "board-now"); find(app, "board-progress")
        XCTAssertTrue(app.buttons["Go on"].waitForExistence(timeout: 5))   // a Button's own id is swallowed here
        XCTAssertTrue(find(app, "tile-budget").label.contains("needs you"))
        XCTAssertTrue(find(app, "tile-wealth").label.contains("+18"))
        for key in ["steps", "move", "heart", "daylight", "big12s"] { find(app, "tile-\(key)") }
        find(app, "tile-wealth").tap()
        find(app, "tile-detail"); find(app, "detail-week"); find(app, "detail-lines"); find(app, "detail-open")
        find(app, "detail-done").tap()
        app.buttons["Go on"].tap(); find(app, "run-title")
    }

    /// 0.6.4: the calmer step card and the two buttons after Done (pictures with SHOTS).
    func testStepCard064() {
        for look in ["light", "dark"] {
            let app = launch(["-running"], look: look)
            find(app, "run-done").tap()
            let note = find(app, "run-note"), not = find(app, "run-not-done")
            XCTAssertEqual(note.frame.width, not.frame.width, accuracy: 1)
            XCTAssertFalse(find(app, "run-place").label.contains("Step"))
            if let folder = ProcessInfo.processInfo.environment["SHOTS"] {
                sleep(1)
                let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
                try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(device)-064-\(look).png"))
            }
            note.tap(); XCTAssertTrue(app.alerts.textFields.firstMatch.waitForExistence(timeout: 5))
        }
    }

    /// The pictures for How it works and for checking by eye — only with TEST_RUNNER_SHOTS=<folder>.
    func testPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { throw XCTSkip("no SHOTS folder") }
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        func shot(_ name: String, _ look: String) {
            sleep(1)
            let url = URL(fileURLWithPath: folder).appendingPathComponent("\(device)-\(name)-\(look == "light" ? "day" : "night").png")
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        }
        for look in ["light", "dark"] {
            var app = launch(look: look)
            shot("today", look)
            app = launch(["-running"], look: look)
            find(app, "run-title"); shot("run", look)
            app = launch(["-tab", "board", "-running"], look: look)
            find(app, "tile-wealth"); shot("board", look)
            find(app, "tile-wealth").tap(); find(app, "detail-lines"); shot("tile", look)
            app = launch(["-tab", "plan"], look: look)
            find(app, "week-cell-2e"); shot("week", look)
            find(app, "week-cell-2e").tap(); find(app, "place-cancel"); shot("place", look)
            find(app, "place-cancel").tap()
            find(app, "plan-list-list_workeve").tap(); find(app, "list-step-step_tasks"); shot("list", look)
            find(app, "list-step-step_tasks").tap(); find(app, "step-save"); shot("step", look)
            // 0.4 fix: close the step first — on the iPad the list's Cancel sits under the step sheet.
            find(app, "step-cancel").tap()
            // On the iPad the list sits in the middle column; its Cancel may be gone once nothing changed.
            let cancel = app.descendants(matching: .any).matching(identifier: "list-cancel").firstMatch
            if cancel.waitForExistence(timeout: 3), cancel.isHittable { cancel.tap() }
            app = launch(["-tab", "plan"], look: look)
            if device == "iphone" { app.swipeUp() }
            find(app, "plan-day-list_sunday-7"); shot("plan2", look)
            app = launch(["-tab", "plan"], look: look)
            find(app, "week-day-5").tap(); find(app, "copy-day-2").tap(); find(app, "copy-day-3").tap(); shot("copy", look)   // Friday: on the iPad Monday sits under the tab bar
            // The iPad round needs only the screens above; the rest are iPhone pictures.
            if device == "ipad" { continue }
            app = launch(["-tab", "plan"], look: look)
            find(app, "plan-list-list_workeve").tap(); find(app, "list-try").tap(); find(app, "try-next").tap(); shot("try", look)
            app = launch(["-running"], look: look)
            find(app, "run-skip").tap(); find(app, "run-reason-busy"); shot("skip", look)
            find(app, "skip-cancel").tap(); find(app, "run-add-step").tap(); find(app, "today-new-step"); shot("addtoday", look)
            app = launch(["-tab", "history"], look: look)
            find(app, "history-month-title"); shot("history", look)
            app.swipeUp(); find(app, "history-minutes"); shot("history2", look)
            app.swipeDown(); app.segmentedControls["history-span"].buttons["Year"].tap(); find(app, "history-year-title"); shot("year", look)
            app = launch(["-settings"], look: look)
            find(app, "settings-reminders"); shot("settings", look)
            app.swipeUp(); find(app, "settings-guide"); app.staticTexts["How it works"].firstMatch.tap(); find(app, "guide-screen"); shot("guide", look)
        }
    }
}
