import XCTest
@testable import RetroRPNEngine

final class SetupReconciliationTests: XCTestCase {
    func testAllThreeWayFieldCombinations() {
        let key = "key.Classic.7"
        let values: [String?] = [nil, "null", "1", "2", "3"]
        let choices: [Bool?] = [nil, false, true]
        for baseline in values {
            for phone in values {
                for watch in values {
                    for choice in choices {
                        let baseValue = baseline ?? "null"
                        let phoneValue = phone ?? "null"
                        let watchValue = watch ?? "null"
                        let context = "baseline=\(baseValue), phone=\(phoneValue), watch=\(watchValue), choice=\(String(describing: choice))"
                        let actual = SetupReconciliation.merge(phone: [key: phone].compactMapValues { $0 },
                            watch: [key: watch].compactMapValues { $0 },
                            baseline: [key: baseline].compactMapValues { $0 }, preferPhone: choice)
                        switch (phoneValue == watchValue, phoneValue == baseValue, watchValue == baseValue, choice) {
                        case (true, _, _, _), (_, true, _, _):
                            XCTAssertEqual(actual?[key] ?? "null", watchValue, context)
                            XCTAssertNotNil(actual, context)
                        case (_, _, true, _), (_, _, _, .some(true)):
                            XCTAssertEqual(actual?[key] ?? "null", phoneValue, context)
                            XCTAssertNotNil(actual, context)
                        case (_, _, _, .some(false)):
                            XCTAssertEqual(actual?[key] ?? "null", watchValue, context)
                            XCTAssertNotNil(actual, context)
                        default:
                            XCTAssertNil(actual, context)
                        }
                    }
                }
            }
        }
    }

    func testChoosingConflictWinnerPreservesUnrelatedOfflineChanges() {
        let baseline = ["layout": "0", "contrast": "0", "macro.0": "[]", "key.Classic.7": "7"]
        let phone = ["layout": "1", "contrast": "1", "macro.0": "[]", "key.Classic.7": "null"]
        let watch = ["layout": "2", "contrast": "0", "macro.0": "[1]", "key.Classic.7": "7"]
        XCTAssertNil(SetupReconciliation.merge(phone: phone, watch: watch, baseline: baseline))
        for preferPhone in [false, true] {
            let merged = SetupReconciliation.merge(phone: phone, watch: watch, baseline: baseline, preferPhone: preferPhone)
            XCTAssertEqual(merged, ["layout": preferPhone ? "1" : "2", "contrast": "1", "macro.0": "[1]", "key.Classic.7": "null"])
        }
    }

    func testEqualClocksDoNotPickAWinner() {
        XCTAssertFalse(SetupClock.incomingReplaces(currentClock: 4, incomingClock: 4))
        XCTAssertTrue(SetupClock.incomingReplaces(currentClock: 4, incomingClock: 5))
        XCTAssertFalse(SetupClock.incomingReplaces(currentClock: 5, incomingClock: 4))
    }

    func testUnknownBaselineRequiresAnExplicitChoice() {
        let phone = ["contrast": "1"], watch = ["contrast": "2"]
        XCTAssertNil(SetupReconciliation.merge(phone: phone, watch: watch, baseline: nil))
        XCTAssertEqual(SetupReconciliation.merge(phone: phone, watch: watch, baseline: nil, preferPhone: true), phone)
        XCTAssertEqual(SetupReconciliation.merge(phone: phone, watch: watch, baseline: nil, preferPhone: false), watch)
    }
}
