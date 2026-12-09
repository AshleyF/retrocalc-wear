import Combine
import XCTest
@testable import RetroRPNEngine

final class RPNCalculatorTests: XCTestCase {
    private func makeCalc() -> RPNCalculator { RPNCalculator() }

    /// Key legends, so tests read as keystrokes. E is ENTER.
    private func type(_ calc: RPNCalculator, _ keys: String) {
        let code: [Character: Int] = [
            "0": 16, "1": 11, "2": 12, "3": 13, "4": 6,
            "5": 7, "6": 8, "7": 1, "8": 2, "9": 3,
            ".": 17, "±": 18,
            "+": 15, "-": 10, "×": 5, "÷": 0,
            "f": 4, "g": 9, "E": 14, "e": RPNCalculator.exponentKey,
        ]
        for character in keys {
            let key = code[character]!
            calc.press(row: key / 5, column: key % 5)
        }
    }

    func testSyncedProgramsPreserveCalculationAndUndoHistory() {
        let calc = makeCalc()
        type(calc, "12")
        var programs = calc.model.programs
        programs[0] = [13]
        calc.applySyncedPrograms(programs)
        XCTAssertEqual(calc.model.x, 12)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, 1)
        XCTAssertEqual(calc.model.programs[0], [13])
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.x, 12)
        XCTAssertEqual(calc.model.programs[0], [13])
    }

    func testTVMStoresSolvesAndRecallsWithoutChangingUserStorage() {
        let calc = makeCalc()
        func press(_ code: Int) { calc.press(row: code / 5, column: code % 5) }
        type(calc, "42")
        press(RPNCalculator.numberedStoreKey)
        type(calc, "0")
        type(calc, "3E2")
        press(120)
        let statistics = calc.model.statistics
        type(calc, "60")
        press(130)
        type(calc, ".5")
        press(131)
        type(calc, "20000")
        press(132)
        type(calc, "9")
        press(RPNCalculator.numberedStoreKey)
        type(calc, "8")

        press(138)
        let payment = calc.model.x
        XCTAssertEqual(payment, -386.6560305886, accuracy: 1e-9)
        XCTAssertEqual(calc.model.y, 9)
        XCTAssertEqual(calc.model.tvmRegisters[3], payment)
        press(136)
        XCTAssertEqual(calc.model.x, 0.5, accuracy: 1e-12)
        press(135)
        XCTAssertEqual(calc.model.x, 60, accuracy: 1e-10)
        press(137)
        XCTAssertEqual(calc.model.x, 20_000, accuracy: 1e-8)
        press(139)
        XCTAssertEqual(calc.model.x, 0, accuracy: 1e-8)

        press(142)
        type(calc, "3")
        XCTAssertEqual(calc.model.x, payment)
        press(142)
        press(132)
        XCTAssertEqual(calc.model.x, 20_000, accuracy: 1e-8)
        press(140)
        XCTAssertTrue(calc.model.tvmBegins)
        XCTAssertEqual(calc.model.x, 1)
        press(138)
        XCTAssertEqual(calc.model.x, payment / 1.005, accuracy: 1e-9)
        press(141)
        XCTAssertFalse(calc.model.tvmBegins)
        XCTAssertEqual(calc.model.tvmRegisters, [0, 0, 0, 0, 0])
        XCTAssertEqual(calc.model.numberedRegisters[0], 42)
        XCTAssertEqual(calc.model.statistics, statistics)
        XCTAssertEqual(calc.model.numberedRegisters[8], 9)
        XCTAssertTrue(calc.undo())
        XCTAssertTrue(calc.model.tvmBegins)
        XCTAssertEqual(calc.model.numberedRegisters[8], 9)
    }

    func testPriorTVMSnapshotCopiesValuesAndKeepsUserStorage() throws {
        var snapshot = makeCalc().model
        snapshot.numberedRegisters = [60, 0.5, 20_000, -390, 0, 5, 6, 7, 8, 9]
        let data = try JSONEncoder().encode(snapshot)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "tvmRegisters")
        let restored = try JSONDecoder().decode(RPNCalculator.Model.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(restored.tvmRegisters, [60, 0.5, 20_000, -390, 0])
        XCTAssertEqual(restored.numberedRegisters, snapshot.numberedRegisters)
    }

    func testTVMZeroNegativeAndAmbiguousRates() {
        let calc = makeCalc()
        func press(_ code: Int) { calc.press(row: code / 5, column: code % 5) }
        var model = calc.model
        model.tvmRegisters = [10, 0, 100, 0, 0]
        calc.restore(model)
        press(138)
        XCTAssertEqual(calc.model.x, -10)
        press(136)
        XCTAssertEqual(calc.model.x, 0)

        model.tvmRegisters = [1, 0, 100, 0, -90]
        calc.restore(model)
        press(136)
        XCTAssertEqual(calc.model.x, -10, accuracy: 1e-12)

        model.tvmRegisters = [2, 7, 100, -230, 362]
        calc.restore(model)
        press(136)
        XCTAssertEqual(calc.model.display, "NaN")
        XCTAssertEqual(calc.model.tvmRegisters[1], 7)
    }

    func testVoyagerStackAndStatisticsFunctions() {
        let calc = makeCalc()
        func enter(_ keys: String, _ code: Int) {
            type(calc, keys)
            calc.press(row: code / 5, column: code % 5)
        }
        enter("80E20", 143)
        XCTAssertEqual(calc.model.x, 25)
        XCTAssertEqual(calc.model.y, 80)
        enter("5E3", 161)
        XCTAssertEqual(calc.model.x, 60)
        enter("1.5125", 162)
        XCTAssertEqual(calc.model.x, 1.3045, accuracy: 1e-10)
        enter("", 163)
        XCTAssertEqual(calc.model.x, 1.5125, accuracy: 1e-10)
        enter("1.306", 163)
        XCTAssertEqual(calc.model.display, "NaN")
        enter("7±E2", 165)
        XCTAssertEqual(calc.model.x, -3)
        enter("26", 166)
        XCTAssertEqual(calc.model.x, 5)

        enter("2E1", 120)
        enter("4E2", 120)
        enter("", 160)
        XCTAssertEqual(calc.model.x, 10.0 / 3, accuracy: 1e-12)
        enter("3", 164)
        XCTAssertEqual(calc.model.x, 6, accuracy: 1e-12)
        XCTAssertEqual(calc.model.y, 1, accuracy: 1e-12)
    }

    func testVoyagerFinanceAndCalendarFunctions() {
        let calc = makeCalc()
        func enter(_ keys: String, _ code: Int) {
            type(calc, keys)
            calc.press(row: code / 5, column: code % 5)
        }
        enter("20240228E2", 148)
        XCTAssertEqual(calc.model.x, 20_240_301)
        enter("19000228E19000301", 149)
        XCTAssertEqual(calc.model.x, 1)
        enter("20230229E1", 148)
        XCTAssertEqual(calc.model.display, "NaN")

        enter("60", 130)
        enter(".5", 131)
        enter("20000", 132)
        enter("", 138)
        enter("1", 144)
        XCTAssertEqual(calc.model.x, 19_713.3439694114, accuracy: 1e-8)
        XCTAssertEqual(calc.model.y, 286.6560305886, accuracy: 1e-8)
        XCTAssertEqual(calc.model.z, 100, accuracy: 1e-8)
        XCTAssertEqual(calc.model.tvmRegisters[2], 20_000)
        enter("", 159)
        XCTAssertEqual(calc.model.x, 6000, accuracy: 1e-8)

        enter("10000E500E5E2", 145)
        XCTAssertEqual(calc.model.x, 1900)
        XCTAssertEqual(calc.model.y, 5700)
        enter("10000E500E5E2", 146)
        XCTAssertEqual(calc.model.x, 9500 * 4.0 / 15, accuracy: 1e-8)
        enter("200", 131)
        enter("10000E500E5E2", 147)
        XCTAssertEqual(calc.model.x, 2400, accuracy: 1e-8)
        XCTAssertEqual(calc.model.y, 3100, accuracy: 1e-8)

        enter("8.25", 131)
        enter("6.75", 133)
        enter("20040428E20180604", 157)
        XCTAssertEqual(calc.model.x, 87.62210558, accuracy: 1e-7)
        XCTAssertEqual(calc.model.y, 2.69262295, accuracy: 1e-7)
        enter("", 132)
        enter("20040428E20180604", 158)
        XCTAssertEqual(calc.model.x, 8.25, accuracy: 1e-9)
    }

    func testCashFlowsSupportReviewSolvingUndoAndPersistence() throws {
        let calc = makeCalc()
        func enter(_ keys: String, _ code: Int) {
            type(calc, keys)
            calc.press(row: code / 5, column: code % 5)
        }
        enter("100±", 150)
        enter("0E2", 167)
        enter("133.1", 150)
        enter("", 153)
        XCTAssertEqual(calc.model.x, 4)
        enter("3", 151)
        XCTAssertEqual(calc.model.x, 133.1)
        enter("10", 155)
        XCTAssertEqual(calc.model.x, 0, accuracy: 1e-9)
        enter("", 156)
        XCTAssertEqual(calc.model.x, 10, accuracy: 1e-9)
        let saved = try JSONEncoder().encode(calc.model)
        let reloaded = try JSONDecoder().decode(RPNCalculator.Model.self, from: saved)
        XCTAssertEqual(reloaded.cashFlows, [-100, 0, 0, 133.1])

        enter("", 154)
        XCTAssertEqual(calc.model.x, 133.1)
        enter("", 152)
        XCTAssertTrue(calc.model.cashFlows.isEmpty)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.cashFlows, [-100, 0, 0])
        XCTAssertTrue(FinancialMath.irr([-100, 230, -132]).isNaN)
    }

    func testStopwatchResultPushesEvenWhenStackLiftIsDisabled() {
        let calc = makeCalc()
        type(calc, "42E")
        calc.pushStopwatchResult(1.234)
        calc.pushStopwatchResult(2.345)
        XCTAssertEqual(calc.model.x, 2.345)
        XCTAssertEqual(calc.model.y, 1.234)
        XCTAssertEqual(calc.model.z, 42)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, 1.234)
        XCTAssertEqual(calc.model.y, 42)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.x, 2.345)
    }

    func testPairedStatisticsResultsRemovalAndUndo() throws {
        let calc = makeCalc()
        func press(_ code: Int) { calc.press(row: code / 5, column: code % 5) }
        for pair in ["4E1", "6E2", "8E3"] {
            type(calc, pair)
            press(120)
        }
        XCTAssertEqual(calc.model.statistics.registers, [3, 6, 14, 18, 116, 40])
        let snapshot = try JSONDecoder().decode(RPNCalculator.Model.self, from: JSONEncoder().encode(calc.model))
        XCTAssertEqual(snapshot.statistics, calc.model.statistics)
        press(122)
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 6)
        press(123)
        XCTAssertEqual(calc.model.x, 1)
        XCTAssertEqual(calc.model.y, 2)
        press(125)
        XCTAssertEqual(calc.model.x, 1, accuracy: 1e-12)
        press(126)
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 2)
        type(calc, "6E2")
        press(121)
        XCTAssertEqual(calc.model.statistics.registers, [2, 4, 10, 12, 80, 28])
        let stack = [calc.model.x, calc.model.y, calc.model.z, calc.model.t]
        press(124)
        XCTAssertEqual(calc.model.statistics.count, 0)
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z, calc.model.t], stack)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.statistics.count, 2)
        press(63)
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z, calc.model.t], [0, 0, 0, 0])
        XCTAssertEqual(calc.model.statistics.registers, Array(repeating: 0, count: 6))
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.statistics.count, 2)
    }

    func testAssignableConstantFinishesEntryAndCanBeUndone() {
        let calc = makeCalc()
        type(calc, "142")
        calc.press(row: 102, column: 2) // Speed of light, operation 512.
        XCTAssertEqual(calc.model.x, 299_792_458)
        XCTAssertEqual(calc.model.y, 142)
        XCTAssertFalse(calc.model.editing)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, 142)
        XCTAssertTrue(calc.model.editing)
    }

    func testAdvancedPlaceholdersPushValuesAndCanBeUndone() {
        let calc = makeCalc()
        type(calc, "42E")
        for key in RPNCalculator.advancedValueKeys {
            let previousX = calc.model.x
            calc.press(row: key / 5, column: key % 5)
            XCTAssertEqual(calc.model.x, Double(key - RPNCalculator.advancedValueKeys.lowerBound + 1))
            XCTAssertEqual(calc.model.y, previousX)
            XCTAssertFalse(calc.model.editing)
        }
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, Double(RPNCalculator.advancedValueKeys.count - 1))
    }

    func testAdvancedFunctionsPreserveRPNStackSemantics() {
        let cases: [(String, Double)] = [
            ("0", 0), ("0", 1), ("0", 0), ("5", 120),
            ("9", 3), ("4±", 4), ("8", 3), ("2.5±", -3),
            ("2.75±", -0.75), ("0", 0), ("180", .pi), ("7±E3", 2),
            ("0.5", log1p(0.5)), ("4", 16), ("0.5", expm1(0.5)), ("9±", -1), ("4", 0.25),
            ("0.5", asinh(0.5)), ("2", acosh(2)), ("0.5", atanh(0.5)),
        ]
        for (index, example) in cases.enumerated() {
            let calc = makeCalc()
            type(calc, "42E" + example.0)
            let code = RPNCalculator.advancedFunctionKeys.lowerBound + index
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.x, example.1, accuracy: 1e-12)
            XCTAssertEqual(calc.model.y, 42)
        }
    }

    func testAdvancedDropRemovesOnlyX() {
        let calc = makeCalc()
        type(calc, "1E2E3E4")
        let code = RPNCalculator.advancedFunctionKeys.lowerBound + 20
        calc.press(row: code / 5, column: code % 5)
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z, calc.model.t], [3, 2, 1, 1])
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, 4)
    }

    func testGoldenRatioIsEnteredAsAConstant() {
        let calc = makeCalc()
        type(calc, "2")
        let code = RPNCalculator.advancedFunctionKeys.lowerBound + 21
        calc.press(row: code / 5, column: code % 5)
        XCTAssertEqual(calc.model.x, (1 + sqrt(5)) / 2)
        XCTAssertEqual(calc.model.y, 2)
    }

    func testAdvancedClearResetsStackAndKeepsSavedData() {
        let calc = makeCalc()
        var snapshot = calc.model
        snapshot.stored = 42
        snapshot.numberedRegisters[0] = 9
        snapshot.programs[0] = [11, 15]
        calc.restore(snapshot)
        type(calc, "1E2E3E4e2")
        let code = RPNCalculator.advancedFunctionKeys.lowerBound + 22
        calc.press(row: code / 5, column: code % 5)
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z, calc.model.t], [0, 0, 0, 0])
        XCTAssertEqual(calc.model.display, "0")
        XCTAssertFalse(calc.model.editing)
        XCTAssertEqual(calc.model.stored, 42)
        XCTAssertEqual(calc.model.numberedRegisters[0], 9)
        XCTAssertEqual(calc.model.programs[0], [11, 15])
        XCTAssertTrue(calc.undo())
        XCTAssertTrue(calc.model.editing)
    }

    func testLogBasePercentAndLastX() {
        let calc = makeCalc()
        type(calc, "8E2")
        func advanced(_ offset: Int) {
            let code = RPNCalculator.advancedFunctionKeys.lowerBound + offset
            calc.press(row: code / 5, column: code % 5)
        }
        advanced(23)
        XCTAssertEqual(calc.model.x, 3, accuracy: 1e-12)
        advanced(25)
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 3)
        type(calc, "200E15")
        advanced(24)
        XCTAssertEqual(calc.model.x, 30)
        XCTAssertEqual(calc.model.y, 200)
        type(calc, "80E100")
        advanced(26)
        XCTAssertEqual(calc.model.x, 25)
        XCTAssertEqual(calc.model.y, 80)
        advanced(25)
        XCTAssertEqual(calc.model.x, 100)
        XCTAssertEqual(calc.model.y, 25)
    }

    func testGammaAcceptsFractionalValuesAndRejectsPoles() {
        let code = RPNCalculator.gammaKey
        for (keys, result) in [("5", 24.0), ("0.5", sqrt(Double.pi)), ("0.5±", -2 * sqrt(Double.pi))] {
            let calc = makeCalc()
            type(calc, keys)
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.x, result, accuracy: 1e-12)
        }
        let calc = makeCalc()
        type(calc, "2±")
        calc.press(row: code / 5, column: code % 5)
        XCTAssertEqual(calc.model.display, "NaN")
    }

    func testEveryConversionOperation() {
        let inputs: [(String, Double)] = [
            ("100", 212), ("32", 0), ("1", 0.3048), ("0.3048", 1),
            ("1", 2.54), ("2.54", 1), ("1", 1.609344), ("1.609344", 1),
            ("50E20", 10), ("50E20", 60), ("1", 0.45359237), ("0.4535923", 0.4535923 / 0.45359237),
            ("100E0.9", 90), ("90E0.9", 100), ("2E150", 300), ("300E150", 2),
            ("1", 236.5882365), ("236.5882", 236.5882 / 236.5882365),
        ]
        XCTAssertEqual(inputs.count, RPNCalculator.conversionKeys.count)
        for (code, example) in zip(RPNCalculator.conversionKeys, inputs) {
            let calc = makeCalc()
            type(calc, example.0)
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.x, example.1, accuracy: 1e-10, "Conversion code \(code)")
        }
    }

    func testRecordedConversionReplaysFromItsOpcode() {
        let calc = makeCalc()
        type(calc, "g÷100f")
        let code = RPNCalculator.conversionKeys.lowerBound
        calc.press(row: code / 5, column: code % 5)
        type(calc, "fg")
        XCTAssertEqual(calc.model.programs[0], [11, 16, 16, 4, code])
        type(calc, "0f÷")
        XCTAssertEqual(calc.model.x, 212)
    }

    func testCustomConversionUndoAndSavedMacroReplay() throws {
        let calc = makeCalc()
        type(calc, "g÷32")
        calc.pressConversion(.init(label: "K", scale: 5 / 9, offset: 255.3722222222222))
        XCTAssertEqual(calc.model.x, 273.15, accuracy: 1e-10)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, 32)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.x, 273.15, accuracy: 1e-10)
        type(calc, "fg")
        let data = try JSONEncoder().encode(calc.model)
        let saved = try JSONDecoder().decode(RPNCalculator.Model.self, from: data)
        let reopened = makeCalc()
        reopened.restore(saved)
        type(reopened, "0f÷")
        XCTAssertEqual(reopened.model.x, 273.15, accuracy: 1e-10)
    }

    func testExpandedMacroLetterStoresAndReplaysAssignedOperation() {
        let calc = makeCalc()
        func command(_ code: Int) { calc.press(row: code / 5, column: code % 5) }

        type(calc, "g")
        command(355)
        type(calc, "9")
        command(45)
        type(calc, "fg")
        XCTAssertEqual(calc.model.programs[25], [3, 45])

        type(calc, "0f")
        command(325)
        XCTAssertEqual(calc.model.x, 3)

        type(calc, "2gf")
        command(325)
        XCTAssertEqual(calc.model.x, 3)
    }

    func testMacroCombinesClassicConversionAndAdvancedOperations() {
        let calc = makeCalc()
        type(calc, "g÷5f")
        calc.pressConversion(.init(label: "Tip", scale: 0.2, keepsInput: true))
        type(calc, "+")
        let factorial = RPNCalculator.advancedFunctionKeys.lowerBound + 3
        calc.press(row: factorial / 5, column: factorial % 5)
        type(calc, "fg")

        XCTAssertEqual(calc.model.programs[0], [7, 4, RPNCalculator.customConversionBase, 15, factorial])
        XCTAssertEqual(calc.model.x, 720)
        type(calc, "0f÷")
        XCTAssertEqual(calc.model.x, 720)
    }

    func testGCDAndLCMUseTwoIntegers() {
        for (keys, offset, expected) in [("24E18", 28, 6.0), ("6±E8", 29, 24),
                                          ("0E9", 28, 9), ("9E0", 29, 0), ("0E0", 29, 0)] {
            let calc = makeCalc()
            type(calc, "42E" + keys)
            let code = RPNCalculator.advancedFunctionKeys.lowerBound + offset
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.x, expected)
            XCTAssertEqual(calc.model.y, 42)
        }
        let calc = makeCalc()
        type(calc, "4E2.5")
        let code = RPNCalculator.advancedFunctionKeys.lowerBound + 28
        calc.press(row: code / 5, column: code % 5)
        XCTAssertEqual(calc.model.display, "NaN")
    }

    func testCoordinateConversionsUseSelectedAngleUnitAndPreserveStackDepth() {
        for (unit, angle): (RPNCalculator.AngleUnit, Double) in [(.degrees, 126.86989764584402),
                                                                (.radians, atan2(4.0, -3.0))] {
            let calc = makeCalc()
            calc.angleUnit = unit
            type(calc, "42E17E4E3±")
            calc.press(row: 14, column: 3)
            XCTAssertEqual(calc.model.x, 5, accuracy: 1e-12)
            XCTAssertEqual(calc.model.y, angle, accuracy: 1e-12)
            XCTAssertEqual(calc.model.lastX, -3)
            XCTAssertEqual(calc.model.z, 17)
            XCTAssertEqual(calc.model.t, 42)

            calc.press(row: 14, column: 4)
            XCTAssertEqual(calc.model.x, -3, accuracy: 1e-12)
            XCTAssertEqual(calc.model.y, 4, accuracy: 1e-12)
            XCTAssertEqual(calc.model.lastX, 5)
            XCTAssertEqual(calc.model.z, 17)
            XCTAssertEqual(calc.model.t, 42)
        }
    }

    func testFixedDecimalsOnlyAffectReadoutAndCanBeReset() throws {
        let calc = makeCalc()
        type(calc, "1.23456E2")
        calc.press(row: 15, column: 1)
        XCTAssertNil(calc.model.fixedDecimals)
        type(calc, "2")
        XCTAssertEqual(calc.model.fixedDecimals, 2)
        XCTAssertEqual(calc.readout(for: 0).debugText, "     2.00")
        XCTAssertEqual(calc.readout(for: 1).debugText, "     1.23")
        XCTAssertEqual(calc.model.y, 1.23456)

        let saved = try JSONEncoder().encode(calc.model)
        let restored = try JSONDecoder().decode(RPNCalculator.Model.self, from: saved)
        XCTAssertEqual(restored.fixedDecimals, 2)
        XCTAssertTrue(calc.undo())
        XCTAssertNil(calc.model.fixedDecimals)
        XCTAssertTrue(calc.redo())

        type(calc, "3.14159")
        XCTAssertEqual(calc.readout(for: 0).debugText, "  3.14159")
        type(calc, "E")
        XCTAssertEqual(calc.readout(for: 0).debugText, "     3.14")
        calc.press(row: 15, column: 1)
        type(calc, ".")
        XCTAssertNil(calc.model.fixedDecimals)
        XCTAssertEqual(calc.readout(for: 0).debugText, "  3.14159")
    }

    func testFixedDecimalsRoundToFitTheDisplay() {
        for (input, places, expected) in [
            ("2.123456E.000007E10÷+", "6", " 2.123457"),
            ("1.23456", "7", "1.2345600"),
            ("12.34567", "7", "12.345670"),
            ("1234.567E.0008+", "6", "1234.5678"),
            ("1234.567E.0008+±", "6", "-1234.568"),
            ("99999.999E.0009+", "6", "100000.00"),
        ] {
            let calc = makeCalc()
            type(calc, input)
            let value = calc.model.x
            calc.press(row: 15, column: 1)
            type(calc, places)
            XCTAssertEqual(calc.model.fixedDecimals, Int(places))
            XCTAssertEqual(calc.readout(for: 0).debugText, expected)
            XCTAssertEqual(calc.model.x, value)
        }
    }

    func testFixWaitsForADigitOrAutomaticFormatting() {
        let calc = makeCalc()
        type(calc, "9E2")
        calc.press(row: 15, column: 1) // FIX
        type(calc, "×+gE")
        XCTAssertTrue(calc.model.awaitingFixDigit)
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 9)

        type(calc, "3")
        XCTAssertFalse(calc.model.awaitingFixDigit)
        XCTAssertEqual(calc.model.fixedDecimals, 3)
        XCTAssertEqual(calc.model.x, 2)

        calc.press(row: 15, column: 1)
        type(calc, ".")
        XCTAssertNil(calc.model.fixedDecimals)
        XCTAssertFalse(calc.model.awaitingFixDigit)
    }

    func testFixDigitsBeyondDisplayCapacityRestoreAutomaticFormatting() {
        for digit in ["8", "9"] {
            let calc = makeCalc()
            type(calc, "1.23456")
            calc.press(row: 15, column: 1)
            type(calc, "2")
            calc.press(row: 15, column: 1)
            type(calc, digit)
            XCTAssertNil(calc.model.fixedDecimals)
            XCTAssertEqual(calc.model.x, 1.23456)
            XCTAssertEqual(calc.readout(for: 0).debugText, "  1.23456")
        }
    }

    func testCombinationsUseYAsPopulationAndXAsSelection() {
        let code = RPNCalculator.advancedFunctionKeys.lowerBound + 30
        for (keys, expected) in [("5E2", 10.0), ("5E3", 10), ("5E0", 1), ("0E0", 1), ("1000E2", 499500)] {
            let calc = makeCalc()
            type(calc, "42E" + keys)
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.x, expected)
            XCTAssertEqual(calc.model.y, 42)
        }
        for keys in ["2E5", "5E2.5", "5E1±"] {
            let calc = makeCalc()
            type(calc, keys)
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.display, "NaN")
        }
    }

    func testAnglePreferenceAffectsOnlyOrdinaryTrig() {
        for (keys, expected) in [("30f1", 0.5), ("60f2", 0.5), ("45f3", 1.0),
                                 ("0.5g1", 30), ("0.5g2", 60), ("1g3", 45)] {
            let calc = makeCalc()
            calc.angleUnit = .degrees
            type(calc, keys)
            XCTAssertEqual(calc.model.x, expected, accuracy: 1e-12)
        }
        let calc = makeCalc()
        type(calc, "1g3")
        XCTAssertEqual(calc.model.x, .pi / 4, accuracy: 1e-12)
        calc.angleUnit = .degrees
        type(calc, "1")
        let sinhKey = RPNCalculator.advancedFunctionKeys.lowerBound
        calc.press(row: sinhKey / 5, column: sinhKey % 5)
        XCTAssertEqual(calc.model.x, sinh(1), accuracy: 1e-12)
    }

    func testExponentEntryKeepsTheStackUntilEnter() {
        let calc = makeCalc()
        type(calc, "8E7E2E45e")
        XCTAssertEqual(calc.readout(for: 0).debugText, "    45 0")
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z, calc.model.t], [45, 2, 7, 8])
        type(calc, "3E")
        XCTAssertEqual(calc.model.display, "45000")
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z, calc.model.t], [45000, 45000, 2, 7])
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "45E3")
        XCTAssertEqual(calc.model.y, 2)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.display, "45000")
    }

    func testEnterHoldPreviewCanBeCancelledWithoutChangingHistoryOrRecording() {
        let calc = makeCalc()
        type(calc, "g÷45e3")
        XCTAssertTrue(calc.undo())
        let before = calc.model

        calc.beginExponentPreview()
        XCTAssertEqual(calc.model.display, "1E0")
        calc.finishExponentPreview(cancelled: true)
        XCTAssertEqual(calc.model, before)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.display, "45E3")

        calc.beginExponentPreview()
        XCTAssertEqual(calc.model.display, "1E0")
        calc.finishExponentPreview()
        XCTAssertEqual(calc.model.programs[0].last, RPNCalculator.exponentKey)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "45E3")
        XCTAssertEqual(calc.model.programs[0].last, 13)
    }

    func testHoldingEnterDuringExponentEntryStartsTheNextNumber() {
        let calc = makeCalc()
        type(calc, "2Ee9e")
        XCTAssertEqual(calc.model.display, "1E0")
        XCTAssertEqual([calc.model.x, calc.model.y, calc.model.z], [1, 1e9, 2])
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "1E9")
        XCTAssertEqual(calc.model.y, 2)
        XCTAssertTrue(calc.redo())
        type(calc, "3+")
        XCTAssertEqual(calc.model.x, 1_000_001_000)
        XCTAssertEqual(calc.model.y, 2)
    }

    func testExponentSignDeleteAndDirectOperation() {
        let calc = makeCalc()
        type(calc, "2E45e23±gE")
        XCTAssertEqual(calc.model.display, "45E-2")
        type(calc, "×")
        XCTAssertEqual(calc.model.x, 0.9, accuracy: 0.000_001)

        let threeDigits = makeCalc()
        type(threeDigits, "1e±123")
        XCTAssertEqual(threeDigits.model.display, "1E-123")
        XCTAssertEqual(threeDigits.readout(for: 0).debugText, "   1-123")
        type(threeDigits, "E")
        XCTAssertEqual(threeDigits.model.x, 1e-123)

        let implicit = makeCalc()
        type(implicit, "e4E")
        XCTAssertEqual(implicit.model.x, 10000)

        let completed = makeCalc()
        type(completed, "42Ee")
        XCTAssertEqual(completed.model.display, "1E0")
        XCTAssertEqual(completed.model.y, 42)
        type(completed, "9")
        XCTAssertEqual(completed.model.x, 1e9)
        XCTAssertEqual(completed.model.y, 42)
        let zero = makeCalc()
        type(zero, "0e4E")
        XCTAssertEqual(zero.model.x, 0)
    }

    func testExponentEntryRecordsOneDistinctMacroKey() {
        let calc = makeCalc()
        type(calc, "g÷45e3Eg÷")
        XCTAssertEqual(calc.model.programs[0], [6, 7, RPNCalculator.exponentKey, 13, 14])
        type(calc, "fEf÷")
        XCTAssertEqual(calc.model.x, 45000)
        XCTAssertEqual(calc.model.y, 45000)
    }

    func testEntryStopsAtEightDigits() {
        let calc = makeCalc()
        type(calc, "123456789")
        XCTAssertEqual(calc.model.display, "12345678")
        XCTAssertEqual(calc.model.x, 12_345_678)
        XCTAssertEqual(calc.readout(for: 0).debugText, "12345678")
        type(calc, "E")
        XCTAssertEqual(calc.readout(for: 1).debugText, "12345678")
    }

    func testDecimalSignAndDelete() {
        let calc = makeCalc()
        type(calc, "1.5±")
        XCTAssertEqual(calc.model.display, "-1.5")
        type(calc, "gE")
        XCTAssertEqual(calc.model.display, "-1.")
        XCTAssertEqual(calc.model.x, -1)
    }

    func testSecondDecimalIsIgnored() {
        let calc = makeCalc()
        type(calc, "1.5.6")
        XCTAssertEqual(calc.model.display, "1.56")
    }

    func testArithmeticStackLiftAndDuplicate() {
        let calc = makeCalc()
        type(calc, "6E3+")
        XCTAssertEqual(calc.model.display, "9")
        XCTAssertEqual(calc.model.y, 0)

        type(calc, "E")
        XCTAssertEqual(calc.model.x, 9)
        XCTAssertEqual(calc.model.y, 9)

        type(calc, "2×")
        XCTAssertEqual(calc.model.display, "18")
        XCTAssertEqual(calc.model.y, 0)
    }

    func testDivideAndPower() {
        let calc = makeCalc()
        type(calc, "8E2÷")
        XCTAssertEqual(calc.model.display, "4")

        type(calc, "2E8f×")
        XCTAssertEqual(calc.model.display, "256")
    }

    func testReciprocalLogAndRoot() {
        let calc = makeCalc()
        type(calc, "5Ef6")
        XCTAssertEqual(calc.model.display, "0.2")

        type(calc, "100Eg5")
        XCTAssertEqual(calc.model.x, 2, accuracy: 1e-9)

        type(calc, "42E256g×")
        XCTAssertEqual(calc.model.x, 16)
        XCTAssertEqual(calc.model.y, 42)
    }

    func testGeneralRootUsesDegreeInXAndRadicandInY() {
        let code = RPNCalculator.advancedFunctionKeys.lowerBound + 31
        for (keys, expected) in [("256E2", 16.0), ("27±E3", -3), ("16E2±", 0.25)] {
            let calc = makeCalc()
            type(calc, "42E" + keys)
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.x, expected, accuracy: 1e-12)
            XCTAssertEqual(calc.model.y, 42)
        }
        for keys in ["16E0", "16±E2"] {
            let calc = makeCalc()
            type(calc, keys)
            calc.press(row: code / 5, column: code % 5)
            XCTAssertEqual(calc.model.display, "NaN")
        }
    }

    func testRootSwapPreservesRecordedMacros() {
        let calc = makeCalc()
        var previous = calc.model
        previous.programs[0] = [9, 5]
        calc.restore(previous)
        type(calc, "27E3f÷")
        XCTAssertEqual(calc.model.x, 3, accuracy: 1e-12)

        type(calc, "g7g×g7")
        XCTAssertEqual(calc.model.programs[1], [9, 45])
        type(calc, "81f7")
        XCTAssertEqual(calc.model.x, 9)
    }

    func testConstantsMemoryAndSwap() {
        let calc = makeCalc()
        type(calc, "g0")
        XCTAssertEqual(calc.model.x, Double.pi, accuracy: 1e-12)
        XCTAssertEqual(calc.readout(for: 0).debugText, "3.1415926")

        type(calc, "f+")
        let stored = calc.model.stored
        type(calc, "3g+")
        XCTAssertEqual(calc.model.x, stored, accuracy: 1e-12)
        XCTAssertEqual(calc.model.y, 3)

        type(calc, "2E3f.")
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 3)
    }

    func testTrigAndIntegerPart() {
        let calc = makeCalc()
        type(calc, "0f1")
        XCTAssertEqual(calc.model.x, 0, accuracy: 1e-12)

        type(calc, "3.14±g6")
        XCTAssertEqual(calc.model.display, "-3")
    }

    func testEnterDuplicatesForASquareAndTheNextNumberReplacesX() {
        let squared = makeCalc()
        type(squared, "5E×")
        XCTAssertEqual(squared.model.x, 25)
        XCTAssertEqual(squared.model.y, 0)

        let replaced = makeCalc()
        type(replaced, "5E7")
        XCTAssertEqual(replaced.model.x, 7)
        XCTAssertEqual(replaced.model.y, 5)
        XCTAssertEqual(replaced.model.z, 0)

        let e = makeCalc()
        type(e, "5Ef0")
        XCTAssertEqual(e.model.y, 5)
        XCTAssertEqual(e.model.x, Foundation.exp(1), accuracy: 1e-12)

        let pi = makeCalc()
        type(pi, "5Eg0")
        XCTAssertEqual(pi.model.y, 5)
        XCTAssertEqual(pi.model.x, Double.pi, accuracy: 1e-12)

        let cleared = makeCalc()
        type(cleared, "5fE3")
        XCTAssertEqual(cleared.model.x, 3)
        XCTAssertEqual(cleared.model.y, 0)

        let stored = makeCalc()
        type(stored, "5f+3")
        XCTAssertEqual(stored.model.stored, 5)
        XCTAssertEqual(stored.model.x, 3)
        XCTAssertEqual(stored.model.y, 0)

        let lifted = makeCalc()
        type(lifted, "5E×3")
        XCTAssertEqual(lifted.model.x, 3)
        XCTAssertEqual(lifted.model.y, 25)
    }

    func testPopDuplicatesT() {
        let calc = makeCalc()
        type(calc, "4E3E2E1×")
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 3)
        XCTAssertEqual(calc.model.z, 4)
        XCTAssertEqual(calc.model.t, 4)
    }

    func testRoll() {
        let calc = makeCalc()
        type(calc, "1E2E3")
        XCTAssertEqual(calc.model.x, 3)
        XCTAssertEqual(calc.model.y, 2)
        XCTAssertEqual(calc.model.z, 1)

        type(calc, "f±")
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 1)
        XCTAssertEqual(calc.model.z, 0)
        XCTAssertEqual(calc.model.t, 3)

        type(calc, "g±")
        XCTAssertEqual(calc.model.x, 3)
        XCTAssertEqual(calc.model.y, 2)
        XCTAssertEqual(calc.model.z, 1)
    }

    func testRollDownMatchesTheHP35() {
        let calc = makeCalc()
        type(calc, "4E3E2E1")
        XCTAssertEqual(calc.model.x, 1)
        XCTAssertEqual(calc.model.y, 2)
        XCTAssertEqual(calc.model.z, 3)
        XCTAssertEqual(calc.model.t, 4)

        type(calc, "f±")
        XCTAssertEqual(calc.model.x, 2)
        type(calc, "f±")
        XCTAssertEqual(calc.model.x, 3)
        type(calc, "f±")
        XCTAssertEqual(calc.model.x, 4)
    }

    func testOverDuplicatesY() {
        let calc = makeCalc()
        type(calc, "2E3g.")
        XCTAssertEqual(calc.model.x, 2)
        XCTAssertEqual(calc.model.y, 3)
        XCTAssertEqual(calc.model.z, 2)
    }

    func testProgramRecordsKeysAndDropsTheStopChord() {
        let calc = makeCalc()
        type(calc, "g÷2+g÷")
        XCTAssertFalse(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[0], [12, 15])

        type(calc, "5Ef÷")
        XCTAssertEqual(calc.model.display, "7")
    }

    func testDisplayTapIsNotRecorded() {
        let calc = makeCalc()
        type(calc, "g÷2")
        calc.pressDisplay()
        XCTAssertTrue(calc.model.fullscreen)
        XCTAssertEqual(calc.model.programs[0], [12])
        calc.pressDisplay()
        XCTAssertFalse(calc.model.fullscreen)
        XCTAssertEqual(calc.model.programs[0], [12])
        type(calc, "+g÷")
        XCTAssertFalse(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[0], [12, 15])
    }

    func testRandomPushesTheStack() {
        let calc = makeCalc()
        calc.randomSource = { 0.25 }
        type(calc, "6Ef-")
        XCTAssertEqual(calc.model.x, 0.25)
        XCTAssertEqual(calc.model.y, 6)
        XCTAssertFalse(calc.model.editing)
    }

    func testShiftModesCancelAndChain() {
        let calc = makeCalc()
        func press(_ code: Int) { calc.press(row: code / 5, column: code % 5) }
        press(4) // G
        press(4)
        XCTAssertFalse(calc.model.fMode)
        XCTAssertFalse(calc.model.gMode)

        press(4) // G then F keeps only F.
        press(9)
        XCTAssertFalse(calc.model.fMode)
        XCTAssertTrue(calc.model.gMode)

        press(4) // F then G enables iteration.
        XCTAssertTrue(calc.model.fMode)
        XCTAssertTrue(calc.model.gMode)
        press(4) // Release G and keep F.
        XCTAssertFalse(calc.model.fMode)
        XCTAssertTrue(calc.model.gMode)
        press(4)
        press(9) // Release F and keep G.
        XCTAssertTrue(calc.model.fMode)
        XCTAssertFalse(calc.model.gMode)
    }

    func testMacroIterationChordDoesNotExecuteMath() {
        for operation in [5, 6, 14, 15] {
            let calc = makeCalc()
            type(calc, "9E2gf") // In the test notation, lowercase g is physical F.
            calc.press(row: operation / 5, column: operation % 5)
            XCTAssertEqual(calc.model.x, 2)
            XCTAssertEqual(calc.model.y, 9)
            XCTAssertFalse(calc.model.fMode)
            XCTAssertFalse(calc.model.gMode)
        }
    }

    func testNumberedRegistersAreIndependentAndPersist() throws {
        let calc = makeCalc()
        for digit in 0...9 {
            type(calc, String(100 + digit))
            calc.press(row: 15, column: 3)
            type(calc, String(digit))
        }
        XCTAssertEqual(calc.model.numberedRegisters, (100...109).map(Double.init))
        XCTAssertEqual(calc.model.x, 109)
        XCTAssertEqual(calc.model.stored, 0)

        let snapshot = try JSONEncoder().encode(calc.model)
        let restored = try JSONDecoder().decode(RPNCalculator.Model.self, from: snapshot)
        calc.restore(restored)
        for digit in (0...9).reversed() {
            calc.press(row: 15, column: 4)
            type(calc, String(digit))
            XCTAssertEqual(calc.model.x, Double(100 + digit))
        }
    }

    func testNumberedStorageAndRecallReplayInMacro() {
        let calc = makeCalc()
        type(calc, "g÷42f")
        calc.press(row: 15, column: 3)
        type(calc, "7fEg")
        calc.press(row: 15, column: 4)
        type(calc, "7g÷")
        XCTAssertEqual(calc.model.programs[0], [6, 12, 4, 78, 1, 4, 14, 9, 79, 1])
        XCTAssertEqual(calc.model.x, 42)

        type(calc, "99")
        calc.press(row: 15, column: 3)
        type(calc, "7")
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.numberedRegisters[7], 42)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.numberedRegisters[7], 99)
        type(calc, "f÷")
        XCTAssertEqual(calc.model.numberedRegisters[7], 42)
        XCTAssertEqual(calc.model.x, 42)
    }

    func testStoreAndRecallCompleteTheNumber() {
        let stored = makeCalc()
        type(stored, "42f+8")
        XCTAssertEqual(stored.model.stored, 42)
        XCTAssertEqual(stored.model.x, 8)
        XCTAssertEqual(stored.model.y, 0)
        XCTAssertEqual(stored.model.display, "8")

        let recall = makeCalc()
        type(recall, "7f+")
        type(recall, "42g+8")
        XCTAssertEqual(recall.model.x, 8)
        XCTAssertEqual(recall.model.y, 7)
        XCTAssertEqual(recall.model.z, 42)

    }

    func testRemovedLetterStorageChordsDoNotTouchMemory() {
        let calc = makeCalc()
        type(calc, "42f+12gf+")
        XCTAssertEqual(calc.model.stored, 42)
        XCTAssertEqual(calc.model.x, 12)
        type(calc, "fg+") // Physical G, F, + uses the ordinary F Recall.
        XCTAssertEqual(calc.model.x, 42)
        XCTAssertFalse(calc.model.fMode)
        XCTAssertFalse(calc.model.gMode)
        XCTAssertEqual(calc.model.numberedRegisters, Array(repeating: 0, count: 10))
    }

    func testFullscreenConsumesTheNextKey() {
        let calc = makeCalc()
        type(calc, "1")
        calc.pressDisplay()
        XCTAssertTrue(calc.model.fullscreen)
        type(calc, "+")
        XCTAssertFalse(calc.model.fullscreen)
        XCTAssertEqual(calc.model.display, "1")
        XCTAssertEqual(calc.model.y, 0)
    }

    func testReadoutShapes() {
        let calc = makeCalc()
        XCTAssertEqual(calc.readout(for: 0).debugText, "       0")

        type(calc, "42")
        XCTAssertEqual(calc.readout(for: 0).debugText, "      42")

        type(calc, "E2503.03±")
        XCTAssertEqual(calc.model.display, "-2503.03")
        XCTAssertEqual(calc.readout(for: 0).debugText, " -2503.03")

        let fraction = makeCalc()
        type(fraction, "1E3÷")
        XCTAssertEqual(fraction.model.display, "0.3333333333333333")
        XCTAssertEqual(fraction.readout(for: 0).debugText, "0.3333333")

        let product = makeCalc()
        type(product, "37E1.8×")
        XCTAssertEqual(product.readout(for: 0).debugText, "     66.6")
    }

    func testScientificNotation() {
        XCTAssertEqual(
            LCDRenderer.render(value: 100_000_000, text: "100000000").debugText,
            "    1.0 8"
        )
        XCTAssertEqual(
            LCDRenderer.render(value: -10_000_000, text: "-10000000").debugText,
            "   -1.0 7"
        )
        XCTAssertEqual(
            LCDRenderer.render(value: 0.0001, text: DoubleFormat.displayValue(0.0001)).debugText,
            "    1.0-4"
        )
        XCTAssertEqual(
            LCDRenderer.render(value: .infinity, text: "Infinity").debugText,
            "   1nfin"
        )
        XCTAssertEqual(
            LCDRenderer.render(value: .nan, text: "NaN").debugText,
            "   error"
        )
    }

    func testDivisionByZeroShowsInfinity() {
        let calc = makeCalc()
        type(calc, "1E0÷")
        XCTAssertEqual(calc.model.display, "Infinity")
        XCTAssertTrue(calc.model.x.isInfinite)
        XCTAssertEqual(calc.readout(for: 0).debugText, "   1nfin")
    }

    func testNaNDisplayClearsTheValue() {
        let calc = makeCalc()
        type(calc, "0E0÷")
        XCTAssertEqual(calc.model.display, "NaN")
        XCTAssertEqual(calc.model.x, 0)
        XCTAssertEqual(calc.readout(for: 0).debugText, "   error")
    }

    func testSnapshotRoundTrip() throws {
        let calc = makeCalc()
        type(calc, "g÷2+fg")
        type(calc, "6f+")
        let encoder = JSONEncoder()
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "inf",
            negativeInfinity: "-inf",
            nan: "nan"
        )
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "inf",
            negativeInfinity: "-inf",
            nan: "nan"
        )
        let data = try encoder.encode(calc.model)
        let restored = try decoder.decode(RPNCalculator.Model.self, from: data)
        let other = RPNCalculator()
        other.restore(restored)
        XCTAssertEqual(other.model.programs[0], [12, 15])
        XCTAssertEqual(other.model.stored, 6)
        XCTAssertEqual(other.model.display, "6")
        XCTAssertFalse(other.undo())
    }

    func testSyncedCalculationBringsOnlyTheActiveRecording() {
        let calc = makeCalc()
        type(calc, "12")
        var programs = calc.model.programs
        programs[0] = [15]
        programs[2] = [16]
        calc.applySyncedPrograms(programs)
        var recording = calc.model
        recording.x = 9
        recording.display = "9"
        recording.recMode = true
        recording.progNum = 2
        recording.programs[2] = [11, 12]
        recording.programs[0] = [99]
        calc.applySyncedCalculation(recording)
        XCTAssertTrue(calc.model.recMode)
        XCTAssertEqual(calc.model.progNum, 2)
        XCTAssertEqual(calc.model.programs[2], [11, 12])
        XCTAssertEqual(calc.model.programs[0], [15])
        XCTAssertEqual(calc.model.x, 9)
        XCTAssertTrue(calc.undo())
        XCTAssertFalse(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[2], [16])
        XCTAssertEqual(calc.model.x, 12)

        calc.applySyncedCalculation(recording)
        var stopped = RPNCalculator.Model()
        stopped.x = 4
        stopped.display = "4"
        stopped.programs[2] = [1, 2, 3]
        calc.applySyncedCalculation(stopped)
        XCTAssertFalse(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[2], [16])
        XCTAssertEqual(calc.model.programs[0], [15])
        XCTAssertEqual(calc.model.x, 4)
        XCTAssertTrue(calc.undo())
        XCTAssertTrue(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[2], [11, 12])
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.programs[2], [16])
    }

    func testSyncedCalculationDiscardsLocalDraftWhenSwitchingRecordingSlots() {
        let calc = makeCalc()
        var programs = calc.model.programs
        programs[0] = [15]
        programs[2] = [16]
        calc.applySyncedPrograms(programs)
        press(calc, 330)
        type(calc, "7")
        XCTAssertTrue(calc.model.recMode)
        XCTAssertNotEqual(calc.model.programs[0], [15])
        var incoming = calc.model
        incoming.progNum = 2
        incoming.programs[2] = [11, 12]
        calc.applySyncedCalculation(incoming)
        XCTAssertEqual(calc.model.programs[0], [15])
        XCTAssertEqual(calc.model.programs[2], [11, 12])

        incoming.recMode = false
        calc.applySyncedCalculation(incoming)
        XCTAssertEqual(calc.model.programs[0], [15])
        XCTAssertEqual(calc.model.programs[2], [16])
    }

    func testPhoneRandomDrawIsTheDrawTheWatchExecutes() {
        let calc = makeCalc()
        calc.randomSource = { 0.5 }
        calc.supplyRandom([0.25]) {
            type(calc, "f-")
        }
        XCTAssertEqual(calc.model.x, 0.25)
        type(calc, "f-")
        XCTAssertEqual(calc.model.x, 0.5)
    }

    func testApplyingSyncedCalculationPreservesPrecisionLocalViewAndMacros() {
        let calc = makeCalc()
        type(calc, "g÷2g÷3")
        calc.pressDisplay()
        let initialX = calc.model.x
        var remote = RPNCalculator.Model()
        remote.x = 1.0 / 3.0
        remote.display = "0.333333"
        remote.stored = 12
        calc.applySyncedCalculation(remote)
        XCTAssertEqual(calc.model.x, 1.0 / 3.0)
        XCTAssertEqual(calc.model.stored, 12)
        XCTAssertEqual(calc.model.programs[0], [12])
        XCTAssertTrue(calc.model.fullscreen)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, initialX)
        XCTAssertTrue(calc.model.fullscreen)
    }

    func testRemoteKeysAndConversionsPreserveExpandedRegisters() {
        let calc = makeCalc()
        type(calc, "9")
        calc.pressDisplay()

        // Shift selection and a resolved function both work with registers visible.
        calc.press(row: 0, column: 4, preservingStackView: true)
        XCTAssertTrue(calc.model.fMode)
        XCTAssertTrue(calc.model.fullscreen)
        let squareRoot = RPNCalculator.advancedFunctionKeys.lowerBound + 4
        calc.press(row: squareRoot / 5, column: squareRoot % 5, preservingStackView: true)
        XCTAssertEqual(calc.model.x, 3)
        XCTAssertTrue(calc.model.fullscreen)

        calc.pressConversion(.init(label: "double", scale: 2, offset: 0), preservingStackView: true)
        XCTAssertEqual(calc.model.x, 6)
        XCTAssertTrue(calc.model.fullscreen)
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.x, 3)
        XCTAssertTrue(calc.model.fullscreen)

        calc.press(row: 0, column: 4)
        XCTAssertFalse(calc.model.fullscreen)
        XCTAssertFalse(calc.model.fMode)
        XCTAssertEqual(calc.model.x, 3)
    }

    func testStackViewIsNotAnUndoStep() {
        let calc = makeCalc()
        type(calc, "12")
        calc.pressDisplay()
        XCTAssertTrue(calc.model.fullscreen)

        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "1")
        XCTAssertTrue(calc.model.fullscreen)

        calc.pressDisplay()
        XCTAssertFalse(calc.model.fullscreen)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.display, "12")
        XCTAssertFalse(calc.model.fullscreen)

        calc.pressDisplay()
        type(calc, "+")
        XCTAssertFalse(calc.model.fullscreen)
        XCTAssertEqual(calc.model.display, "12")
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "1")
    }

    func testUndoNamesTheKeyItReverses() {
        let calc = makeCalc()
        type(calc, "12+")
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.replayedKey, 15)
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.replayedKey, 15)
    }

    func testUndoRedoEachKeystroke() {
        let calc = makeCalc()
        type(calc, "12+3")
        XCTAssertEqual(calc.model.display, "3")
        XCTAssertEqual(calc.model.y, 12)

        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "12")
        XCTAssertEqual(calc.model.y, 0)
        XCTAssertFalse(calc.model.editing)

        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "12")
        XCTAssertTrue(calc.model.editing)

        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "1")
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "0")
        XCTAssertFalse(calc.undo())

        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.display, "1")
        XCTAssertTrue(calc.redo())
        XCTAssertEqual(calc.model.display, "12")
        XCTAssertTrue(calc.model.editing)
    }

    func testNewKeystrokeDropsRedo() {
        let calc = makeCalc()
        type(calc, "12")
        XCTAssertTrue(calc.undo())
        type(calc, "9")
        XCTAssertFalse(calc.redo())
        XCTAssertEqual(calc.model.display, "19")
    }

    func testIgnoredDigitIsNotAnUndoStep() {
        let calc = makeCalc()
        type(calc, "123456789")
        XCTAssertEqual(calc.model.display, "12345678")
        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "1234567")
    }

    func testMacroCompletesTheNumberBeingTyped() {
        let calc = makeCalc()
        type(calc, "212g÷")
        XCTAssertFalse(calc.model.editing)
        XCTAssertEqual(calc.model.x, 212)
        XCTAssertEqual(calc.model.y, 0)
        XCTAssertEqual(calc.model.programs[0], [])

        type(calc, "32-1.8÷g÷")
        XCTAssertEqual(calc.model.programs[0], [13, 12, 10, 11, 17, 2, 0])

        let play = makeCalc()
        play.restore(calc.model)
        type(play, "212f÷")
        XCTAssertEqual(play.model.x, 100, accuracy: 1e-9)
        XCTAssertFalse(play.model.editing)

        let square = makeCalc()
        type(square, "g÷E×g÷")
        XCTAssertEqual(square.model.programs[0], [14, 5])
        type(square, "5f÷")
        XCTAssertEqual(square.model.x, 25)
        XCTAssertEqual(square.model.y, 0)
    }

    func testRecordingACallDoesNotCopyTheOtherProgram() {
        let calc = makeCalc()
        type(calc, "g91g9")
        XCTAssertEqual(calc.model.programs[3], [11])

        type(calc, "g8f9+g8")
        XCTAssertEqual(calc.model.programs[2], [4, 3, 15])

        type(calc, "10f8")
        XCTAssertEqual(calc.model.x, 11)
    }

    func testRerecordingInsertsThePreviousMacroOnce() {
        let calc = makeCalc()
        type(calc, "g82×g8")
        XCTAssertEqual(calc.model.programs[2], [12, 5])

        type(calc, "g8+")
        XCTAssertEqual(calc.model.programs[2], [15])
        type(calc, "f8")
        XCTAssertTrue(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[2], [15, 12, 5])

        type(calc, "g8")
        XCTAssertFalse(calc.model.recMode)
        XCTAssertEqual(calc.model.programs[2], [15, 12, 5])

        type(calc, "10f8")
        XCTAssertEqual(calc.model.x, 20)
    }

    func testUndoOfProgramPlayIsOneKeystroke() {
        let calc = makeCalc()
        type(calc, "g÷2+g÷")
        type(calc, "5Ef÷")
        XCTAssertEqual(calc.model.display, "7")

        XCTAssertTrue(calc.undo())
        XCTAssertEqual(calc.model.display, "5")
        XCTAssertTrue(calc.model.fMode)

        XCTAssertTrue(calc.undo())
        XCTAssertFalse(calc.model.fMode)
        XCTAssertEqual(calc.model.display, "5")
    }

    func testRepeatRunsTheProgramAndPopsTheCount() {
        let calc = makeCalc()
        type(calc, "g÷1+g÷")
        calc.yieldsRepeats = false
        type(calc, "8E5gf÷")
        XCTAssertEqual(calc.model.x, 13)
        XCTAssertEqual(calc.model.y, 1)
        XCTAssertFalse(calc.model.fMode)
    }

    func testInfiniteRepeatStopsOnAKeyEvenInsideAnotherMacro() {
        for chord in ["gf÷", "f7"] {
            let calc = makeCalc()
            var snapshot = calc.model
            snapshot.programs[0] = [11, 15] // 1 +
            snapshot.programs[1] = [9, 4, 0, 3] // G F A, then 9
            calc.restore(snapshot)
            calc.yieldsRepeats = false
            type(calc, "8E1E0÷")
            XCTAssertEqual(calc.model.x, .infinity)
            type(calc, chord)
            XCTAssertEqual(calc.model.x, 8)

            let stopped = expectation(description: "key stops repeat")
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(40)) {
                let last = calc.model.x
                XCTAssertGreaterThan(last, 8)
                self.type(calc, "f")
                DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(20)) {
                    XCTAssertEqual(calc.model.x, last)
                    XCTAssertTrue(calc.model.fMode)
                    stopped.fulfill()
                }
            }
            wait(for: [stopped], timeout: 1)
        }
    }

    func testPlainPlayDoesNotRepeat() {
        let calc = makeCalc()
        type(calc, "g÷1+g÷")
        type(calc, "8E5f÷")
        XCTAssertEqual(calc.model.x, 6)
        XCTAssertEqual(calc.model.y, 8)
    }

    func testRepeatPublishesEveryStep() {
        let calc = makeCalc()
        type(calc, "g÷1+g÷")
        var seen: [String] = []
        let watch = calc.$model.sink { seen.append($0.display) }
        type(calc, "8E3gf÷")
        let done = expectation(description: "finished")
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(80)) {
            done.fulfill()
        }
        wait(for: [done], timeout: 1)
        watch.cancel()
        XCTAssertTrue(seen.contains("9"))
        XCTAssertTrue(seen.contains("10"))
        XCTAssertTrue(seen.contains("11"))
    }

    func testRepeatStopsWhenAKeyIsPressed() {
        let calc = makeCalc()
        type(calc, "g÷1+g÷")
        type(calc, "8E4gf÷")
        let started = expectation(description: "started")
        var stoppedAt = 0.0
        func watch() {
            if calc.model.x > 8 {
                stoppedAt = calc.model.x
                self.type(calc, "f")
                started.fulfill()
            } else {
                DispatchQueue.main.async(execute: watch)
            }
        }
        DispatchQueue.main.async(execute: watch)
        wait(for: [started], timeout: 1)
        let settled = expectation(description: "settled")
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(40)) {
            settled.fulfill()
        }
        wait(for: [settled], timeout: 1)
        XCTAssertEqual(calc.model.x, stoppedAt)
        XCTAssertTrue(calc.model.fMode)
    }

    func testDisplayTapDoesNotStopARepeat() {
        let calc = makeCalc()
        type(calc, "g÷1+g÷")
        type(calc, "8E40gf÷")
        let expanded = expectation(description: "expanded")
        DispatchQueue.main.async {
            calc.pressDisplay()
            XCTAssertTrue(calc.model.fullscreen)
            expanded.fulfill()
        }
        wait(for: [expanded], timeout: 1)
        let baseline = calc.model.x
        let grew = expectation(description: "grew")
        func watch() {
            if calc.model.x > baseline + 2 {
                grew.fulfill()
            } else {
                DispatchQueue.main.async(execute: watch)
            }
        }
        DispatchQueue.main.async(execute: watch)
        wait(for: [grew], timeout: 1)
        XCTAssertTrue(calc.model.fullscreen)
        type(calc, "f")
    }

    func testNestedRepeatPublishesEachInnerStep() {
        let calc = makeCalc()
        calc.yieldsRepeats = false
        type(calc, "g÷1+g÷")
        type(calc, "g73gf÷g7")
        XCTAssertEqual(calc.model.programs[1], [13, 9, 4, 0])
        calc.yieldsRepeats = true
        var seen: [String] = []
        let watch = calc.$model.sink { seen.append($0.display) }
        type(calc, "f7")
        let done = expectation(description: "finished")
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(80)) {
            done.fulfill()
        }
        wait(for: [done], timeout: 1)
        watch.cancel()
        XCTAssertTrue(seen.contains("5"))
        XCTAssertTrue(seen.contains("6"))
        XCTAssertTrue(seen.contains("7"))
        XCTAssertEqual(calc.model.x, 7)
    }

    private func press(_ calc: RPNCalculator, _ code: Int) {
        calc.press(row: code / 5, column: code % 5)
    }

    private func ready(_ calc: RPNCalculator, _ edit: (inout RPNCalculator.Model) -> Void) {
        var model = calc.model
        model.x = 0
        model.y = 0
        model.z = 0
        model.t = 0
        model.display = "0"
        model.editing = false
        model.lift = true
        edit(&model)
        calc.restore(model)
    }

    func testSavedErrorKeepsXAtZero() throws {
        let calc = makeCalc()
        ready(calc) {
            $0.x = -1
            $0.display = "-1"
        }
        press(calc, 226)
        XCTAssertEqual(calc.model.display, "NaN")
        XCTAssertEqual(calc.model.x, 0)
        let saved = try JSONEncoder().encode(calc.model)
        let loaded = try JSONDecoder().decode(RPNCalculator.Model.self, from: saved)
        calc.restore(loaded)
        XCTAssertEqual(calc.model.x, 0)
        type(calc, "1")
        XCTAssertEqual(calc.model.x, 1)
        XCTAssertEqual(calc.model.y, 0)
        XCTAssertNotEqual(calc.model.display, "NaN")
    }

    func testSaveWithoutLiftPushesTheNextDigit() throws {
        let calc = makeCalc()
        var snapshot = calc.model
        snapshot.x = 5
        snapshot.y = 1
        snapshot.display = "5"
        snapshot.editing = false
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        legacy.removeValue(forKey: "lift")
        let restored = try JSONDecoder().decode(RPNCalculator.Model.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertTrue(restored.lift)
        calc.restore(restored)
        type(calc, "7")
        XCTAssertEqual(calc.model.x, 7)
        XCTAssertEqual(calc.model.y, 5)
    }

    func testTVMRecallIgnoresDigitsPastFV() {
        let calc = makeCalc()
        ready(calc) {
            $0.x = 9
            $0.display = "9"
            $0.tvmRegisters = [10, 20, 30, 40, 50]
        }
        press(calc, 142)
        XCTAssertTrue(calc.model.awaitingRegisterSelection)
        type(calc, "5")
        XCTAssertEqual(calc.model.x, 9)
        XCTAssertTrue(calc.model.awaitingRegisterSelection)
        type(calc, "g")
        XCTAssertTrue(calc.model.gMode)
        XCTAssertTrue(calc.model.awaitingRegisterSelection)
        type(calc, "4")
        XCTAssertEqual(calc.model.x, 50)
        XCTAssertFalse(calc.model.awaitingRegisterSelection)
    }

    func testAmortizingASolvedTermAcceptsTheOriginalCount() {
        let calc = makeCalc()
        let payment = -386.656030588565
        ready(calc) { $0.tvmRegisters = [0, 0.5, 20000, payment, 0] }
        press(calc, 135)
        XCTAssertEqual(calc.model.x, 60)

        ready(calc) {
            $0.x = 60
            $0.display = "60"
            $0.tvmRegisters = [60, 0.5, 20000, payment, 0]
        }
        press(calc, 144)
        let exact = calc.model.x
        XCTAssertTrue(exact.isFinite)

        ready(calc) {
            $0.x = 60
            $0.display = "60"
            $0.tvmRegisters = [60 - Double.ulpOfOne * 8, 0.5, 20000, payment, 0]
        }
        press(calc, 144)
        XCTAssertEqual(calc.model.x, exact)
        XCTAssertNotEqual(calc.model.display, "NaN")
    }

    func testFractionalPeriodSolvesForInterest() {
        let calc = makeCalc()
        ready(calc) { $0.tvmRegisters = [0.5, 0, -100, 0, 110] }
        press(calc, 136)
        XCTAssertEqual(calc.model.x, 21, accuracy: 1e-9)
    }

    func testSimpleInterestAcceptsMinusOneHundredPercent() {
        let calc = makeCalc()
        ready(calc) { $0.tvmRegisters = [2, -100, 100, 0, 0] }
        press(calc, 159)
        XCTAssertEqual(calc.model.x, -200)
        ready(calc) { $0.tvmRegisters = [2, -50, 100, 0, 0] }
        press(calc, 159)
        XCTAssertEqual(calc.model.x, -100)
    }

    func testLargeCombinationsStayExact() {
        let calc = makeCalc()
        ready(calc) {
            $0.x = 23
            $0.y = 54
            $0.display = "23"
        }
        press(calc, 71)
        XCTAssertEqual(calc.model.x, 1_085_929_983_159_840)
        ready(calc) {
            $0.x = 24
            $0.y = 55
            $0.display = "24"
        }
        press(calc, 71)
        XCTAssertEqual(calc.model.x, 2_488_589_544_741_300)
        ready(calc) {
            $0.x = 3
            $0.y = 10
            $0.display = "3"
        }
        press(calc, 71)
        XCTAssertEqual(calc.model.x, 120)
    }

    func testStoreAndAppendReplaceTheNextDigit() {
        let calc = makeCalc()
        ready(calc) {
            $0.x = 8
            $0.y = 1
            $0.display = "8"
        }
        press(calc, RPNCalculator.numberedStoreKey)
        type(calc, "0")
        XCTAssertEqual(calc.model.numberedRegisters[0], 8)
        XCTAssertFalse(calc.model.lift)
        type(calc, "1")
        XCTAssertEqual(calc.model.x, 1)
        XCTAssertEqual(calc.model.y, 1)

        ready(calc) {
            $0.x = 8
            $0.y = 1
            $0.display = "8"
        }
        press(calc, 130)
        XCTAssertEqual(calc.model.tvmRegisters[0], 8)
        XCTAssertFalse(calc.model.lift)
        type(calc, "1")
        XCTAssertEqual(calc.model.y, 1)

        ready(calc) {
            $0.x = 4
            $0.y = 1
            $0.display = "4"
        }
        press(calc, 150)
        XCTAssertEqual(calc.model.cashFlows, [4])
        XCTAssertFalse(calc.model.lift)
        type(calc, "1")
        XCTAssertEqual(calc.model.y, 1)
    }

    func testUndoRestoresLiftAfterFinancialStoreAndCashFlowAppend() {
        let calc = makeCalc()
        ready(calc) {
            $0.x = 4
            $0.y = 1
            $0.display = "4"
        }
        press(calc, 130)
        XCTAssertTrue(calc.undo())
        XCTAssertTrue(calc.model.lift)
        XCTAssertEqual(calc.model.tvmRegisters[0], 0)
        type(calc, "1")
        XCTAssertEqual(calc.model.y, 4)

        ready(calc) {
            $0.x = 4
            $0.y = 1
            $0.display = "4"
            $0.cashFlows = []
        }
        press(calc, 150)
        XCTAssertTrue(calc.undo())
        XCTAssertTrue(calc.model.lift)
        XCTAssertEqual(calc.model.cashFlows, [])
        type(calc, "1")
        XCTAssertEqual(calc.model.y, 4)
    }

    func testFixAndBeginModeRoundTrip() throws {
        let calc = makeCalc()
        ready(calc) { $0.tvmBegins = true }
        press(calc, 76)
        XCTAssertTrue(calc.model.awaitingFixDigit)
        let saved = try JSONEncoder().encode(calc.model)
        let loaded = try JSONDecoder().decode(RPNCalculator.Model.self, from: saved)
        calc.restore(loaded)
        XCTAssertTrue(calc.model.awaitingFixDigit)
        XCTAssertTrue(calc.model.tvmBegins)
    }

    func testUpsideDownCalculatorWordsMatchTheReadout() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "calculator-words", withExtension: "json", subdirectory: "Fixtures"))
        let cases = try JSONDecoder().decode([[String?]].self, from: Data(contentsOf: url))
        for entry in cases {
            let readout = try XCTUnwrap(entry[0])
            XCTAssertEqual(CalculatorWords.spelled(by: readout), entry[1], readout)
        }
    }

    func testNumberedStoreAndRecallIgnoreNonDigits() {
        for store in [true, false] {
            let calc = RPNCalculator()
            var saved = calc.model
            saved.display = "4"
            saved.y = 3
            saved.numberedRegisters[2] = 7
            calc.restore(saved)
            press(calc, store ? RPNCalculator.numberedStoreKey : RPNCalculator.numberedRecallKey)
            let waiting = calc.model
            for key in [5, 4, 9, 14, 17, 270] { press(calc, key) }
            calc.pressConversion(.init(label: "test", scale: 2))
            XCTAssertEqual(calc.model, waiting)
            press(calc, 12)
            XCTAssertFalse(calc.model.awaitingRegisterSelection)
            XCTAssertEqual(store ? calc.model.numberedRegisters[2] : calc.model.x, store ? 4 : 7)
        }
    }
}
