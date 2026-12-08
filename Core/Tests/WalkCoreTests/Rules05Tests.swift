import XCTest
@testable import WalkCore

/// 0.5: the morning Tracking link and the daily link check.
final class Rules05Tests: XCTestCase {
    func testMorningTrackingOpensYesterday() {
        XCTAssertEqual(AppCatalog.stepLink("amstracking://today", fantastical: false, part: .morning), "amstracking://yesterday")
        XCTAssertEqual(AppCatalog.stepLink("amstracking://today", fantastical: false, part: .evening), "amstracking://today")
        XCTAssertEqual(AppCatalog.stepLink("calshow://", fantastical: true, part: .evening), AppCatalog.fantasticalTomorrow)
        XCTAssertEqual(AppCatalog.stepLink("amspara:///list/today", fantastical: true, part: .morning), "amspara:///list/today")
    }

    func testLinkCheckLooksAtPlannedAppsOnly() {
        let data = WalkData.examples()
        let keys = AppCatalog.appsInPlan(data).map(\.key)
        XCTAssertFalse(keys.isEmpty)
        XCTAssertEqual(Set(keys).count, keys.count)
        XCTAssertNil(AppCatalog.linkWarning([]))
        let one = AppCatalog.linkWarning([AppCatalog.entry("tracking")!])!
        XCTAssertTrue(one.hasPrefix("Not answering its link: Tracking."))
    }
}
