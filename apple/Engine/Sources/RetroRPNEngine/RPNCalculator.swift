import Combine
import Foundation

/// Four-level RPN calculator ported from the Android Wear activity.
///
/// Key codes are `column + row * 5`, the same numbering the Wear app records
/// into its programs. The square legend layout is the one drawn on the watch,
/// so program A lives on divide and `1/x` lives on 6.
public final class RPNCalculator: ObservableObject {
    public enum AngleUnit: String, CaseIterable {
        case radians = "Radians"
        case degrees = "Degrees"

        fileprivate var radiansPerUnit: Double {
            switch self {
            case .radians: 1
            case .degrees: .pi / 180
            }
        }
    }

    public var angleUnit: AngleUnit = .radians
    public static let exponentKey = 20
    static let advancedValueKeys = 21...37
    public static let advancedFunctionKeys = 41...97
    public static let fixKey = 76
    public static let autoFormatKey = 77
    public static let numberedStoreKey = 78
    public static let numberedRecallKey = 79
    public static let conversionKeys = 80...97
    public static let assignableFunctionKeys = 110...114
    public static let emptyAssignmentKey = 115
    private static let tvmKeys = 130...142
    private static let additionalFunctionKeys = 143...172
    public static let customConversionBase = 1000

    public struct Conversion: Codable, Equatable {
        public let label: String
        public let scale: Double
        public let offset: Double
        public let keepsInput: Bool

        public init(label: String, scale: Double, offset: Double = 0, keepsInput: Bool = false) {
            self.label = label
            self.scale = scale
            self.offset = offset
            self.keepsInput = keepsInput
        }
    }

    public func pressConversion(_ conversion: Conversion, preservingStackView: Bool = false) {
        guard !state.awaitingFixDigit, !state.awaitingNumberedRegister, conversion.scale.isFinite, conversion.offset.isFinite else { return }
        let index: Int
        if let existing = state.customConversions.firstIndex(of: conversion) {
            index = existing
        } else {
            index = state.customConversions.count
            state.customConversions.append(conversion)
        }
        let code = Self.customConversionBase + index
        press(row: code / 5, column: code % 5, preservingStackView: preservingStackView)
    }
    public static let inverseHyperbolicKeys = 58...60
    public static let percentChangeKey = 67
    public static let gammaKey = 68

    enum NumberedMemoryAction: String, Codable { case store, recall, tvmRecall }

    public struct Statistics: Codable, Equatable {
        public fileprivate(set) var count = 0
        public fileprivate(set) var sumX = 0.0
        public fileprivate(set) var sumXX = 0.0
        public fileprivate(set) var sumY = 0.0
        public fileprivate(set) var sumYY = 0.0
        public fileprivate(set) var sumXY = 0.0
        fileprivate var meanX = 0.0
        fileprivate var meanY = 0.0
        fileprivate var spreadX = 0.0
        fileprivate var spreadY = 0.0
        fileprivate var cross = 0.0

        public var registers: [Double] {
            [Double(count), sumX, sumXX, sumY, sumYY, sumXY]
        }

        fileprivate mutating func accumulate(x: Double, y: Double, direction: Int) -> Bool {
            guard x.isFinite, y.isFinite, count + direction >= 0 else { return false }
            if count + direction == 0 {
                self = Statistics()
                return true
            }
            count += direction
            let weight = Double(direction)
            sumX += weight * x
            sumXX += weight * x * x
            sumY += weight * y
            sumYY += weight * y * y
            sumXY += weight * x * y
            // Track centered sums too, so small deviations survive large offsets.
            let dx = x - meanX, dy = y - meanY
            meanX += weight * dx / Double(count)
            meanY += weight * dy / Double(count)
            spreadX += weight * dx * (x - meanX)
            spreadY += weight * dy * (y - meanY)
            cross += weight * dx * (y - meanY)
            if count == 1 {
                spreadX = 0
                spreadY = 0
                cross = 0
            }
            return true
        }
    }

    public struct Model: Equatable, Codable {
        public var x: Double = 0
        public var y: Double = 0
        public var z: Double = 0
        public var t: Double = 0
        public var lastX: Double = 0
        public var display: String = "0"
        public var fixedDecimals: Int?
        public fileprivate(set) var awaitingFixDigit = false
        public var editing: Bool = true
        var hasTypedMantissa = false
        public var fMode: Bool = false
        public var gMode: Bool = false
        public var recMode: Bool = false
        public var fullscreen: Bool = false
        public var stored: Double = 0
        public var programs: [[Int]] = Array(repeating: [], count: 26)
        public var customConversions: [Conversion] = []
        public var statistics = Statistics()
        public var numberedRegisters: [Double] = Array(repeating: 0, count: 10)
        var numberedMemoryAction: NumberedMemoryAction?
        public var awaitingRegisterSelection: Bool { numberedMemoryAction != nil }
        public var selectingTVMRegister: Bool { numberedMemoryAction == .tvmRecall }
        fileprivate var awaitingNumberedRegister: Bool { numberedMemoryAction == .store || numberedMemoryAction == .recall }
        public var tvmRegisters = Array(repeating: 0.0, count: 5)
        public var tvmBegins = false
        public var cashFlows: [Double] = []
        /// The next number raises the stack. ENTER, clear X, and store turn this
        /// off, so that number replaces X. X and Y already hold their values.
        public var lift: Bool = true
        public var progNum: Int = 0

        public init() {}

