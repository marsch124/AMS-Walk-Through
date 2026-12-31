import XCTest
@testable import WalkCore

/// 0.5.1: Stop Complaining as an app and the complaints tile.
final class Rules051Tests: XCTestCase {
    func testStopComplainingAndTile() throws {
        let app = try XCTUnwrap(AppCatalog.entry("stopcomplaining"))
        XCTAssertEqual(app.links.map(\.url), ["amsstop://", "amsstop://evening", "amsstop://complained", "amsstop://today"])
        XCTAssertEqual(app.hex, "AF52DE"); XCTAssertEqual(app.tile, "complaints")
        XCTAssertEqual(AppCatalog.all.count, 39)   // 0.6.6: +4; 0.6.5: +6 new apps; 0.6.4: PackTrack is Order Journey; 0.6: +Order Journey, Inventory, Backup Manager; 0.6.1: +Alongside
        XCTAssertEqual(Set(AppCatalog.all.map(\.hex)).count, AppCatalog.all.count)
        XCTAssertEqual(TileCatalog.entry("complaints")?.app, "stopcomplaining")

        let now = ISO8601DateFormatter().date(from: "2026-12-16T20:00:00Z")!
        let json = #"{"tile":"complaints","figure":"7 of 21","line":"Longest run 4 days","bar":0.33,"doneToday":true,"updated":"2026-12-16T19:00:00Z"}"#
        let g = try JSONDecoder().decode(GlanceFile.self, from: Data(json.utf8))
        let r = try XCTUnwrap(g.reading(now: now))
        XCTAssertEqual(r.figure, "7 of 21"); XCTAssertEqual(r.graphic, .bar(0.33)); XCTAssertTrue(r.nothingOpen)
        // Written yesterday: the figure still shows, but "done today" no longer counts.
        let old = GlanceFile(tile: "complaints", figure: "7 of 21", doneToday: true, updated: now.addingTimeInterval(-26 * 3600))
        XCTAssertEqual(old.reading(now: now)?.nothingOpen, false)
        // Written 22:00 local, read 00:30: still the same walk day. Fractional seconds parse too.
        let late = GlanceFile(tile: "complaints", figure: "1 of 21", doneToday: true, updated: now.addingTimeInterval(-2.5 * 3600))
        XCTAssertEqual(late.reading(now: now)?.nothingOpen, true)
        let frac = #"{"tile":"complaints","figure":"7 of 21","updated":"2026-12-16T12:00:00.000Z"}"#
        XCTAssertNotNil(try JSONDecoder().decode(GlanceFile.self, from: Data(frac.utf8)).updated)
    }
}
