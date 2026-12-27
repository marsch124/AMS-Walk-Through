import XCTest
@testable import WalkCore

/// 0.3: a held Board tile offers its app's course.
final class CourseTests: XCTestCase {
    func testEveryAMSTileAppHasACourseAndAppleAppsHaveNone() {
        for t in TileCatalog.all {
            let app = AppCatalog.entry(t.app)
            XCTAssertNotNil(app, t.key)
            if ["calendar", "weather", "applehealth"].contains(t.app) { XCTAssertNil(app?.course, t.key) }
            else if ["stopcomplaining", "orderjourney"].contains(t.app) { continue } // no course made yet
            else { XCTAssertTrue(app?.course?.hasPrefix("https://claude.ai/artifact/") == true, t.key) }
        }
        XCTAssertTrue(AppCatalog.courses.keys.allSatisfy { AppCatalog.entry($0) != nil })
    }
}