        private enum CodingKeys: String, CodingKey {
            case x, y, z, t, lastX, display, editing, fMode, gMode, recMode, fullscreen
            case numberedRegisters, numberedMemoryAction, customConversions, statistics, tvmBegins, tvmRegisters, cashFlows
            case stored, programs, progNum, lift, hasTypedMantissa, fixedDecimals, awaitingFixDigit
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            x = try container.decode(Double.self, forKey: .x)
            y = try container.decode(Double.self, forKey: .y)
            z = try container.decode(Double.self, forKey: .z)
            t = try container.decode(Double.self, forKey: .t)
            lastX = try container.decodeIfPresent(Double.self, forKey: .lastX) ?? 0
            display = try container.decode(String.self, forKey: .display)
            fixedDecimals = try container.decodeIfPresent(Int.self, forKey: .fixedDecimals)
            awaitingFixDigit = try container.decodeIfPresent(Bool.self, forKey: .awaitingFixDigit) ?? false
            editing = try container.decode(Bool.self, forKey: .editing)
            hasTypedMantissa = try container.decodeIfPresent(Bool.self, forKey: .hasTypedMantissa) ?? (display != "0")
            fMode = try container.decode(Bool.self, forKey: .fMode)
            gMode = try container.decode(Bool.self, forKey: .gMode)
            recMode = try container.decode(Bool.self, forKey: .recMode)
            fullscreen = try container.decode(Bool.self, forKey: .fullscreen)
            stored = try container.decode(Double.self, forKey: .stored)
            programs = try container.decode([[Int]].self, forKey: .programs)
            programs = Array(programs.prefix(26)) + Array(repeating: [], count: max(0, 26 - programs.count))
            progNum = try container.decode(Int.self, forKey: .progNum)
            if !programs.indices.contains(progNum) { progNum = 0 }
            customConversions = try container.decodeIfPresent([Conversion].self, forKey: .customConversions) ?? []
            statistics = try container.decodeIfPresent(Statistics.self, forKey: .statistics) ?? Statistics()
            let registers = try container.decodeIfPresent([Double].self, forKey: .numberedRegisters)
            if let registers, registers.count == 10 { numberedRegisters = registers }
            cashFlows = try container.decodeIfPresent([Double].self, forKey: .cashFlows) ?? []
            let savedTiming = try container.decodeIfPresent(Bool.self, forKey: .tvmBegins)
            tvmBegins = savedTiming ?? false
            let financial = try container.decodeIfPresent([Double].self, forKey: .tvmRegisters)
            if let financial, financial.count == 5 {
                tvmRegisters = financial
            } else if financial == nil && savedTiming != nil {
                tvmRegisters = Array(numberedRegisters.prefix(5))
            }
            numberedMemoryAction = try container.decodeIfPresent(NumberedMemoryAction.self, forKey: .numberedMemoryAction)
            lift = try container.decodeIfPresent(Bool.self, forKey: .lift) ?? true
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(x, forKey: .x)
            try container.encode(y, forKey: .y)
            try container.encode(z, forKey: .z)
            try container.encode(t, forKey: .t)
            try container.encode(lastX, forKey: .lastX)
            try container.encode(display, forKey: .display)
            try container.encodeIfPresent(fixedDecimals, forKey: .fixedDecimals)
            try container.encode(awaitingFixDigit, forKey: .awaitingFixDigit)
            try container.encode(editing, forKey: .editing)
            try container.encode(hasTypedMantissa, forKey: .hasTypedMantissa)
            try container.encode(fMode, forKey: .fMode)
            try container.encode(gMode, forKey: .gMode)
            try container.encode(recMode, forKey: .recMode)
            try container.encode(fullscreen, forKey: .fullscreen)
            try container.encode(stored, forKey: .stored)
            try container.encode(programs, forKey: .programs)
            try container.encode(progNum, forKey: .progNum)
            try container.encode(customConversions, forKey: .customConversions)
            try container.encode(numberedRegisters, forKey: .numberedRegisters)
            try container.encode(tvmBegins, forKey: .tvmBegins)
            try container.encode(tvmRegisters, forKey: .tvmRegisters)
            try container.encode(cashFlows, forKey: .cashFlows)
            try container.encode(statistics, forKey: .statistics)
            try container.encodeIfPresent(numberedMemoryAction, forKey: .numberedMemoryAction)
            try container.encode(lift, forKey: .lift)
        }
    }

    @Published public private(set) var model: Model
    /// Replaces `Math.random` so tests can pin the value.
    public var randomSource: () -> Double = { Double.random(in: 0..<1) }
    private var suppliedRandom: [Double] = []

    private func nextRandom() -> Double {
        if !suppliedRandom.isEmpty { return suppliedRandom.removeFirst() }
        return randomSource()
    }

    private var state: Model
    private var suppressPublish = false
    private var playDepth = 0
    private var past: [Model] = []
    private var future: [Model] = []
    /// Key code for each snapshot in `past` and `future`, so undo can show that key.
    private var pastKeys: [Int] = []
    private var futureKeys: [Int] = []
    private let tapeLimit = 400
    /// What this macro held before the current recording started. Playing it
    /// while recording splices that in, so a macro can be rebuilt around its old steps.
    private var previousRecording: [Int] = []
    /// The key undone or redone by the latest crown step. Nil when that step was not a key.
    public private(set) var replayedKey: Int?
    /// G then F arms the next program letter to run that many times. Tests can turn yielding off.
    public var yieldsRepeats = true
    private var repeatArmed = false
    private var exponentPreview: Model?
    private struct HoldCheckpoint {
        let state: Model
        let past: [Model]
        let future: [Model]
        let pastKeys: [Int]
        let futureKeys: [Int]
        let previousRecording: [Int]
        let replayedKey: Int?
        let repeatArmed: Bool
    }
    private var holdCheckpoint: HoldCheckpoint?
    public var hasHoldCheckpoint: Bool { holdCheckpoint != nil }
    private var repeatGeneration = 0
    private var repeatingProgram = false

    public init() {
        let initial = Model()
        model = initial
        state = initial
    }

    public func press(row: Int, column: Int, preservingStackView: Bool = false) {
        finishExponentPreview()
        if row >= 0 { cancelRepeat() }
        applyKey(row: row, column: column, preservingStackView: preservingStackView)
    }

    public func pushStopwatchResult(_ seconds: Double) {
        finishExponentPreview()
        cancelRepeat()
        let before = state
        finishEntry()
        push()
        setResult(seconds)
        // Stopwatch input has no physical key to replay on the keypad.
        recordHistory(from: before, code: -1)
        model = state
    }

    public func beginHoldCheckpoint() {
        guard holdCheckpoint == nil else { return }
        cancelRepeat()
        holdCheckpoint = HoldCheckpoint(state: state, past: past, future: future,
                                        pastKeys: pastKeys, futureKeys: futureKeys,
                                        previousRecording: previousRecording, replayedKey: replayedKey,
                                        repeatArmed: repeatArmed)
    }

    public func finishHoldCheckpoint(cancelled: Bool) {
        guard let checkpoint = holdCheckpoint else { return }
        holdCheckpoint = nil
        guard cancelled else { return }
        cancelRepeat()
        state = checkpoint.state
        past = checkpoint.past
        future = checkpoint.future
        pastKeys = checkpoint.pastKeys
        futureKeys = checkpoint.futureKeys
        previousRecording = checkpoint.previousRecording
        replayedKey = checkpoint.replayedKey
        repeatArmed = checkpoint.repeatArmed
        model = state
    }

    /// Show EEX while Enter is still held. Only release adds it to the undo tape.
    public func beginExponentPreview() {
        guard !state.awaitingFixDigit, !state.awaitingNumberedRegister, exponentPreview == nil else { return }
        cancelRepeat()
        exponentPreview = state
        applyKey(row: Self.exponentKey / 5, column: Self.exponentKey % 5, tracksHistory: false)
    }

    public func finishExponentPreview(cancelled: Bool = false) {
        guard let before = exponentPreview else { return }
        exponentPreview = nil
        if cancelled {
            state = before
            model = state
        } else {
            recordHistory(from: before, code: Self.exponentKey)
        }
    }

