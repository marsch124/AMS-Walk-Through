import XCTest
import WalkCore
@testable import AMSWalkThrough
final class SearchPickTests: XCTestCase {
    func testSearchPickFindsAndOrders() {
        let n = { (t: String) in PickSearch.hits(t, in: sample).map(\.name) }
        XCTAssertEqual(n("alp"), ["Alpha", "Alpine tent", "New Alpha"])
        XCTAssertEqual(n("creme"), ["Crème"]); XCTAssertEqual(n("ore"), ["Øre"]); XCTAssertEqual(n("GARDEN"), ["Beta"])
        XCTAssertEqual(n("tent alp"), ["Alpine tent"]); XCTAssertEqual(n("  ").first, "None"); XCTAssertEqual(n("qqq"), [])
        XCTAssertNil(PickSearch.newName("alpha ", in: sample)); XCTAssertEqual(PickSearch.newName(" Gamma ", in: sample), "Gamma")
    }
    /// The grids: "Another app" stays, "None" goes while typing, the Board's order is kept.
    func testGridPick() {
        XCTAssertEqual(GridPick.apps("").first, ""); XCTAssertEqual(GridPick.apps("").last, "other")
        XCTAssertEqual(GridPick.apps("").count, AppCatalog.all.count + 2)
        XCTAssertEqual(GridPick.apps("qqqq"), ["other"])
        XCTAssertTrue(GridPick.apps("garage").contains("garage")); XCTAssertFalse(GridPick.apps("garage").contains(""))
        XCTAssertEqual(GridPick.tiles("").first, ""); XCTAssertEqual(GridPick.tiles("qqqq"), [])
        let keys = TileCatalog.all.map(\.key).reversed() as [String]
        XCTAssertEqual(GridPick.kept("", of: keys), keys)
    }
}
let names = ["Zürich note", "Alpha", "Beta", "Alpine tent", "Crème", "Øre", "New Alpha"] + (1...60).map { "Thing \($0)" }
let sample = [PickItem(id: -1, name: "None", pinned: true)] + names.enumerated().map { i, n in PickItem(id: i, name: n, detail: i == 2 ? "garden" : "", section: i < 7 ? "First" : "Many", symbol: "tag") }
