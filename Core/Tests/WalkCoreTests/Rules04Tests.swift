import XCTest
@testable import WalkCore

/// 0.4: one small test per new rule (day letters, Back, skip the whole walk-through, Fantastical, Garmin step).
final class Rules04Tests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testDayLetters() {
        var w = WalkData.examples().week
        XCTAssertEqual(w.days(of: "list_workmorn", part: .morning), [1, 2, 3, 4, 5])
        XCTAssertEqual(w.days(of: "list_sunday", part: .evening), [7])
        XCTAssertEqual(w.usualTime(of: "list_sunday", part: .evening), 19 * 60)
        // On: replaces Saturday evening's nothing, takes the list's usual time.
        XCTAssertNil(w.setDay(6, list: "list_sunday", part: .evening, on: true))
        XCTAssertEqual(w.days(of: "list_sunday", part: .evening), [6, 7])
        XCTAssertEqual(w.time(Slot(6, .evening)), 19 * 60)
        // On over another list: says which one was replaced.
        XCTAssertEqual(w.setDay(1, list: "list_sunday", part: .evening, on: true), "list_workeve")
        // Off: only when that day really runs this list.
        w.setDay(2, list: "list_sunday", part: .evening, on: false)
        XCTAssertEqual(w.listID(Slot(2, .evening)), "list_workeve")
        w.setDay(7, list: "list_sunday", part: .evening, on: false)
        XCTAssertNil(w.listID(Slot(7, .evening)))
        XCTAssertEqual(w.usualTime(of: "list_none", part: .morning), WeekPlan.defaultMorning)
    }

    func testBackAndSkipAll() {
        let data = WalkData.examples()
        var run = Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening, now: now)
        XCTAssertNil(run.back(now: now))                       // nothing before step 1
        run.tick("step_habits", now: now); run.skip("step_tasks", reason: "busy", now: now)
        XCTAssertEqual(run.back(now: now), "step_tasks")       // the skip is taken back
        XCTAssertEqual(run.current?.stepID, "step_tasks")
        XCTAssertEqual(run.record.results[1].reason, "")
        run.skipRest(reason: "later", now: now)
        XCTAssertTrue(run.isFinished)
        XCTAssertEqual(run.record.skipped, 5)
        XCTAssertTrue(run.record.results.dropFirst().allSatisfy { $0.reason == "later" })
        XCTAssertEqual(run.back(now: now), "step_night")       // Back after the end opens the last step again
        XCTAssertFalse(run.isFinished)
        XCTAssertEqual(StepResult.reasons, ["busy", "not needed today", "later", "other"])
    }

    func testCalendarOpensFantasticalAndGarminStep() {
        XCTAssertEqual(AppCatalog.calendarLink("calshow://", fantastical: true), AppCatalog.fantasticalToday)
        XCTAssertEqual(AppCatalog.calendarLink("calshow://", fantastical: true, evening: true), AppCatalog.fantasticalTomorrow)
        XCTAssertEqual(AppCatalog.calendarLink("calshow://", fantastical: false), "calshow://")
        XCTAssertEqual(AppCatalog.calendarLink("amspara://capture", fantastical: true), "amspara://capture")
        XCTAssertNotNil(AppCatalog.entry("fantastical")); XCTAssertNotNil(AppCatalog.entry("garmin"))
        let data = WalkData.examples()
        XCTAssertEqual(data.list("list_workmorn")?.stepIDs.first, "step_garmin")
        XCTAssertEqual(data.step("step_garmin")?.link, AppCatalog.garminOpen)
        // One colour per app (sign rule) still holds with the two new apps.
        XCTAssertEqual(Set(AppCatalog.all.map(\.hex)).count, AppCatalog.all.count)
    }

    func testInstructionsCanBeOpened() {
        // 0.4.1: AMS Instructions answers to amsinstructions:// — one app, its own colour, not teal.
        let entry = AppCatalog.entry("instructions")
        XCTAssertEqual(entry?.links.first?.url, "amsinstructions://")
        XCTAssertEqual(entry?.name, "Instructions")
        XCTAssertNotEqual(entry?.hex, "008080")
        XCTAssertEqual(Set(AppCatalog.all.map(\.hex)).count, AppCatalog.all.count)
        XCTAssertGreaterThanOrEqual(AppCatalog.all.count, 25)
    }
}