    private func applyKey(row: Int, column: Int, tracksHistory: Bool = true, preservingStackView: Bool = false) {
        let publish = !suppressPublish
        // Opening the stack is not a key. A running macro keeps going so the
        // stack can be watched. A real key, even one that only closes the
        // stack, still stops it.
        // A display tap opens the stack even while a macro is mid-play.
        // Keys of that macro must still run, so only a real key closes it.
        let stackGesture = row < 0 || (!preservingStackView && playDepth == 0 && state.fullscreen)
        let requested = column + row * 5
        if state.awaitingFixDigit && !stackGesture && Self.fixChoiceLabel(for: requested) == nil { return }
        if state.awaitingNumberedRegister && !stackGesture && Self.registerChoiceLabel(for: requested) == nil { return }
        let armed = repeatArmed || (playDepth == 0 && state.fMode && state.gMode)
        repeatArmed = false
        let before = state
        let code: Int
        if (300...325).contains(requested) && armed && state.fMode && state.gMode {
            code = requested + 60
        } else if requested == Self.exponentKey && (state.fMode || state.gMode) {
            code = 14
        } else if requested == 5 && state.gMode && !state.fMode && playDepth == 0
                    && !stackGesture {
            // Record square root explicitly so old G × macros keep their original meaning.
            code = Self.advancedFunctionKeys.lowerBound + 4
        } else {
            code = requested
        }
        // A macro played while recording is stored as the call. Its own keys
        // run with playDepth > 0 and must not be copied into the new macro.
        // Opening the stack is not a key, so it must not be stored either.
        if state.recMode && playDepth == 0 && row >= 0 && !(600...626).contains(code) {
            state.programs[state.progNum].append(code)
        }
        let takesArgument = !stackGesture && (consumeFixArgument(code) || consumeNumberedMemoryArgument(code))
        if stackGesture {
            state.fullscreen.toggle()
        } else if takesArgument {
            // A digit used as an argument is not entered into X.
        } else if code >= Self.customConversionBase {
            let index = code - Self.customConversionBase
            if state.customConversions.indices.contains(index) {
                finishEntry()
                clearAdvancedShifts()
                let conversion = state.customConversions[index]
                let value = state.x * conversion.scale + conversion.offset
                if conversion.keepsInput { push() }
                unOp(value)
            }
        } else if Self.catalogConstants.indices.contains(code - 500) {
            clearAdvancedShifts()
            constant(Self.catalogConstants[code - 500])
        } else if (200...218).contains(code) {
            clearAdvancedShifts()
            fShift(code - 200)
        } else if (220...238).contains(code) {
            clearAdvancedShifts()
            gShift(code - 220)
        } else if (250...270).contains(code) {
            clearAdvancedShifts()
            primary(code - 250)
        } else if (300...325).contains(code) {
            clearAdvancedShifts()
            playRecording(code - 300)
        } else if (600...625).contains(code) {
            clearAdvancedShifts()
            if !state.recMode { startRecording(code - 600) }
        } else if code == 626 {
            clearAdvancedShifts()
            if state.recMode {
                while let last = state.programs[state.progNum].last, last == 4 || last == 9 {
                    state.programs[state.progNum].removeLast()
                }
                stopRecording(trim: 0)
            }
        } else if (330...355).contains(code) {
            clearAdvancedShifts()
            if state.recMode { stopRecording() }
            else { startRecording(code - 330) }
        } else if (360...385).contains(code) {
            clearAdvancedShifts()
            repeatProgram(code - 360)
        } else if Self.additionalFunctionKeys.contains(code) {
            finishEntry()
            clearAdvancedShifts()
            additionalFunction(code)
        } else if Self.tvmKeys.contains(code) {
            finishEntry()
            clearAdvancedShifts()
            applyTVM(code - Self.tvmKeys.lowerBound)
        } else if code == Self.emptyAssignmentKey {
            clearAdvancedShifts()
        } else if Self.advancedFunctionKeys.contains(code) || Self.assignableFunctionKeys.contains(code) || (116...126).contains(code) {
            finishEntry()
            clearAdvancedShifts()
            advancedFunction(code - Self.advancedFunctionKeys.lowerBound)
        } else if Self.advancedValueKeys.contains(code) {
            finishEntry()
            push()
            state.x = Double(code - Self.advancedValueKeys.lowerBound + 1)
            state.lift = true
            clearAdvancedShifts()
            updateDisplay()
        } else if state.fMode && state.gMode {
            if armed { fChord(code) }
            else { gChord(code) }
        } else if state.fMode {
            let keep = code == 9 && !state.recMode && playDepth > 0
            state.fMode = false
            if armed && (0...3).contains(code) {
                repeatProgram(code)
            } else {
                fShift(code)
            }
            if keep { state.fMode = true }
        } else if state.gMode {
            let keep = code == 4
            state.gMode = false
            gShift(code)
            if keep { state.gMode = true }
        } else {
            primary(code)
        }
        if publish {
            if state.display == "NaN" {
                state.x = 0
            }
            if tracksHistory { recordHistory(from: before, code: code) }
            model = state
        } else if row < 0 {
            model = state
        }
    }

    private func recordHistory(from before: Model, code: Int) {
        // Showing or hiding the stack does not change the calculation.
        guard before != state, !isStackToggle(from: before, to: state) else { return }
        past.append(before)
        pastKeys.append(code)
        if past.count > tapeLimit {
            past.removeFirst()
            pastKeys.removeFirst()
        }
        future.removeAll()
        futureKeys.removeAll()
    }

    private func cancelRepeat() {
        repeatingProgram = false
        repeatGeneration += 1
        while let frame = playFrames.popLast() {
            if frame.insertingPrevious {
                state.recMode = frame.wasRecording
            }
            suppressPublish = frame.wasSuppressed
            playDepth = max(0, playDepth - 1)
        }
        suspendPlayback = false
    }

    public var undoPreview: Model? { past.last }
    public var redoPreview: Model? { future.last }

    /// One user keystroke back. Playing a program is a single step.
    /// The stack view stays as the user currently has it.
    @discardableResult
    public func undo() -> Bool {
        finishExponentPreview()
        cancelRepeat()
        guard let previous = past.popLast() else { return false }
        let key = pastKeys.popLast()
        future.append(state)
        if let key { futureKeys.append(key) }
        let viewingStack = state.fullscreen
        state = previous
        state.fullscreen = viewingStack
        model = state
        replayedKey = key
        return true
    }

    /// Puts back the keystroke most recently undone.
    @discardableResult
    public func redo() -> Bool {
        finishExponentPreview()
        cancelRepeat()
        guard let next = future.popLast() else { return false }
        let key = futureKeys.popLast()
        past.append(state)
        if let key { pastKeys.append(key) }
        let viewingStack = state.fullscreen
        state = next
        state.fullscreen = viewingStack
        model = state
        replayedKey = key
        return true
    }

    /// True when the press only opened or closed the stack view.
    private func isStackToggle(from before: Model, to after: Model) -> Bool {
        var previous = before
        var current = after
        previous.fullscreen = false
        current.fullscreen = false
        return previous == current
    }

    public func pressDisplay() {
        press(row: -1, column: 0)
    }

