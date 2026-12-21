import XCTest
@testable import WalkCore

/// 0.6: the live Board and the apps from his note of 21 Dec 2026 (invented figures only).
final class Rules06Tests: XCTestCase {
    func testNewAppsAndTiles() throws {
        XCTAssertEqual(AppCatalog.entry("orderjourney")?.links.first?.url, "amsorderjourney://")
        XCTAssertEqual(AppCatalog.entry("inventory")?.links.first?.url, "amsinventory://")
        XCTAssertEqual(AppCatalog.entry("backup")?.links.map(\.url), ["amsbackup://today", "amsbackup://session"])
        XCTAssertEqual(AppCatalog.entry("ferment")?.links.first?.url, "amsfermentlog://")
        XCTAssertEqual(Set(AppCatalog.all.map(\.hex)).count, AppCatalog.all.count)
        for k in TileCatalog.new06 { XCTAssertNotNil(TileCatalog.entry(k), k) }
        // New tiles go once at the end of both Boards; tiles he already has stay where he put them.
        let b = BoardPlan(tiles: ["steps", "tasks"], evening: ["habits"]).adding(TileCatalog.new06)
        XCTAssertEqual(b.tiles, ["steps", "tasks", "big12s", "move", "heart", "daylight"])
        XCTAssertEqual(b.evening, ["habits", "big12s", "move", "heart", "daylight"])
        XCTAssertEqual(b.adding(TileCatalog.new06), b)
    }

    func testGlanceFileNewFields() throws {
        let now = ISO8601DateFormatter().date(from: "2026-12-21T10:00:00Z")!
        let json = #"{"tile":"ferment","figure":"5 jars","line":"Kimchi ready tomorrow","needsYou":true,"change":"+1 jar","trend":"up","details":["Kimchi day 6 of 7"," ","Sauerkraut day 9 of 14"],"updated":"2026-12-21T09:00:00Z"}"#
        let r = try XCTUnwrap(try JSONDecoder().decode(GlanceFile.self, from: Data(json.utf8)).reading(now: now))
        XCTAssertTrue(r.needsYou); XCTAssertEqual(r.change, "+1 jar"); XCTAssertEqual(r.trend, .up)
        XCTAssertEqual(r.details, ["Kimchi day 6 of 7", "Sauerkraut day 9 of 14"])
        // Older files without the new fields still read; a change without a trend counts as flat.
        let old = try JSONDecoder().decode(GlanceFile.self, from: Data(#"{"tile":"habits","figure":"4 of 6","change":"same"}"#.utf8))
        XCTAssertEqual(old.reading(now: now)?.needsYou, false); XCTAssertEqual(old.reading(now: now)?.trend, .flat)
        // Needs-you tiles come first; his order is kept inside each group.
        XCTAssertEqual(BoardOrder.shown(["a", "b", "c", "d"]) { $0 == "c" || $0 == "d" }, ["c", "d", "a", "b"])
    }

    func testChangeDaylightAndNowStrip() throws {
        // (also the review fixes of 21 Dec, below)
        XCTAssertEqual(Change.count(8200, 7000, unit: "steps")?.0, "+1\u{202F}200 steps")
        XCTAssertEqual(Change.count(5, 6, unit: "bpm")?.1, .down)
        XCTAssertEqual(Change.minutes(380, 312)?.0, "+1 h 08")
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        // Stockholm, midwinter: about 6 h of light, sunrise near 08:44, sunset near 14:48.
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let sun = try XCTUnwrap(Daylight.sun(on: day, latitude: 59.3, longitude: 18.1, calendar: cal))
        XCTAssertEqual(cal.component(.hour, from: sun.rise), 8); XCTAssertEqual(cal.component(.hour, from: sun.set), 14)
        let d = Daylight.reading(day: day, latitude: 59.3, longitude: 18.1, calendar: cal, now: day)
        XCTAssertTrue(d.figure.hasPrefix("6 h")); XCTAssertEqual(d.week.count, 7)
        XCTAssertNil(Daylight.sun(on: day, latitude: 78.2, longitude: 15.6, calendar: cal))   // polar night: no tile figures
        // The Now strip: the next event, rain ahead, the sunset.
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 11, minute: 18))!
        let dentist = DayEvent(title: "Dentist", start: now.addingTimeInterval(42 * 60), end: now.addingTimeInterval(90 * 60))
        let items = NowStrip.items(now: now, events: [dentist], wetHours: [9, 14, 15, 16], snow: false, sun: sun, calendar: cal)
        XCTAssertEqual(items.map(\.text).prefix(2), ["Dentist in 42 min", "Rain from 14:00"])
        XCTAssertTrue(items[2].text.hasPrefix("Sunset 14:"))
        XCTAssertEqual(NowStrip.items(now: now, events: [], wetHours: [11, 12], snow: true, sun: nil, calendar: cal).first?.text, "Snow now, until 13:00")
        XCTAssertEqual(NowStrip.items(now: now, events: [], wetHours: [11, 22, 23], snow: false, sun: nil, calendar: cal).first?.text, "Rain now, until 12:00")
        // Review fixes: steps compare with yesterday by this time; the average is in steps, not thousands.
        let s = BodyTiles.steps(today: 3000, yesterdaySoFar: 2500, yesterday: 9000, week: [7, 7, 7, 7, 7, 7, 3])
        XCTAssertEqual(s.change, "+500 steps"); XCTAssertTrue(s.details.contains("Average of the 6 days before: 7\u{202F}000"))
        // A file from an earlier day: figure kept, but no Needs you, no change, no tick; needsYouFrom lights up on time.
        let old = try JSONDecoder().decode(GlanceFile.self, from: Data(#"{"tile":"training","figure":"Run 35 min","needsYou":true,"change":"+8 min","doneToday":true,"day":"2026-12-20","updated":"2026-12-20T08:00:00Z"}"#.utf8))
        let ro = try XCTUnwrap(old.reading(now: now))
        XCTAssertFalse(ro.needsYou); XCTAssertEqual(ro.change, ""); XCTAssertFalse(ro.nothingOpen); XCTAssertTrue(ro.line.hasPrefix("from yesterday"))
        let timed = try JSONDecoder().decode(GlanceFile.self, from: Data(#"{"tile":"health","figure":"1 of 3","needsYouFrom":"2026-12-21T09:00:00Z","updated":"2026-12-21T07:00:00Z"}"#.utf8))
        let tr = try XCTUnwrap(timed.reading(now: ISO8601DateFormatter().date(from: "2026-12-21T08:59:00Z")!))
        XCTAssertFalse(tr.needsYou(at: ISO8601DateFormatter().date(from: "2026-12-21T08:59:00Z")!))
        XCTAssertTrue(tr.needsYou(at: ISO8601DateFormatter().date(from: "2026-12-21T09:01:00Z")!))   // lights up on time, no re-read needed
    }
}
