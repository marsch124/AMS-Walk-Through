import XCTest
@testable import WalkCore

/// 0.6.4: steps saved for a replaced app open the new one; everything else in them stays.
final class Rules064Tests: XCTestCase {
    private func read(_ app: String, _ title: String, _ link: String) throws -> Step {
        let raw = try JSONSerialization.data(withJSONObject: ["id": "s", "title": title, "app": app, "link": link, "line": "Mine", "tile": "packtrack"])
        return try JSONDecoder.app.decode(Step.self, from: raw)
    }
    func testReplacedAppsOpenTheNewOne() throws {
        let p = try read("packtrack", "PackTrack", "https://marsch124.github.io/AMS-PackTrack/")
        XCTAssertEqual([p.app, p.title, p.link, p.line, p.openWords], ["orderjourney", "Order Journey", "amsorderjourney://", "Mine", "Open Order Journey"])
        XCTAssertEqual(try read("packtrack", "My parcels", "https://marsch124.github.io/AMS-PackTrack/").title, "My parcels")
        let a = try read("apnea", "Apnea", "amsapnea://today")
        XCTAssertEqual([a.app, a.title, a.link], ["breathcold", "Apnea", "amsbreathcold://apnea"])
        XCTAssertEqual(try read("countdown", "CountDown", "https://marsch124.github.io/AMS-CountDown/").link, "amscountdown://")
        XCTAssertEqual(try read("", "Site", "https://example.com/").link, "https://example.com/")
        // Saved and read again it is the same record: devices cannot keep changing it back and forth.
        XCTAssertEqual(try JSONDecoder.app.decode(Step.self, from: JSONEncoder.app.encode(p)), p)
    }
    func testNoCatalogLinkIsAWebPage() {
        for a in AppCatalog.all { for l in a.links { XCTAssertFalse(l.url.hasPrefix("http"), a.name) } }
        XCTAssertNotNil(AppCatalog.fallback(AppCatalog.countdownOpen)); XCTAssertNil(AppCatalog.fallback("amspara://capture"))
        XCTAssertEqual(AppCatalog.entry("packtrack")?.name, "Order Journey")
        for t in TileCatalog.all { XCTAssertNotNil(AppCatalog.entry(t.app), t.key) }
    }
}
