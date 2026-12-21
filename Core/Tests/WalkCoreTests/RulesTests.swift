import XCTest
@testable import WalkCore

/// One small test per rule. Every moment is handed in, in a fixed calendar, so nothing depends on the clock.
final class RulesTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Stockholm")!; c.firstWeekday = 2; return c
    }()
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func testSlotKeyRoundTrip() {
        XCTAssertEqual(Slot.all.count, 14)
        for s in Slot.all { XCTAssertEqual(Slot(key: s.key), s) }
        XCTAssertNil(Slot(key: "8m")); XCTAssertNil(Slot(key: "2x"))
        XCTAssertEqual(Slot(2, .evening).name, "Tuesday evening")
    }

    func testWhichSlotIsNow() {
        // 8 Dec 2026 is a Tuesday.
        XCTAssertEqual(WeekClock.weekday(at(2026, 12, 8), calendar: cal), 2)
        XCTAssertEqual(WeekClock.now(at(2026, 12, 8, 7, 0), calendar: cal).slot, Slot(2, .morning))
        XCTAssertEqual(WeekClock.now(at(2026, 12, 8, 14, 59), calendar: cal).slot, Slot(2, .morning))
        XCTAssertEqual(WeekClock.now(at(2026, 12, 8, 15, 0), calendar: cal).slot, Slot(2, .evening))
        // After midnight the night still belongs to the evening before.
        let late = WeekClock.now(at(2026, 12, 9, 1, 30), calendar: cal)
        XCTAssertEqual(late.slot, Slot(2, .evening)); XCTAssertEqual(late.day, "2026-12-08")
        XCTAssertEqual(WeekClock.now(at(2026, 12, 9, 3, 0), calendar: cal).slot, Slot(3, .morning))
        let next = WeekClock.next(day: "2026-12-13", slot: Slot(7, .evening), calendar: cal)
        XCTAssertEqual(next.slot, Slot(1, .morning)); XCTAssertEqual(next.day, "2026-12-14")
    }

    func testRunTicksSkipsAndTakesBack() {
        let data = WalkData.examples()
        let list = data.list("list_workeve")!
        var run = Run.start(list: list, in: data, day: "2026-12-08", part: .evening, now: at(2026, 12, 8, 20, 30))
        XCTAssertEqual(run.total, 6); XCTAssertEqual(run.place, 1); XCTAssertEqual(run.record.id, "2026-12-08-e")
        XCTAssertEqual(run.current?.stepID, "step_habits"); XCTAssertEqual(run.next?.stepID, "step_tasks")
        run.tick("step_habits"); run.skip("step_tasks")
        XCTAssertEqual(run.current?.stepID, "step_cal"); XCTAssertEqual(run.place, 3)
        run.notDone("step_tasks")                       // taken back: it is up again
        XCTAssertEqual(run.current?.stepID, "step_tasks")
        for r in run.record.results where r.state == .open { run.tick(r.stepID, now: at(2026, 12, 8, 20, 40)) }
        XCTAssertTrue(run.isFinished); XCTAssertNotNil(run.record.endedAt)
        run.notDone("step_night")                       // a tick taken back after the end opens the day again
        XCTAssertFalse(run.isFinished); XCTAssertNil(run.record.endedAt)
    }

    func testShortVersionKeepsOnlyMustSteps() {
        let data = WalkData.examples()
        let run = Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening, short: true)
        XCTAssertEqual(run.record.results.map(\.stepID), ["step_habits", "step_tasks", "step_cal", "step_diary", "step_night"])
        XCTAssertEqual(data.minutes(of: data.list("list_workeve")!), 12)
        XCTAssertEqual(data.minutes(of: data.list("list_workeve")!, short: true), 10)
    }

    func testStepTicksItselfWhenNothingIsOpenThere() {
        let data = WalkData.examples()
        var run = Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening)
        let ticked = run.selfTickWhileNothingOpen { $0 == "step_habits" }
        XCTAssertEqual(ticked, ["step_habits"])
        XCTAssertEqual(run.record.results[0].state, .selfDone)
        XCTAssertEqual(run.current?.stepID, "step_tasks")
    }

    func testComingBackTooSoonDoesNotTick() {
        let t = at(2026, 12, 8, 20, 30)
        XCTAssertFalse(ReturnRule.ticks(openedAt: t, returnedAt: t.addingTimeInterval(1)))
        XCTAssertTrue(ReturnRule.ticks(openedAt: t, returnedAt: t.addingTimeInterval(20)))
        // A system question over the app is not a visit; neither is coming back the next morning.
        XCTAssertFalse(ReturnRule.ticks(openedAt: t, returnedAt: t.addingTimeInterval(20), wentAway: false))
        XCTAssertFalse(ReturnRule.ticks(openedAt: t, returnedAt: t.addingTimeInterval(9 * 3600)))
    }

    func testAStepTwiceInAListIsWalkedOnce() {
        var data = WalkData.examples()
        data.lists[0].stepIDs = ["step_habits", "step_tasks", "step_habits"]
        var run = Run.start(list: data.lists[0], in: data, day: "2026-12-08", part: .evening)
        XCTAssertEqual(run.record.results.map(\.stepID), ["step_habits", "step_tasks"])
        XCTAssertEqual(run.selfTickWhileNothingOpen { _ in true }.count, 2)      // ends, never loops
        XCTAssertTrue(run.isFinished)
    }

    func testAWalkUnderWayKeepsItsSlotForAnHour() {
        var data = WalkData.examples()
        var run = Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening, now: at(2026, 12, 9, 2, 50))
        run.tick("step_habits", now: at(2026, 12, 9, 2, 58))
        data.runs = [run.record]
        // 03:01: the clock says Wednesday morning, the walk-through is still on screen.
        XCTAssertEqual(WeekClock.shown(at(2026, 12, 9, 3, 1), data: data, calendar: cal).slot, Slot(2, .evening))
        XCTAssertEqual(WeekClock.shown(at(2026, 12, 9, 3, 1), data: data, calendar: cal).day, "2026-12-08")
        // An hour after the last touch it lets go.
        XCTAssertEqual(WeekClock.shown(at(2026, 12, 9, 4, 0), data: data, calendar: cal).slot, Slot(3, .morning))
        XCTAssertEqual(WeekClock.previous(day: "2026-12-14", slot: Slot(1, .morning), calendar: cal).slot, Slot(7, .evening))
        XCTAssertEqual(WeekClock.previous(day: "2026-12-14", slot: Slot(1, .morning), calendar: cal).day, "2026-12-13")
    }

    func testMonthMarks() {
        var data = WalkData.examples()
        let list = data.list("list_workeve")!
        var full = Run.start(list: list, in: data, day: "2026-12-01", part: .evening)
        for r in full.record.results { full.tick(r.stepID) }
        var part = Run.start(list: list, in: data, day: "2026-12-02", part: .evening)
        part.tick("step_habits"); for r in part.record.results where r.state == .open { part.skip(r.stepID) }
        data.runs = [full.record, part.record]
        let month = History.month(data, containing: at(2026, 12, 8), today: at(2026, 12, 8, 21, 0), calendar: cal)
        XCTAssertEqual(month.count, 31)
        XCTAssertEqual(month[0].evening, .full)
        XCTAssertEqual(month[1].evening, .part)
        XCTAssertEqual(month[2].evening, .skipped)          // 3 Dec, Thursday: planned, no walk-through
        XCTAssertEqual(month[4].evening, .none)             // 5 Dec, Saturday evening has no list: it stays blank
        XCTAssertEqual(month[7].evening, .none)             // today's evening is still to come
        XCTAssertEqual(month[7].morning, .skipped)          // today's morning is past and was planned
        XCTAssertEqual(month[20].evening, .none)            // the future is blank
        XCTAssertTrue(month[7].isToday)
        // Before the very first walk-through nothing counts as skipped.
        data.runs = [part.record]
        XCTAssertEqual(History.month(data, containing: at(2026, 12, 8), today: at(2026, 12, 8, 21, 0), calendar: cal)[0].evening, .none)
    }

    func testMostSkipped() {
        var data = WalkData.examples()
        let list = data.list("list_workeve")!
        for day in ["2026-12-01", "2026-12-02", "2026-12-03"] {
            var run = Run.start(list: list, in: data, day: day, part: .evening)
            for r in run.record.results { if r.stepID == "step_budget" || (r.stepID == "step_diary" && day != "2026-12-01") { run.skip(r.stepID) } else { run.tick(r.stepID) } }
            data.runs.append(run.record)
        }
        let top = History.mostSkipped(data, today: at(2026, 12, 8), calendar: cal)
        XCTAssertEqual(top.map(\.title), ["Budget", "Diary in PARAGON"])
        XCTAssertEqual(top.map(\.times), [3, 2])
    }

    func testRemindersPlan() {
        var data = WalkData.examples()
        // Tuesday 8 Dec 12:00: this evening 20:30 is first; this morning 07:00 is already past.
        var plan = Reminders.plan(data, from: at(2026, 12, 8, 12, 0), days: 2, calendar: cal)
        XCTAssertEqual(plan.map(\.id), ["walk.2026-12-08-e", "walk.2026-12-09-m", "walk.2026-12-09-e"])
        XCTAssertEqual(plan[0].date, at(2026, 12, 8, 20, 30))
        XCTAssertEqual(plan[0].title, "Evening walk-through")
        XCTAssertEqual(plan[0].body, "Workday evening \u{00B7} 6 steps \u{00B7} about 12 min")
        // A slot switched to quiet gets none; a walk-through already started gets none.
        data.week.quiet = ["3m"]
        data.runs = [Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening).record]
        plan = Reminders.plan(data, from: at(2026, 12, 8, 12, 0), days: 2, calendar: cal)
        XCTAssertEqual(plan.map(\.id), ["walk.2026-12-09-e"])
        // Saturday evening has no list: nothing.
        XCTAssertTrue(Reminders.plan(data, from: at(2026, 12, 12, 12, 0), days: 1, calendar: cal).isEmpty)
    }

    func testTilesFromThePhone() {
        let day = cal.startOfDay(for: at(2026, 12, 9))
        let none = TileMaker.calendar(events: [], dayStart: day, dayWord: "tomorrow", calendar: cal)
        XCTAssertTrue(none.nothingOpen); XCTAssertEqual(none.figure, "Free")
        let some = TileMaker.calendar(events: [
            DayEvent(title: "Lunch", start: at(2026, 12, 9, 12, 0), end: at(2026, 12, 9, 13, 0)),
            DayEvent(title: "Dentist", start: at(2026, 12, 9, 9, 0), end: at(2026, 12, 9, 10, 0)),
        ], dayStart: day, dayWord: "tomorrow", calendar: cal)
        XCTAssertEqual(some.figure, "2 events"); XCTAssertEqual(some.line, "first 09:00 Dentist"); XCTAssertFalse(some.nothingOpen)
        if case .strip(let blocks) = some.graphic { XCTAssertEqual(blocks.count, 2); XCTAssertEqual(blocks[0].lowerBound, 3.0 / 16, accuracy: 0.001) } else { XCTFail("no strip") }

        XCTAssertEqual(TileMaker.sleep(minutes: 380).figure, "6 h 20")
        XCTAssertFalse(TileMaker.sleep(minutes: nil).hasFigures)
        let w = TileMaker.weather(low: -2.4, high: 3.2, wetHours: [14, 15, 16], snow: true, dayWord: "tomorrow")
        XCTAssertEqual(w.figure, "\u{2212}2\u{00B0} / 3\u{00B0}"); XCTAssertEqual(w.line, "snow 14\u{2013}17")
        XCTAssertEqual(TileMaker.weather(low: 5, high: 9, wetHours: [], snow: false, dayWord: "today").line, "dry today")
    }

    func testSampleAndCatalogHoldTogether() {
        let data = WalkData.sample(now: at(2026, 12, 8, 20, 31), running: true, calendar: cal)
        // Every step of every list exists, every app and tile named by a step is in the catalog.
        for list in data.liveLists { XCTAssertEqual(data.steps(of: list).count, list.stepIDs.count, list.name) }
        for s in data.liveSteps {
            if !s.app.isEmpty { XCTAssertNotNil(AppCatalog.entry(s.app), s.app) }
            if !s.tile.isEmpty { XCTAssertNotNil(TileCatalog.entry(s.tile), s.tile) }
        }
        for t in TileCatalog.all { XCTAssertNotNil(AppCatalog.entry(t.app), t.key); XCTAssertTrue(TileReading.sample(t.key).hasFigures, t.key) }
        XCTAssertEqual(TileCatalog.all.count, 21)   // 0.6: +Big 12S, Steps, Move, Heart, Daylight
        XCTAssertEqual(Set(AppCatalog.all.map(\.key)).count, AppCatalog.all.count)
        // The walk-through under way: first step ticked by itself, PARAGON is up.
        let run = data.run(day: "2026-12-08", part: .evening)!
        XCTAssertEqual(run.results[0].state, .selfDone); XCTAssertEqual(Run(record: run).current?.title, "PARAGON")
        XCTAssertFalse(AppCatalog.all.contains { $0.hex.lowercased() == "008080" })
    }
}
