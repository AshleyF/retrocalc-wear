import XCTest
@testable import RetroRPNEngine

final class LiveMessageOrderTests: XCTestCase {
    func testCoalescingAllowsGapsButRejectsDuplicateAndLateFrames() {
        var order = LiveMessageOrder()
        order.begin("connected")
        XCTAssertTrue(order.accept(1, subscription: "connected"))
        XCTAssertTrue(order.accept(8, subscription: "connected"))
        XCTAssertFalse(order.accept(8, subscription: "connected"))
        XCTAssertFalse(order.accept(7, subscription: "connected"))
        XCTAssertEqual(order.latest, 8)
    }

    func testRepeatedSubscriptionRequestKeepsProcessedInputSequence() {
        var order = LiveMessageOrder()
        XCTAssertTrue(order.begin("connected"))
        XCTAssertTrue(order.accept(12, subscription: "connected"))
        XCTAssertFalse(order.begin("connected"))
        XCTAssertFalse(order.accept(12, subscription: "connected"))
        XCTAssertTrue(order.accept(13, subscription: "connected"))
    }

    func testReconnectRejectsOldSessionAndAcceptsRestartedSequence() {
        var order = LiveMessageOrder()
        order.begin("first")
        XCTAssertTrue(order.accept(12, subscription: "first"))
        order.begin("")
        XCTAssertFalse(order.accept(13, subscription: "first"))
        XCTAssertFalse(order.accept(1, subscription: ""))
        order.begin("second")
        XCTAssertFalse(order.accept(14, subscription: "first"))
        XCTAssertTrue(order.accept(1, subscription: "second"))
    }

    func testUnsequencedInputIsRejected() {
        var order = LiveMessageOrder()
        order.begin("connected")
        XCTAssertFalse(order.accept(0, subscription: "connected"))
        XCTAssertTrue(order.accept(1, subscription: "connected"))
        XCTAssertFalse(order.accept(0, subscription: "connected"))
        XCTAssertFalse(order.accept(-1, subscription: "connected"))
        XCTAssertEqual(order.latest, 1)
    }

    func testLostFrameReplyExpiresAndAFinishedFrameDoesNot() {
        var flight = LiveFrameFlight()
        flight.start(4, at: 1_000)
        XCTAssertFalse(flight.expire(at: 1_000 + 2_999_999_999, after: 3_000_000_000))
        XCTAssertEqual(flight.sequence, 4)
        XCTAssertTrue(flight.expire(at: 1_000 + 3_000_000_000, after: 3_000_000_000))
        XCTAssertNil(flight.sequence)
        XCTAssertFalse(flight.expire(at: 1_000 + 9_000_000_000, after: 3_000_000_000))
        flight.start(5, at: 0)
        XCTAssertTrue(flight.finish(5))
        XCTAssertFalse(flight.expire(at: 3_000_000_000, after: 3_000_000_000))
    }

    func testCopyRequiresTheRevisionOnScreen() {
        XCTAssertTrue(CalculationCopyRule.accepts(expectedRevision: 4, currentRevision: 4))
        XCTAssertFalse(CalculationCopyRule.accepts(expectedRevision: 4, currentRevision: 5))
        XCTAssertFalse(CalculationCopyRule.accepts(expectedRevision: nil, currentRevision: 4))
    }

    func testTimedOutSetupReplyAppliesUntilANewerCheckStarts() {
        var gate = SetupRequestGate()
        let first = gate.start()
        XCTAssertFalse(gate.timeOut(UUID()))
        XCTAssertTrue(gate.timeOut(first))
        XCTAssertFalse(gate.timeOut(first))
        XCTAssertFalse(gate.acceptsReply(first, hasData: false))
        XCTAssertTrue(gate.acceptsReply(first, hasData: true))
        let second = gate.start()
        XCTAssertFalse(gate.acceptsReply(first, hasData: true))
        XCTAssertTrue(gate.acceptsReply(second, hasData: true))
        gate.complete(second)
        XCTAssertNil(gate.active)
        XCTAssertNil(gate.expired)
    }
}
