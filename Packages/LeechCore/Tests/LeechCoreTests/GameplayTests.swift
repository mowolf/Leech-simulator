import XCTest
@testable import LeechCore

final class GameplayTests: XCTestCase {
    func testGroundIsNotAHost() {
        let hit = SuckerGeometry.attachment(near: CGPoint(x: 100, y: 145), groundY: 125,
            worldWidth: 1200, hosts: [CGRect(x: 460, y: 125, width: 100, height: 125)])
        XCTAssertNotNil(hit)
        XCTAssertNil(hit?.host)
        XCTAssertEqual(hit?.point.y, 143)
    }

    func testSideAndTopIdentifyHostAndAirCannotLatch() {
        let hosts = [CGRect(x: 460, y: 125, width: 100, height: 125)]
        let side = SuckerGeometry.attachment(near: CGPoint(x: 440, y: 190), groundY: 125, worldWidth: 1200, hosts: hosts)
        XCTAssertEqual(side?.host, 0)
        XCTAssertEqual(side?.point.x, 442)
        let top = SuckerGeometry.attachment(near: CGPoint(x: 510, y: 280), groundY: 125, worldWidth: 1200, hosts: hosts)
        XCTAssertEqual(top?.host, 0)
        XCTAssertEqual(top?.point.y, 268)
        XCTAssertNil(SuckerGeometry.attachment(near: CGPoint(x: 300, y: 400), groundY: 125, worldWidth: 1200, hosts: hosts))
    }

    func testNoGroundAttachmentInsideHost() {
        XCTAssertNil(SuckerGeometry.attachment(near: CGPoint(x: 510, y: 143), groundY: 125,
            worldWidth: 1200, hosts: [CGRect(x: 460, y: 125, width: 100, height: 125)]))
    }

    func testMealsCapAndVictoryRequiresEveryHost() {
        var ledger = MealLedger(hostCount: 3)
        for _ in 0..<1000 { ledger.feed(hosts: [0, 1], deltaTime: 1.0 / 60) }
        XCTAssertEqual(ledger.total, 200)
        XCTAssertFalse(ledger.isComplete)
        for _ in 0..<240 { ledger.feed(hosts: [2], deltaTime: 1.0 / 60) }
        XCTAssertEqual(ledger.total, 300)
        XCTAssertTrue(ledger.isComplete)
    }

    func testInvalidTimeAndResumeDoNotAwardHugeMeals() {
        var ledger = MealLedger(hostCount: 1)
        for dt in [-1.0, 0, Double.infinity, Double.nan] { ledger.feed(hosts: [0], deltaTime: dt) }
        XCTAssertEqual(ledger.total, 0)
        ledger.feed(hosts: [0, 999], deltaTime: 100)
        XCTAssertEqual(ledger.total, 25.0 / 15.0, accuracy: 0.00001)
    }
}
