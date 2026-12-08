import XCTest
@testable import WalkCore

/// Safe reading, merging and restoring. Invented values only.
final class StoreSafetyTests: XCTestCase {
    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + s) }
    private func step(_ id: String, _ title: String, _ t: Double) -> Step { Step(id: id, title: title, now: at(t)) }
    private func decode(_ json: String) throws -> WalkData { try JSONDecoder.app.decode(WalkData.self, from: Data(json.utf8)) }

    func testAMissingKeyGetsItsDefault() throws {
        let d = try decode(#"{"steps":[{"id":"s1","title":"Open the diary"}]}"#)
        XCTAssertEqual(d.steps.count, 1)
        XCTAssertTrue(d.steps[0].must); XCTAssertEqual(d.steps[0].minutes, 1); XCTAssertEqual(d.steps[0].line, "")
        XCTAssertEqual(d.format, 1); XCTAssertTrue(d.lists.isEmpty)
        XCTAssertEqual(try decode("{}").week, WeekPlan())
    }

    func testADamagedStepIsKeptAndWrittenBack() throws {
        let d = try decode(#"{"format":1,"steps":[{"id":"s1","title":"Good"},{"id":"s2","title":["wrong","kind"]},{"id":"s3","title":"Also good"}]}"#)
        XCTAssertEqual(d.steps.map(\.id), ["s1", "s3"])
        XCTAssertEqual(d.unreadableSteps.count, 1)
        let again = try decode(String(data: JSONEncoder.app.encode(d), encoding: .utf8)!)
        XCTAssertEqual(again.unreadableSteps, d.unreadableSteps, "the damaged entry is written back exactly as it was")
        XCTAssertEqual(again.steps.count, 2)
    }

    func testNewestRecordWinsInBothOrders() {
        var a = WalkData(steps: [step("s1", "Old", 0)]), b = WalkData(steps: [step("s1", "New", 0)])
        b.steps[0].meta.modifiedAt = at(10)
        XCTAssertEqual(WalkData.merged(a, b).steps.map(\.title), ["New"])
        XCTAssertEqual(WalkData.merged(b, a).steps.map(\.title), ["New"])
        a.steps.append(step("s2", "Only here", 5))
        XCTAssertEqual(Set(WalkData.merged(a, b).steps.map(\.id)), ["s1", "s2"])
    }

    func testEqualTimeTiesSettleTheSameWayInBothOrders() {
        let a = WalkData(steps: [step("s1", "Alpha", 3)]), b = WalkData(steps: [step("s1", "Beta", 3)])
        XCTAssertEqual(WalkData.merged(a, b).steps, WalkData.merged(b, a).steps)
    }

    func testARemovalReachesTheOtherDevice() {
        var gone = step("s1", "Gone", 0); gone.meta.deletedAt = at(20); gone.meta.modifiedAt = at(20)
        let m = WalkData.merged(WalkData(steps: [step("s1", "Gone", 0)]), WalkData(steps: [gone]))
        XCTAssertTrue(m.steps[0].isRemoved); XCTAssertTrue(m.liveSteps.isEmpty)
    }

    func testTheNewestWeekPlanWins() {
        let old = WalkData(week: WeekPlan(lists: ["1e": "list_a"], modifiedAt: at(1)))
        let new = WalkData(week: WeekPlan(lists: ["2e": "list_b"], modifiedAt: at(9)))
        XCTAssertEqual(WalkData.merged(old, new).week.lists, ["2e": "list_b"])
        XCTAssertEqual(WalkData.merged(new, old).week.lists, ["2e": "list_b"])
    }

    func testARestoreReStampsEveryRecordSoItWins() {
        let copy = WalkData(steps: [step("s1", "Before", 0)])
        var current = WalkData(steps: [step("s1", "Mistake", 50), step("s2", "Came later", 60)])
        current.week.modifiedAt = at(70)
        let r = DataGuard.restored(copy: copy, current: current, now: at(100))
        XCTAssertEqual(r.removed, 1); XCTAssertEqual(r.broughtBack, 1)
        XCTAssertEqual(r.data.liveSteps.map(\.title), ["Before"])
        XCTAssertEqual(r.data.steps.first { $0.id == "s2" }?.meta.deletedAt, at(100), "what came later is removed with a tombstone, never silently")
        // The other device still holds the newer mistake: the restored version wins the merge.
        XCTAssertEqual(WalkData.merged(current, r.data).liveSteps.map(\.title), ["Before"])
        XCTAssertEqual(WalkData.merged(r.data, current).liveSteps.map(\.title), ["Before"])
    }

    func testDatesSurviveARoundTripToTheMillisecond() throws {
        let t = Date(timeIntervalSince1970: 1_800_000_123.456789).toMillisecond
        let s = Step(id: "s1", title: "x", now: t)
        let back = try JSONDecoder.app.decode(WalkData.self, from: JSONEncoder.app.encode(WalkData(steps: [s])))
        XCTAssertEqual(back.steps[0].meta.modifiedAt, t)
        XCTAssertEqual(back.steps[0], s)
    }

    func testAFileFromANewerVersionIsRecognisedAndKeepsItsFormat() throws {
        let d = try decode(#"{"format":9,"steps":[]}"#)
        XCTAssertTrue(d.isFromNewerVersion)
        XCTAssertEqual(try decode(String(data: JSONEncoder.app.encode(d), encoding: .utf8)!).format, 9)
    }

    func testTheWrittenBytesAreProvedAgainstMemory() throws {
        var d = WalkData(steps: [step("s1", "A", 0)], lists: [WalkList(id: "l1", name: "Evening", now: at(0))])
        let bytes = try JSONEncoder.app.encode(d)
        XCTAssertTrue(DataGuard.bytesHold(bytes, d))
        d.steps.append(step("s2", "B", 1))
        XCTAssertFalse(DataGuard.bytesHold(bytes, d))
        XCTAssertFalse(DataGuard.bytesHold(Data("nope".utf8), d))
        XCTAssertTrue(WalkData().holdsNothing); XCTAssertFalse(d.holdsNothing)
    }

    func testDaysUseTheGivenCalendar() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let d = Day.date("2026-12-08", calendar: cal)!
        XCTAssertEqual(Day.text(d, calendar: cal), "2026-12-08")
        XCTAssertEqual(Day.adding("2026-12-31", days: 1, calendar: cal), "2027-01-01")
        XCTAssertNil(Day.date("2026-02-31", calendar: cal)); XCTAssertNil(Day.date("2026-12", calendar: cal))
    }
}
