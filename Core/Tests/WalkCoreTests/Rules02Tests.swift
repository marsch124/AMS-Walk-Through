import XCTest
@testable import WalkCore

/// 0.2: one small test per new rule. Fixed Stockholm calendar, every moment handed in.
final class Rules02Tests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Stockholm")!; c.firstWeekday = 2; return c
    }()
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func testRepeats() {
        // Every other week alternates, also across New Year (2026 has an ISO week 53).
        let a = StepRepeat.everyOther(startingWeekOf: at(2026, 12, 21), calendar: cal)
        XCTAssertTrue(a.isDue(day: "2026-12-21", calendar: cal))
        XCTAssertFalse(a.isDue(day: "2026-12-28", calendar: cal))
        XCTAssertTrue(a.isDue(day: "2027-01-04", calendar: cal))
        XCTAssertFalse(a.isDue(day: "2027-01-11", calendar: cal))
        XCTAssertTrue(StepRepeat.monthFirst.isDue(day: "2026-12-07", calendar: cal))
        XCTAssertFalse(StepRepeat.monthFirst.isDue(day: "2026-12-08", calendar: cal))
        var data = WalkData.examples()
        data.steps[data.steps.firstIndex { $0.id == "step_habits" }!].repeats = StepRepeat.everyOther(startingWeekOf: at(2026, 12, 15), calendar: cal)
        let list = data.list("list_workeve")!
        XCTAssertEqual(Run.start(list: list, in: data, day: "2026-12-08", part: .evening, now: at(2026, 12, 8, 20)).total, 5)
        XCTAssertEqual(Run.start(list: list, in: data, day: "2026-12-15", part: .evening, now: at(2026, 12, 15, 20)).total, 6)
    }

    func testAwayAndHolidays() {
        var data = WalkData.examples()
        data.week.away = [AwaySpan(from: "2026-12-24", to: "2026-12-20")]        // given backwards: put in order
        XCTAssertEqual(data.week.away[0].from, "2026-12-20")
        XCTAssertNil(WeekClock.plannedList(day: "2026-12-22", part: .evening, data: data, calendar: cal))
        XCTAssertNotNil(WeekClock.plannedList(day: "2026-12-25", part: .evening, data: data, calendar: cal))
        // Christmas Day 2026 is a Friday: it walks Sunday's evening list.
        XCTAssertEqual(WeekClock.plannedList(day: "2026-12-25", part: .evening, data: data, calendar: cal)?.id, "list_sunday")
        data.week.holidaysAsSunday = false
        XCTAssertEqual(WeekClock.plannedList(day: "2026-12-25", part: .evening, data: data, calendar: cal)?.id, "list_frieve")
        // No reminders on days away.
        data.week.away = [AwaySpan(from: "2026-12-08", to: "2026-12-31")]
        XCTAssertTrue(Reminders.plan(data, from: at(2026, 12, 8, 6), days: 7, calendar: cal).isEmpty)
    }

    func testCopyDay() {
        var w = WalkData.examples().week
        w.quiet = ["5e"]
        w.copy(day: 5, to: [1, 6])
        XCTAssertEqual(w.lists["1e"], "list_frieve"); XCTAssertEqual(w.lists["6e"], "list_frieve")
        XCTAssertEqual(w.times["6e"], 21 * 60); XCTAssertTrue(w.quiet.contains("6e"))
    }

    func testPauseAddNoteReason() {
        var data = WalkData.examples()
        var run = Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening, now: at(2026, 12, 8, 20))
        XCTAssertEqual(run.minutesLeft { data.step($0)?.minutes ?? 1 }, 2 + 3 + 1 + 2 + 3 + 1)
        run.tick("step_habits")
        run.addForToday(data.step("step_reading")!)
        XCTAssertEqual(run.record.results[2].stepID, "step_reading"); XCTAssertTrue(run.record.results[2].extra)   // right after the step on screen
        run.addForToday(data.step("step_reading")!)                // never twice
        XCTAssertEqual(run.total, 7)
        run.setNote("step_habits", "all seven")
        run.skip("step_reading", reason: "no time")
        XCTAssertEqual(run.record.results[2].reason, "no time")
        run.notDone("step_reading"); XCTAssertEqual(run.record.results[2].reason, "")
        run.setPaused(true); XCTAssertTrue(run.record.paused)
        // A paused walk stays on screen for 12 hours, an unpaused one for 1.
        data.runs = [run.record]
        data.runs[0].meta.modifiedAt = at(2026, 12, 8, 21)
        XCTAssertEqual(WeekClock.shown(at(2026, 12, 9, 6, 30), data: data, calendar: cal).day, "2026-12-08")
        // …but it gives way once the next place's reminder time has come (second review).
        XCTAssertEqual(WeekClock.shown(at(2026, 12, 9, 7, 30), data: data, calendar: cal).day, "2026-12-09")
        data.runs[0].paused = false
        XCTAssertEqual(WeekClock.shown(at(2026, 12, 9, 8), data: data, calendar: cal).day, "2026-12-09")
        // The new fields survive the file.
        let back = try! JSONDecoder.app.decode(WalkData.self, from: try! JSONEncoder.app.encode(data))
        XCTAssertEqual(back.runs[0].results[0].note, "all seven"); XCTAssertEqual(back.format, 2)
    }

    func testNudge() {
        let data = WalkData.examples()
        let plain = Reminders.plan(data, from: at(2026, 12, 8, 6), days: 1, calendar: cal)
        let nudged = Reminders.plan(data, from: at(2026, 12, 8, 6), days: 1, nudge: true, calendar: cal)
        XCTAssertEqual(nudged.count, plain.count * 2)
        XCTAssertEqual(nudged.first { $0.id.hasSuffix(".nudge") }?.date, at(2026, 12, 8, 7, 20))
        // After the reminder time but before the nudge: only the nudge is still to come.
        XCTAssertEqual(Reminders.plan(data, from: at(2026, 12, 8, 7, 10), days: 1, nudge: true, calendar: cal).filter { $0.slotKey == "2m" }.count, 1)
    }

    func testGlanceFile() {
        let json = #"{"tile":"tasks","figure":"4 tomorrow","line":"3 picked","dots":[4,3],"doneToday":true,"updated":"2026-12-08T19:00:00Z"}"#
        let g = try! JSONDecoder().decode(GlanceFile.self, from: Data(json.utf8))
        let r = g.reading(now: at(2026, 12, 8, 21))!
        XCTAssertEqual(r.graphic, .dots(total: 4, filled: 3)); XCTAssertTrue(r.nothingOpen)
        XCTAssertNil(g.reading(now: at(2026, 12, 11, 21)))               // older than 36 h
        XCTAssertNil(GlanceFile(tile: "nope", figure: "1").reading(now: Date()))
    }

    func testTileRowsAndColours() {
        let rows = TileSize.rows(["a", "b", "c", "d", "e"], size: { $0 == "b" ? .wide : $0 == "d" ? .large : .small })
        XCTAssertEqual(rows, [["a", "b"], ["c"], ["d"], ["e"]])
        for t in TileCatalog.all { XCTAssertEqual(t.hex, TileCatalog.hex(t), t.key) }   // a tile has its app's colour
        var b = BoardPlan(tiles: ["a"]); XCTAssertEqual(b.tiles(.evening), ["a"])
        b.set(.evening, ["z"]); XCTAssertEqual(b.tiles(.morning), ["a"]); XCTAssertEqual(b.tiles(.evening), ["z"])
    }

    func testHistoryNumbersAndFile() {
        var data = WalkData.examples()
        var run = Run.start(list: data.list("list_workeve")!, in: data, day: "2026-12-08", part: .evening, now: at(2026, 12, 8, 20))
        for r in run.record.results { run.tick(r.stepID, now: at(2026, 12, 8, 20, 12)) }
        run.setNote("step_habits", "a, \"b\"")
        data.runs = [run.record]
        XCTAssertEqual(History.minutesPerWeek(data, weeks: 1, today: at(2026, 12, 9), calendar: cal).first?.minutes, 12)
        let csv = History.csv(data)
        XCTAssertTrue(csv.hasPrefix("Day,Part,List,Step,App,State,Reason,Note\n"))
        XCTAssertTrue(csv.contains("\"a, \"\"b\"\"\""))
    }
}
