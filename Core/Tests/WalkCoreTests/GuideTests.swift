import XCTest
@testable import WalkCore

final class GuideTests: XCTestCase {
    func testGuideParts() {
        let ids = Guide.parts.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        for p in Guide.parts { XCTAssertTrue((1...5).contains(p.lines.count), p.id) }
        let signs = Guide.parts.first { $0.id == "signs" }
        XCTAssertNotNil(signs)
        XCTAssertGreaterThanOrEqual(signs?.signs.count ?? 0, 6)
    }

    func testNewestChangeIsFirstVersion() {
        XCTAssertEqual(ChangeLog.entries.first?.version, Guide.appVersion)
        XCTAssertEqual(Guide.appVersion, "0.4.1")
    }
}