    public func resetToFactoryDefaults() {
        cancelRepeat()
        repeatArmed = false
        angleUnit = .radians
        restore(Model())
    }

    public var isExecutingProgram: Bool { playDepth > 0 || repeatingProgram }

    public func applySyncedPrograms(_ programs: [[Int]]) {
        state.programs = programs
        for index in past.indices { past[index].programs = programs }
        for index in future.indices { future[index].programs = programs }
        model.programs = programs
    }

    public func restore(_ snapshot: Model) {
        holdCheckpoint = nil
        exponentPreview = nil
        state = snapshot
        // An error shows NaN while X stays 0. Parsing the caption would make the next operation NaN.
        state.x = state.display == "NaN" ? 0 : parse(state.display)
        past.removeAll()
        future.removeAll()
        pastKeys.removeAll()
        futureKeys.removeAll()
        previousRecording = []
        replayedKey = nil
        model = state
    }

    /// Applies a reconciled calculation as one undoable operation.
    /// The active recording travels with the chosen calculation. Completed
    /// programs in the other slots stay where setup sync put them.
    public func applySyncedCalculation(_ snapshot: Model) {
        finishExponentPreview()
        cancelRepeat()
        let before = state
        state = snapshot
        state.fullscreen = before.fullscreen
        var programs = before.programs
        if before.recMode, programs.indices.contains(before.progNum) {
            programs[before.progNum] = previousRecording
        }
        if snapshot.recMode, snapshot.programs.indices.contains(snapshot.progNum) {
            while programs.count <= snapshot.progNum { programs.append([]) }
            previousRecording = programs[snapshot.progNum]
            programs[snapshot.progNum] = snapshot.programs[snapshot.progNum]
            state.progNum = snapshot.progNum
            state.recMode = true
        } else {
            state.recMode = false
            state.progNum = before.progNum
        }
        state.programs = programs
        recordHistory(from: before, code: -1)
        model = state
    }

    /// Uses the phone's draws for one key, then restores the previous source.
    public func supplyRandom(_ draws: [Double], during operation: () -> Void) {
        let saved = suppliedRandom
        suppliedRandom = draws
        defer { suppliedRandom = saved }
        operation()
    }

    public func readout(for register: Int) -> LCDReadout {
        readout(for: register, model: model)
    }

    public func readout(for register: Int, model: Model) -> LCDReadout {
        let value: Double
        switch register {
        case 1: value = model.y
        case 2: value = model.z
        case 3: value = model.t
        case 4: value = model.stored
        default:
            if model.editing || model.display == "NaN" {
                return LCDRenderer.render(value: model.x, text: model.display)
            }
            value = model.x
        }
        if (1...4).contains(register) { return registerReadout(value, model: model) }
        if let fixed = DoubleFormat.fixedValue(value, decimals: model.fixedDecimals) {
            return LCDRenderer.render(value: value, text: fixed, allowScientificFallback: false)
        }
        return LCDRenderer.render(value: value, text: model.display)
    }

    public func registerReadout(_ value: Double) -> LCDReadout {
        registerReadout(value, model: model)
    }

    private func registerReadout(_ value: Double, model: Model) -> LCDReadout {
        let fixed = DoubleFormat.fixedValue(value, decimals: model.fixedDecimals)
        return LCDRenderer.render(value: value, text: fixed ?? DoubleFormat.displayValue(value),
                                  allowScientificFallback: fixed == nil)
    }

    public func resetKeypadShifts() {
        repeatArmed = false
        clearAdvancedShifts()
        model = state
    }

    private func clearAdvancedShifts() {
        state.fMode = false
        state.gMode = false
    }

    private func advancedFunction(_ index: Int) {
        let x = state.x
        switch index {
        case 0: unOp(sinh(x))
        case 1: unOp(cosh(x))
        case 2: unOp(tanh(x))
        case 3:
            if x.isNaN || x < 0 || x.rounded(.towardZero) != x { unOp(.nan) }
            else if x > 170 { unOp(.infinity) }
            else { unOp((0..<Int(x)).reduce(1.0) { $0 * Double($1 + 1) }) }
        case 4: unOp(sqrt(x))
        case 5: unOp(abs(x))
        case 6: unOp(log2(x))
        case 7: unOp(x.rounded())
        case 8: unOp(x - x.rounded(.towardZero))
        case 9: unOp(x * (180 / Double.pi))
        case 10: unOp(x * (Double.pi / 180))
        case 11:
            // Use the divisor's sign for a nonzero remainder.
            let remainder = state.y.truncatingRemainder(dividingBy: x)
            binOp(x.isFinite && remainder != 0 && remainder.sign != x.sign ? remainder + x : remainder)
        case 12: unOp(log1p(x))
        case 13: unOp(x * x)
        case 14: unOp(expm1(x))
        case 15: unOp(x.isNaN || x == 0 ? x : x < 0 ? -1 : 1)
        case 16: unOp(1 / x)
        case 17: unOp(asinh(x))
        case 18: unOp(acosh(x))
        case 19: unOp(atanh(x))
        case 20:
            pop()
            setResult(state.x)
        case 21: constant((1 + sqrt(5)) / 2)
        case 22:
            state.y = 0
            state.z = 0
            state.t = 0
            state.statistics = Statistics()
            setResult(0)
            state.lift = false
        case 23:
            let validBase = x.isFinite && x > 0 && x != 1
            binOp(validBase && state.y > 0 ? log(state.y) / log(x) : .nan)
        case 24: unOp(state.y * (x / 100))
        case 25: constant(state.lastX)
        case 26: unOp((x - state.y) / state.y * 100)
        case 27:
            unOp(x <= 0 && x.rounded(.towardZero) == x ? .nan : tgamma(x))
        case 28, 29:
            binOp(commonDivisorOrMultiple(state.y, x, multiple: index == 29))
        case 30: binOp(combinations(state.y, x))
        case 31:
            if x == 0 { binOp(.nan) }
            else if state.y < 0 && abs(x.truncatingRemainder(dividingBy: 2)) == 1 {
                binOp(-pow(-state.y, 1 / x))
            } else { binOp(pow(state.y, 1 / x)) }
        case 32:
            let y = state.y
            state.y = trigOutput(atan2(y, x))
            unOp(hypot(x, y))
        case 33:
            let angle = state.y * angleUnit.radiansPerUnit
            state.y = x * sin(angle)
            unOp(x * cos(angle))
        case 34:
            if x == -1 { state.fixedDecimals = nil }
            else if let places = Int(exactly: x), (0...6).contains(places) {
                state.fixedDecimals = places
            }
        case 35:
            state.awaitingFixDigit = true
        case 36:
            state.fixedDecimals = nil
        case 37: state.numberedMemoryAction = .store
        case 38: state.numberedMemoryAction = .recall
        case 39: unOp(x * 1.8 + 32)
        case 40: unOp((x - 32) / 1.8)
        case 41: unOp(x * 0.3048)
        case 42: unOp(x / 0.3048)
        case 43: unOp(x * 2.54)
        case 44: unOp(x / 2.54)
        case 45: unOp(x * 1.609344)
        case 46: unOp(x / 1.609344)
        case 47: binOp(state.y * (x / 100))
        case 48: binOp(state.y * (1 + x / 100))
        case 49: unOp(x * 0.45359237)
        case 50: unOp(x / 0.45359237)
        case 51, 53: binOp(x.isFinite && x > 0 ? state.y * x : .nan)
        case 52, 54: binOp(x.isFinite && x > 0 ? state.y / x : .nan)
        case 55: unOp(x * 236.5882365)
        case 56: unOp(x / 236.5882365)
        case 69: binOp(pow(state.y, x))
        case 70: unOp(cbrt(x))
        case 71: unOp(x * x * x)
        case 72: unOp(exp2(x))
        case 73:
            push()
            (state.y, state.z) = (state.z, state.y)
            setResult(x)
        case 75: unOp(x * (10.0 / 9))
        case 76: unOp(x * (9.0 / 10))
        case 77: unOp(x * (200 / Double.pi))
        case 78: unOp(x * (Double.pi / 200))
        case 79, 80:
            var stats = state.statistics
            if stats.accumulate(x: x, y: state.y, direction: index == 79 ? 1 : -1),
               stats.registers.allSatisfy(\.isFinite),
               [stats.meanX, stats.meanY, stats.spreadX, stats.spreadY, stats.cross].allSatisfy(\.isFinite) {
                state.statistics = stats
                unOp(Double(stats.count))
            } else {
                unOp(.nan)
            }
        case 81:
            let stats = state.statistics
            if stats.count == 0 { unOp(.nan) }
            else { statisticsResult(x: stats.meanX, y: stats.meanY) }
        case 82:
            let stats = state.statistics
            if stats.count < 2 { unOp(.nan) }
            else {
                let degrees = Double(stats.count - 1)
                statisticsResult(x: sqrt(max(0, stats.spreadX) / degrees),
                                 y: sqrt(max(0, stats.spreadY) / degrees))
            }
        case 83:
            state.statistics = Statistics()
        case 84:
            let stats = state.statistics
            guard stats.count >= 2, stats.spreadX > 0, stats.spreadY > 0 else { unOp(.nan); return }
            unOp(min(1, max(-1, stats.cross / sqrt(stats.spreadX) / sqrt(stats.spreadY))))
        case 85:
            let stats = state.statistics
            guard stats.count >= 2, stats.spreadX > 0 else { unOp(.nan); return }
            let slope = stats.cross / stats.spreadX
            statisticsResult(x: stats.meanY - slope * stats.meanX, y: slope)
        default: break
        }
    }

