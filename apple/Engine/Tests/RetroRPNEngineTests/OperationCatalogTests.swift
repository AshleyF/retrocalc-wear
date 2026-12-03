import Foundation
import XCTest
@testable import RetroRPNEngine

final class OperationCatalogTests: XCTestCase {
    private struct Operation: Decodable {
        let code: Int
        let x: Double
        let y: Double
        var z: Double?
        var t: Double?
        var lastX: Double?
        var editing: Bool?
        var stored: Double?
        var angle: String?
        var tvm: [Double]?
        var begins: Bool?
        var initialFixed: Int?
        var flows: [Double]?
        var samples: [[Double]]?
        var after: [Int]?
        var program: Int?
        var recorded: Int?
        var name: String?
        var result: Double?
        var resultY: Double?
        var resultZ: Double?
        var resultStored: Double?
        var resultCount: Int?
        var resultBank: Int?
        var resultBankValue: Double?
        var resultFlows: [Double]?
        var display: String?
        var fixed: Int?
        var timing: Bool?
        var clearedTVM: Bool?
    }

    func testSharedOperationCases() throws {
        try runFixture("operation-cases")
    }

    func testSharedEdgeCases() throws {
        try runFixture("edge-cases")
    }

    private func runFixture(_ name: String) throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        let cases = try JSONDecoder().decode([Operation].self, from: Data(contentsOf: url))
        for operation in cases {
            let calc = RPNCalculator()
            calc.randomSource = { 0.25 }
            calc.yieldsRepeats = false
            calc.angleUnit = operation.angle.flatMap(RPNCalculator.AngleUnit.init(rawValue:)) ?? .radians
            func press(_ code: Int) { calc.press(row: code / 5, column: code % 5) }

            for sample in operation.samples ?? [] {
                var input = calc.model
                input.display = String(sample[0])
                input.y = sample[1]
                calc.restore(input)
                press(120)
            }
            var input = calc.model
            input.display = NSNumber(value: operation.x).stringValue
            input.y = operation.y
            input.z = operation.z ?? 0
            input.t = operation.t ?? 0
            input.editing = operation.editing ?? false
            input.lastX = operation.lastX ?? 0
            input.stored = operation.stored ?? 0
            input.fixedDecimals = operation.initialFixed
            input.tvmRegisters = operation.tvm ?? input.tvmRegisters
            input.tvmBegins = operation.begins ?? false
            input.cashFlows = operation.flows ?? []
            if let program = operation.program { input.programs[program] = [2, 15] }
            calc.restore(input)
            press(operation.code)
            for code in operation.after ?? [] { press(code) }

            let message = operation.name ?? "Operation \(operation.code) with X=\(operation.x), Y=\(operation.y)"
            func check(_ actual: Double, _ expected: Double?) {
                guard let expected else { return }
                let tolerance = expected == 0 ? 1e-9 : abs(expected) * 1e-10
                XCTAssertEqual(actual, expected, accuracy: tolerance, message)
            }
            let result = calc.model
            if let recorded = operation.recorded {
                XCTAssertFalse(result.recMode, message)
                XCTAssertEqual(result.programs[recorded], [2], message)
            }
            check(result.x, operation.result)
            check(result.y, operation.resultY)
            check(result.z, operation.resultZ)
            check(result.stored, operation.resultStored)
            if let count = operation.resultCount { XCTAssertEqual(result.statistics.count, count, message) }
            if let bank = operation.resultBank { check(result.tvmRegisters[bank], operation.resultBankValue) }
            if let flows = operation.resultFlows { XCTAssertEqual(result.cashFlows, flows, message) }
            if let display = operation.display { XCTAssertEqual(result.display, display, message) }
            if result.display == "NaN" { XCTAssertEqual(result.x, 0, message) }
            if result.display == "Infinity" { XCTAssertEqual(result.x, .infinity, message) }
            if result.display == "-Infinity" { XCTAssertEqual(result.x, -.infinity, message) }
            if let fixed = operation.fixed { XCTAssertEqual(result.fixedDecimals ?? -1, fixed, message) }
            if let timing = operation.timing { XCTAssertEqual(result.tvmBegins, timing, message) }
            if operation.clearedTVM == true { XCTAssertEqual(result.tvmRegisters, [0, 0, 0, 0, 0], message) }
        }
    }
}
