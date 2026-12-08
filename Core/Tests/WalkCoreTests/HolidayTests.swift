import XCTest
@testable import WalkCore

final class HolidayTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Stockholm")!; c.firstWeekday = 2; return c
    }()

    func testSwedishHolidays() {
        XCTAssertEqual(SwedishHolidays.name(day: "2027-03-28", calendar: cal), "Easter Sunday")
        XCTAssertEqual(SwedishHolidays.name(day: "2026-04-03", calendar: cal), "Good Friday")
        XCTAssertEqual(SwedishHolidays.name(day: "2026-06-19", calendar: cal), "Midsummer Eve")
        XCTAssertEqual(SwedishHolidays.name(day: "2026-10-31", calendar: cal), "All Saints' Day")
        XCTAssertEqual(SwedishHolidays.name(day: "2026-12-24", calendar: cal), "Christmas Eve")
        XCTAssertNil(SwedishHolidays.name(day: "2026-12-08", calendar: cal))
        XCTAssertFalse(SwedishHolidays.isHoliday(Day.date("2026-12-08", calendar: cal)!, calendar: cal))
    }
}