    private func statisticsResult(x: Double, y: Double) {
        state.lastX = state.x
        push()
        push()
        state.y = y
        setResult(x)
    }

    private func additionalFunction(_ code: Int) {
        let x = state.x, y = state.y
        switch code {
        case 143: unOp(y == 0 ? .nan : x / y * 100)
        case 144:
            guard let (balance, principal, interest) = FinancialMath.amortize(
                registers: state.tvmRegisters, payments: x, begins: state.tvmBegins
            ) else { unOp(.nan); return }
            state.lastX = x
            push()
            push()
            state.y = principal
            state.z = interest
            setResult(balance)
        case 145...147:
            guard let (expense, remaining) = FinancialMath.depreciation(
                method: code - 145, cost: state.t, salvage: state.z, life: y, year: x,
                factor: state.tvmRegisters[1]
            ) else { unOp(.nan); return }
            state.lastX = x
            state.y = remaining
            state.z = state.t
            setResult(expense)
        case 148: binOp(FinancialMath.dateAdd(y, x))
        case 149: binOp(FinancialMath.dateDifference(y, x))
        case 150:
            guard x.isFinite, state.cashFlows.count < FinancialMath.cashFlowLimit else { unOp(.nan); return }
            state.cashFlows.append(x)
            state.lift = false
        case 151:
            guard let index = Int(exactly: x), state.cashFlows.indices.contains(index) else { unOp(.nan); return }
            unOp(state.cashFlows[index])
        case 152: state.cashFlows.removeAll()
        case 153: constant(Double(state.cashFlows.count))
        case 154: constant(state.cashFlows.popLast() ?? .nan)
        case 155: unOp(FinancialMath.npv(state.cashFlows, percent: x))
        case 156: constant(FinancialMath.irr(state.cashFlows))
        case 157, 158:
            let registers = state.tvmRegisters
            guard let bond = FinancialMath.Bond(settlement: y, maturity: x, annualCoupon: registers[3]) else {
                unOp(.nan); return
            }
            if code == 157 {
                let price = bond.cleanPrice(rate: registers[1] / 200)
                guard price.isFinite else { unOp(.nan); return }
                state.lastX = x
                state.y = bond.accrued
                setResult(price)
            } else {
                binOp(bond.yield(price: registers[2]))
            }
        case 159:
            let n = state.tvmRegisters[0], rate = state.tvmRegisters[1] / 100
            let interest = state.tvmRegisters[2] * rate * n
            constant(n >= 0 && interest.isFinite ? interest : .nan)
        case 160:
            let stats = state.statistics
            constant(stats.sumX == 0 ? .nan : stats.sumXY / stats.sumX)
        case 161:
            guard x.isFinite, y.isFinite, x >= 0, y >= x,
                  x.rounded(.towardZero) == x, y.rounded(.towardZero) == y else { binOp(.nan); return }
            guard x < 171 else { binOp(.infinity); return }
            binOp((0..<Int(x)).reduce(1) { $0 * (y - Double($1)) })
        case 162, 163: unOp(Self.sexagesimal(x, toPacked: code == 162))
        case 164:
            let stats = state.statistics
            guard stats.count >= 2, stats.spreadX > 0 else { unOp(.nan); return }
            let estimate = stats.meanY + (x - stats.meanX) * (stats.cross / stats.spreadX)
            let r = stats.spreadY > 0 ? min(1, max(-1, stats.cross / sqrt(stats.spreadX) / sqrt(stats.spreadY))) : .nan
            state.lastX = x
            push()
            state.y = r
            setResult(estimate)
        case 165: binOp(x == 0 ? .nan : (y / x).rounded(.towardZero))
        case 166: unOp(x < 0 ? .nan : sqrt(x).rounded(.down))
        case 167:
            guard y.isFinite, let count = Int(exactly: x),
                  count > 0, count <= FinancialMath.cashFlowLimit - state.cashFlows.count else { unOp(.nan); return }
            state.cashFlows.append(contentsOf: repeatElement(y, count: count))
            binOp(y)
        case 168: binOp(y.truncatingRemainder(dividingBy: x))
        case 169: state.stored += x
        case 170: state.stored -= x
        case 171: state.stored *= x
        case 172:
            if x != 0 { state.stored /= x }
        default: break
        }
    }

