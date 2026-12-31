import XCTest
@testable import WalkCore

/// 0.6.5: the six new apps of 31 Dec 2026 (0.6.6: and four more) can be steps; until one answers its link, its TestFlight page opens.
final class Rules065Tests: XCTestCase {
    func testNewAppsOpenOrLeadToTestFlight() throws {
        for key in ["tryit", "formcheck", "places", "paperin", "podcastnotes", "homewatch", "garage", "golf", "justincase", "reuse"] {
            let link = try XCTUnwrap(AppCatalog.entry(key)?.links.first?.url, key)
            XCTAssertTrue(AppCatalog.fallback(link)?.hasPrefix("itms-beta://beta.itunes.apple.com/v1/app/68") == true, key)
            XCTAssertEqual(AppCatalog.standIn(link), "TestFlight", key)
        }
        XCTAssertEqual(Set(AppCatalog.testFlight.values).count, 10)
        XCTAssertEqual(AppCatalog.standIn(AppCatalog.countdownOpen), "Web page")
        XCTAssertEqual(AppCatalog.standIn("amspara://capture"), "Not here")
    }
}
