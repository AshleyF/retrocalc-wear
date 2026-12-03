import Foundation
import XCTest
@testable import RetroRPNEngine

final class WristAudienceDetectorTests: XCTestCase {
    private func pose(_ degrees: Double, aroundX: Bool = true) -> WristAudienceDetector.Orientation {
        let halfAngle = degrees * .pi / 360
        let axis = sin(halfAngle)
        return .init(x: aroundX ? axis : 0, y: 0, z: aroundX ? 0 : axis, w: cos(halfAngle))
    }

    func testSlowTurnAndReturnWithoutShaking() {
        var detector = WristAudienceDetector()
        detector.recenter(on: pose(0))
        for step in 1...30 {
            detector.observe(pose(Double(step) * 4), faceDown: false, at: Double(step) / 10)
        }
        XCTAssertTrue(detector.presenting)
        for step in 31...33 {
            detector.observe(pose(90), faceDown: false, at: Double(step) / 10)
        }
        XCTAssertTrue(detector.presenting)
        for step in 34...37 {
            detector.observe(pose(35), faceDown: false, at: Double(step) / 10)
        }
        XCTAssertFalse(detector.presenting)
    }

    func testBriefTurnAndMissingSamplesDoNotTrigger() {
        var detector = WristAudienceDetector()
        detector.recenter(on: pose(0))
        detector.observe(pose(150), faceDown: false, at: 0.1)
        detector.observe(pose(150), faceDown: false, at: 0.2)
        detector.observe(pose(5), faceDown: false, at: 0.23)
        detector.observe(pose(145), faceDown: false, at: 0.3)
        detector.observe(pose(145), faceDown: false, at: 0.8)
        XCTAssertFalse(detector.presenting)
    }

    func testFaceDownCancelsCandidateAndTypingRestoresViewerReference() {
        var detector = WristAudienceDetector()
        detector.recenter(on: pose(0))
        detector.observe(pose(150), faceDown: false, at: 0.1)
        detector.observe(pose(160), faceDown: true, at: 0.25)
        detector.observe(pose(170), faceDown: false, at: 0.38)
        XCTAssertFalse(detector.presenting)
        detector.observe(pose(170), faceDown: false, at: 0.50)
        detector.observe(pose(170), faceDown: false, at: 0.62)
        XCTAssertTrue(detector.presenting)
        detector.recenter(on: pose(170))
        XCTAssertFalse(detector.presenting)
        detector.observe(pose(171), faceDown: false, at: 0.8)
        detector.observe(pose(168), faceDown: false, at: 1.0)
        XCTAssertFalse(detector.presenting)
    }

    func testTurnIsDetectedAroundAnAxisGravityAloneCannotTrack() {
        var detector = WristAudienceDetector()
        detector.recenter(on: pose(0))
        for step in 1...4 {
            detector.observe(pose(155, aroundX: false), faceDown: false, at: Double(step) / 10)
        }
        XCTAssertTrue(detector.presenting)
    }
}