    private static func sexagesimal(_ value: Double, toPacked: Bool) -> Double {
        guard value.isFinite else { return .nan }
        let magnitude = abs(value), whole = magnitude.rounded(.down)
        let result: Double
        if toPacked {
            let totalSeconds = ((magnitude - whole) * 3_600 * 1e8).rounded() / 1e8
            if totalSeconds >= 3_600 { result = whole + 1 }
            else {
                let minutes = (totalSeconds / 60).rounded(.down)
                result = whole + minutes / 100 + (totalSeconds - minutes * 60) / 10_000
            }
        } else {
            let packedMinutes = (magnitude - whole) * 100
            let minutes = (packedMinutes + 1e-10).rounded(.down)
            let seconds = max(0, packedMinutes - minutes) * 100
            guard minutes < 60, seconds < 60 - 1e-8 else { return .nan }
            result = whole + minutes / 60 + seconds / 3_600
        }
        return value.sign == .minus ? -result : result
    }

    private func applyTVM(_ operation: Int) {
        switch operation {
        case 0...4:
            state.tvmRegisters[operation] = state.x
            state.lift = false
        case 5...9:
            guard let variable = TimeValueOfMoney.Variable(rawValue: operation - 5) else { return }
            let value = TimeValueOfMoney.solve(variable, registers: state.tvmRegisters, begins: state.tvmBegins)
            if let value { state.tvmRegisters[variable.rawValue] = value }
            push()
            setResult(value ?? .nan)
        case 10:
            state.tvmBegins.toggle()
            push()
            setResult(state.tvmBegins ? 1 : 0)
        case 11:
            for register in 0..<5 { state.tvmRegisters[register] = 0 }
            state.tvmBegins = false
        case 12:
            state.numberedMemoryAction = .tvmRecall
        default: break
        }
    }

    private func consumeNumberedMemoryArgument(_ code: Int) -> Bool {
        guard let action = state.numberedMemoryAction else { return false }
        if action == .tvmRecall && (code == 4 || code == 9) { return false }
        let register: Int?
        switch code {
        case 130...139 where action == .tvmRecall: register = (code - 130) % 5
        case 16: register = 0
        case 11...13: register = code - 10
        case 6...8: register = code - 2
        case 1...3: register = code + 6
        default: register = nil
        }
        guard let register else {
            state.numberedMemoryAction = nil
            return false
        }
        // Digits past FV are not TVM registers. Leave the prompt up and do not type them.
        if action == .tvmRecall && !state.tvmRegisters.indices.contains(register) { return true }
        state.numberedMemoryAction = nil

        switch action {
        case .store:
            state.numberedRegisters[register] = state.x
            state.lift = false
        case .recall:
            constant(state.numberedRegisters[register])
        case .tvmRecall:
            clearAdvancedShifts()
            constant(state.tvmRegisters[register])
        }
        return true
    }

    public static func fixChoiceLabel(for code: Int) -> String? {
        switch code {
        case 16: "0"
        case 11...13: String(code - 10)
        case 6...8: String(code - 2)
        case 1...3: String(code + 6)
        case 17: "ALL"
        default: nil
        }
    }

    /// Digits that finish a numbered store or recall. TVM recall uses 0–4.
    public static func registerChoiceLabel(for code: Int, tvm: Bool = false) -> String? {
        guard let label = fixChoiceLabel(for: code), label != "ALL" else { return nil }
        if tvm, let digit = Int(label), digit > 4 { return nil }
        return label
    }

    private func consumeFixArgument(_ code: Int) -> Bool {
        guard state.awaitingFixDigit, let label = Self.fixChoiceLabel(for: code) else { return false }
        state.awaitingFixDigit = false
        state.fixedDecimals = Int(label).flatMap { $0 <= 7 ? $0 : nil }
        return true
    }

    private func combinations(_ n: Double, _ r: Double) -> Double {
        guard n.isFinite, r.isFinite, n.rounded(.towardZero) == n,
              r.rounded(.towardZero) == r, r >= 0, r <= n,
              n <= Double(Int.max), r <= Double(Int.max) else { return .nan }
        let count = Int(min(r, n - r))
        if count == 0 { return 1 }
        let total = Int(n)
        var result = Decimal(1)
        for i in 1...count {
            var factor = Decimal(total - count + i)
            var multiplied = Decimal()
            guard NSDecimalMultiply(&multiplied, &result, &factor, .plain) == .noError else { return .infinity }
            var divisor = Decimal(i)
            var divided = Decimal()
            guard NSDecimalDivide(&divided, &multiplied, &divisor, .plain) == .noError else { return .infinity }
            result = divided
        }
        let value = NSDecimalNumber(decimal: result).doubleValue
        return value.isFinite ? value : .infinity
    }

    private func commonDivisorOrMultiple(_ y: Double, _ x: Double, multiple: Bool) -> Double {
        guard x.isFinite, y.isFinite, x.rounded(.towardZero) == x, y.rounded(.towardZero) == y else {
            return .nan
        }
        var a = abs(y)
        var b = abs(x)
        while b != 0 {
            (a, b) = (b, a.truncatingRemainder(dividingBy: b))
        }
        if !multiple { return a }
        return a == 0 ? 0 : (abs(y) / a) * abs(x)
    }

    private func primary(_ key: Int) {
        switch key {
        case 0:
            binOp(state.y / state.x)
        case 1:
            digit("7")
        case 2:
            digit("8")
        case 3:
            digit("9")
        case 4:
            state.fMode = true
        case 5:
            binOp(state.y * state.x)
        case 6:
            digit("4")
        case 7:
            digit("5")
        case 8:
            digit("6")
        case 9:
            state.gMode = true
        case 10:
            binOp(state.y - state.x)
        case 11:
            digit("1")
        case 12:
            digit("2")
        case 13:
            digit("3")
        case 14, 19:
            push()
            disableLift()
        case 15:
            binOp(state.y + state.x)
        case 16:
            digit("0")
        case 17:
            decimalPoint()
        case 18:
            changeSign()
        case Self.exponentKey:
            beginExponent()
        default:
            break
        }
    }

    private var trigInput: Double {
        state.x * angleUnit.radiansPerUnit
    }

    private func trigOutput(_ radians: Double) -> Double {
        radians / angleUnit.radiansPerUnit
    }

    private func fShift(_ key: Int) {
        switch key {
        case 0:
            playRecording(0)
        case 1:
            playRecording(1)
        case 2:
            playRecording(2)
        case 3:
            playRecording(3)
        case 4:
            break
        case 5:
            binOp(pow(state.y, state.x))
        case 6:
            unOp(exp(state.x))
        case 7:
            unOp(pow(10, state.x))
        case 8:
            unOp(1 / state.x)
        case 9:
            if state.recMode { stopRecording() }
            else { state.gMode = true }
        case 10:
            constant(nextRandom())
        case 11:
            unOp(sin(trigInput))
        case 12:
            unOp(cos(trigInput))
        case 13:
            unOp(tan(trigInput))
        case 14, 19:
            state.x = 0
            updateDisplay()
            disableLift()
        case 15:
            state.stored = state.x
            disableLift()
        case 16:
            constant(exp(1))
        case 17:
            let temp = state.x
            state.x = state.y
            state.y = temp
            updateDisplay()
            state.editing = false
            state.lift = true
        case 18:
            rotateDown()
            updateDisplay()
            state.editing = false
            state.lift = true
        default:
            break
        }
    }

    private func gShift(_ key: Int) {
        switch key {
        case 0:
            if state.recMode { stopRecording() }
            else { startRecording(0) }
        case 1:
            if state.recMode { stopRecording() }
            else { startRecording(1) }
        case 2:
            if state.recMode { stopRecording() }
            else { startRecording(2) }
        case 3:
            if state.recMode { stopRecording() }
            else { startRecording(3) }
        case 4:
            state.fMode = true
            repeatArmed = true
        case 5:
            binOp(pow(state.y, 1 / state.x))
        case 6:
            unOp(log(state.x))
        case 7:
            unOp(log10(state.x))
        case 8:
            unOp(truncatingToInt32(state.x))
        case 9:
            break
        case 10:
            unOp(abs(state.x))
        case 11:
            unOp(trigOutput(asin(state.x)))
        case 12:
            unOp(trigOutput(acos(state.x)))
        case 13:
            unOp(trigOutput(atan(state.x)))
        case 14, 19:
            delete()
        case 15:
            finishEntry()
            constant(state.stored)
        case 16:
            constant(Double.pi)
        case 17:
            constant(state.y)
        case 18:
            rotateUp()
            updateDisplay()
            state.editing = false
            state.lift = true
        default:
            break
        }
    }

    /// F is the active shift, and a macro key repeats the program.
    private func fChord(_ code: Int) {
        if playDepth == 0 {
            if code == 4 { state.fMode = false; return }
            if code == 9 { state.gMode = false; return }
            clearAdvancedShifts()
            if (0...3).contains(code) { repeatProgram(code) }
            return
        }
        // Preserve the behavior of stored raw keystrokes.
        if code == 9 { return }
        if code == 4 {
            state.fMode = false
            state.gMode = false
            return
        }
        state.fMode = false
        state.gMode = false
        if (0...3).contains(code) {
            repeatProgram(code)
        } else if code != 15 {
            fShift(code)
        }
    }

    /// G is the active shift, and F arms macro repeat.
    private func gChord(_ code: Int) {
        if code == 4 {
            repeatArmed = true
            return
        }
        if code == 9 {
            state.fMode = false
            state.gMode = false
            return
        }
        state.fMode = false
        state.gMode = false
        if code != 15 { gShift(code) }
    }

    private func startRecording(_ program: Int) {
        finishEntry()
        previousRecording = state.programs[program]
        state.recMode = true
        state.progNum = program
        state.programs[program] = []
    }

    private func stopRecording(trim: Int = 2) {
        state.programs[state.progNum].removeLast(min(trim, state.programs[state.progNum].count))
        state.recMode = false
    }

    /// Pops X and runs the program that many times. A later key stops whatever is left.
    /// A repeat met while another macro is playing yields too, so each inner
    /// pass can draw before the next one starts.
    private func repeatProgram(_ program: Int) {
        finishEntry()
        // Nil has no countdown and always uses the cancellable scheduler.
        let count = state.x == .infinity ? nil : repeatCount(state.x)
        pop()
        updateDisplay()
        guard count != 0 else { return }
        if let count, !yieldsRepeats {
            for _ in 0..<count {
                playRepeat(program)
            }
            return
        }
        repeatingProgram = true
        let generation = repeatGeneration
        if playDepth > 0 { suspendPlayback = true }
        scheduleRepeat { [weak self] in
            self?.stepRepeat(program, remaining: count, generation: generation)
        }
    }

    private func stepRepeat(_ program: Int, remaining: Int?, generation: Int) {
        guard generation == repeatGeneration else { return }
        guard remaining != 0 else {
            repeatingProgram = false
            resumePlayback()
            return
        }
        let framesBefore = playFrames.count
        playRepeat(program)
        if playFrames.count > framesBefore {
            playFrames[playFrames.count - 1].after = { [weak self] in
                self?.finishRepeatStep(program, remaining: remaining, generation: generation)
            }
            return
        }
        finishRepeatStep(program, remaining: remaining, generation: generation)
    }

    private func finishRepeatStep(_ program: Int, remaining: Int?, generation: Int) {
        guard generation == repeatGeneration else { return }
        if state.display == "NaN" { state.x = 0 }
        model = state
        scheduleRepeat { [weak self] in
            self?.stepRepeat(program, remaining: remaining.map { $0 - 1 }, generation: generation)
        }
    }

    /// Leave a gap so the watch can draw this step before the next one runs.
    private func scheduleRepeat(_ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(1), execute: work)
    }

    private func playRepeat(_ program: Int) {
        let wasRecording = state.recMode
        state.recMode = false
        playRecording(program)
        state.recMode = wasRecording
    }

    private func repeatCount(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        let truncated = value.rounded(.towardZero)
        guard truncated > 0 else { return 0 }
        if let exact = Int(exactly: truncated) { return exact }
        return Int.max
    }

    private struct PlayFrame {
        var keys: [Int]
        var index: Int
        var wasSuppressed: Bool
        var wasRecording: Bool
        var insertingPrevious: Bool
        var after: (() -> Void)?
    }

    private var playFrames: [PlayFrame] = []
    private var suspendPlayback = false

    private func playRecording(_ program: Int) {
        guard playDepth < 16 else { return }
        var keys = state.programs[program]
        let insertingPrevious = state.recMode && state.progNum == program
        if insertingPrevious {
            // f and this program's key were just stored. Drop that chord and
            // copy in the macro as it was before this recording. Run that
            // copy once, so the stack matches, without calling the new macro.
            var recorded = keys
            if recorded.count >= 2,
               recorded[recorded.count - 2] == 4,
               [program, 300 + program].contains(recorded[recorded.count - 1]) {
                recorded.removeLast(2)
            }
            recorded.append(contentsOf: previousRecording)
            state.programs[program] = recorded
            keys = previousRecording
        }
        playDepth += 1
        let wasSuppressed = suppressPublish
        let wasRecording = state.recMode
        suppressPublish = true
        if insertingPrevious { state.recMode = false }
        finishEntry()
        runKeys(
            keys,
            from: 0,
            wasSuppressed: wasSuppressed,
            wasRecording: wasRecording,
            insertingPrevious: insertingPrevious,
            after: nil
        )
    }

    /// Runs a macro until it ends or a nested repeat needs the screen.
    /// The rest of the keys resume after that repeat draws each pass.
    private func runKeys(
        _ keys: [Int],
        from index: Int,
        wasSuppressed: Bool,
        wasRecording: Bool,
        insertingPrevious: Bool,
        after: (() -> Void)?
    ) {
        var cursor = index
        while cursor < keys.count {
            let key = keys[cursor]
            cursor += 1
            applyKey(row: key / 5, column: key % 5)
            if suspendPlayback {
                suspendPlayback = false
                playFrames.append(PlayFrame(
                    keys: keys,
                    index: cursor,
                    wasSuppressed: wasSuppressed,
                    wasRecording: wasRecording,
                    insertingPrevious: insertingPrevious,
                    after: after
                ))
                return
            }
        }
        if insertingPrevious { state.recMode = wasRecording }
        suppressPublish = wasSuppressed
        playDepth = max(0, playDepth - 1)
        after?()
    }

    private func resumePlayback() {
        guard !playFrames.isEmpty else { return }
        let frame = playFrames.removeLast()
        runKeys(
            frame.keys,
            from: frame.index,
            wasSuppressed: frame.wasSuppressed,
            wasRecording: frame.wasRecording,
            insertingPrevious: frame.insertingPrevious,
            after: frame.after
        )
    }

    /// Operators finish the number in X. Recording and playing do the same,
    /// so a macro can assume X is already entered. ENTER inside a macro still
    /// duplicates, which is how a square is "enter, multiply."
    // The raw entry already participates in snapshots and undo. An E in an
    // editing display marks exponent entry, while results may also contain E.
    private var exponentEntry: (mantissa: String, digits: String, negative: Bool)? {
        guard state.editing, let separator = state.display.firstIndex(of: "E") else { return nil }
        let exponent = state.display[state.display.index(after: separator)...]
        let negative = exponent.first == "-"
        let digits = negative ? exponent.dropFirst() : exponent
        return (String(state.display[..<separator]), String(digits), negative)
    }

    private func beginExponent() {
        if exponentEntry != nil { finishEntry() }
        if !state.editing {
            if state.lift { push() }
            state.display = "1"
            state.editing = true
            state.lift = true
        } else if !state.hasTypedMantissa && state.display == "0" {
            state.display = "1"
        }
        state.hasTypedMantissa = true
        if state.display.last == "." { state.display.removeLast() }
        state.display += "E0"
        updateValue()
    }

    private func setExponent(_ mantissa: String, _ digits: String, negative: Bool) {
        state.display = mantissa + "E" + (negative ? "-" : "") + digits
        updateValue()
    }

    private func finishEntry() {
        if exponentEntry != nil { updateDisplay() }
        state.editing = false
    }

    /// ENTER, clear X, and store leave a finished X. The next number replaces it.
    private func disableLift() {
        finishEntry()
        state.lift = false
    }

    private func digit(_ character: Character) {
        if let entry = exponentEntry {
            let digits = String(entry.digits.drop(while: { $0 == "0" }))
            guard digits.count < 3 else { return }
            setExponent(entry.mantissa, digits + String(character), negative: entry.negative)
            return
        }
        if !state.editing {
            if state.lift { push() }
            state.display = ""
            state.editing = true
            state.lift = true
        }
        state.hasTypedMantissa = true
        if state.display == "0" { state.display = "" }
        if state.display == "-0" { state.display = "-" }
        if displayLength() < LCDReadout.cellCount {
            state.display.append(character)
            updateValue()
        }
    }

    private func decimalPoint() {
        guard exponentEntry == nil else { return }
        if !state.editing {
            if state.lift { push() }
            state.display = "0"
            state.editing = true
            state.lift = true
        }
        state.hasTypedMantissa = true
        if !state.display.contains(".") {
            state.display.append(".")
            updateValue()
        }
    }

    private func changeSign() {
        if let entry = exponentEntry {
            setExponent(entry.mantissa, entry.digits, negative: !entry.negative)
            return
        }
        guard let first = state.display.first else { return }
        if first == "-" {
            state.display = String(state.display.dropFirst())
        } else {
            state.display = "-" + state.display
        }
        updateValue()
        if !state.editing { state.lift = true }
    }

    private func delete() {
        if let entry = exponentEntry {
            let digits = entry.digits.count > 1 ? String(entry.digits.dropLast()) : "0"
            setExponent(entry.mantissa, digits, negative: entry.negative)
            return
        }
        guard state.display != "0", state.display != "-0" else { return }
        if state.display.count > 1 {
            state.display.removeLast()
        } else {
            state.display = "0"
        }
        updateValue()
    }

    private func push() {
        state.t = state.z
        state.z = state.y
        state.y = state.x
    }

    /// Drop toward X. T is copied down and also left in place.
    private func pop() {
        state.x = state.y
        state.y = state.z
        state.z = state.t
    }

    private func unOp(_ value: Double) {
        state.lastX = state.x
        setResult(value)
    }

    private func setResult(_ value: Double) {
        state.x = value
        state.editing = false
        state.lift = true
        updateDisplay()
    }

    private func binOp(_ value: Double) {
        state.lastX = state.x
        pop()
        setResult(value)
    }

    // Codes 500 onward are stable and shared with the web engine.
    private static let catalogConstants: [Double] = [
        2 * Double.pi,
        0.5772156649015329,
        149597870700,
        6.957e8,
        6.3781e6,
        9.1093837139e-31,
        1.67262192595e-27,
        1.66053906892e-27,
        1.602176634e-19,
        2.0678338484619295e-15,
        7.748091729863649e-5,
        96485.33212331001,
        299792458,
        6.02214076e23,
        6.62607015e-34,
        1.380649e-23,
        8.31446261815324
    ]

    private func constant(_ value: Double) {
        if state.editing {
            finishEntry()
            push()
        } else if state.lift {
            push()
        }
        state.x = value
        state.editing = false
        state.lift = true
        updateDisplay()
    }

    /// Toward X, the HP-35 roll down. 4, 3, 2, 1 becomes 2 in X.
    private func rotateDown() {
        let temp = state.x
        state.x = state.y
        state.y = state.z
        state.z = state.t
        state.t = temp
    }

    /// Away from X. The reverse of roll down.
    private func rotateUp() {
        let temp = state.t
        state.t = state.z
        state.z = state.y
        state.y = state.x
        state.x = temp
    }

    private func displayLength() -> Int {
        state.display.reduce(0) { count, character in
            count + (character == "." ? 0 : 1)
        }
    }

    private func updateDisplay() {
        state.display = DoubleFormat.displayValue(state.x)
    }

    private func updateValue() {
        state.x = parse(state.display)
    }

    private func parse(_ text: String) -> Double {
        switch text {
        case "", "-", ".", "-.":
            return 0
        case "NaN":
            return .nan
        case "Infinity":
            return .infinity
        case "-Infinity":
            return -.infinity
        default:
            return Double(text) ?? 0
        }
    }

    private func truncatingToInt32(_ value: Double) -> Double {
        if value.isNaN { return 0 }
        if value >= Double(Int32.max) { return Double(Int32.max) }
        if value <= Double(Int32.min) { return Double(Int32.min) }
        return Double(Int32(value))
    }
}
