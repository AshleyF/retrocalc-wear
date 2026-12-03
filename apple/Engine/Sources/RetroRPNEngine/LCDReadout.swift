import Foundation

public struct LCDCell: Equatable {
    public enum Glyph: Equatable {
        case blank
        case digit(Character)
        case minus
        case letter(Character)
    }

    public var glyph: Glyph
    public var dot: Bool

    public static let empty = LCDCell(glyph: .blank, dot: false)

    public init(glyph: Glyph, dot: Bool) {
        self.glyph = glyph
        self.dot = dot
    }
}

public struct LCDReadout: Equatable {
    public static let cellCount = 8
    public var cells: [LCDCell]

    public init() {
        cells = Array(repeating: .empty, count: Self.cellCount)
    }

    /// Right-aligned text with a decimal point attached to the digit it follows.
    public var debugText: String {
        cells.map { cell in
            let symbol: String
            switch cell.glyph {
            case .blank:
                symbol = " "
            case .digit(let character), .letter(let character):
                symbol = String(character)
            case .minus:
                symbol = "-"
            }
            return symbol + (cell.dot ? "." : "")
        }.joined()
    }
}

public enum CalculatorWords {
    private static let words: Set<String> = [
        "BOOB", "BOOBS", "BOOBIES", "BOOBLESS", "BIGBOOB", "BIGBOOBS",
        "HELL", "BELL", "HELLBELL", "HELLSBELL", "HELLSBELLS",
    ]
    private static let upsideDown: [Character: Character] = [
        "0": "O", "1": "I", "2": "Z", "3": "E", "4": "H", "5": "S", "6": "G", "7": "L", "8": "B", "9": "G",
    ]

    /// The upside-down calculator word spelled by a readout, ignoring the sign and a fixed-decimal tail.
    public static func spelled(by text: String) -> String? {
        if text.contains(where: \.isLetter) { return nil }
        var digits = ""
        var sawDot = false
        for character in text {
            if character.isNumber { digits.append(character) }
            else if character == "." || character == "," { sawDot = true }
            else if character != " " && character != "-" && character != "+" { return nil }
        }
        if sawDot {
            while digits.count > 1 && digits.last == "0" { digits.removeLast() }
        }
        guard !digits.isEmpty else { return nil }
        let word = String(digits.reversed().map { upsideDown[$0] ?? "?" })
        return words.contains(word) ? word : nil
    }

    public static func spelled(by readout: LCDReadout) -> String? {
        spelled(by: readout.debugText)
    }
}

public enum LCDRenderer {
    /// Port of `renderValue` from the Wear activity. `text` is the entry string
    /// for X, or `displayValue` for the other stack registers.
    public static func render(value: Double, text: String, allowScientificFallback: Bool = true) -> LCDReadout {
        var line = LCDReadout()
        let rightmost = LCDReadout.cellCount - 1
        let message: String
        switch text {
        case "Infinity": message = "1nfin"
        case "-Infinity": message = "-1nfin"
        case "NaN": message = "error"
        default: message = ""
        }
        if !message.isEmpty {
            for (offset, character) in message.reversed().enumerated() {
                line.cells[rightmost - offset].glyph = glyph(for: character)
            }
            return line
        }

        var parts = text.split(separator: "E", omittingEmptySubsequences: false).map(String.init)
        var exponentLength = 0
        var index = rightmost
        if parts.count > 1 {
            exponentLength = measuredExponent(parts[1])
            index -= exponentLength
        } else if allowScientificFallback && needsScientific(value) {
            let scientific = DoubleFormat.decimalFormatScientific(value)
            parts = scientific.split(separator: "E", omittingEmptySubsequences: false).map(String.init)
            if parts.count > 1 {
                exponentLength = measuredExponent(parts[1])
                index -= exponentLength
            }
        }

        var mantissa = parts[0]
        let maxLength = (LCDReadout.cellCount + (mantissa.contains(".") ? 1 : 0)) - exponentLength
        if mantissa.count > maxLength {
            // The cut lands in the extra digits of a binary fraction, which
            // shows up as trailing zeros, like 66.6000 for 37 × 1.8.
            mantissa = stripTrailingFractionZeros(String(mantissa.prefix(maxLength)))
        }
        for character in mantissa.reversed() {
            if character == "." {
                if line.cells.indices.contains(index) {
                    line.cells[index].dot = true
                }
            } else if line.cells.indices.contains(index) {
                line.cells[index].glyph = glyph(for: character)
                index -= 1
            }
        }

        if parts.count > 1 {
            var exponentIndex = rightmost
            var negative = false
            for character in parts[1].reversed() {
                if character == "-" { negative = true }
                if line.cells.indices.contains(exponentIndex) {
                    line.cells[exponentIndex].glyph = glyph(for: character)
                }
                exponentIndex -= 1
            }
            if !negative, line.cells.indices.contains(exponentIndex) {
                line.cells[exponentIndex].glyph = .blank
            }
        }
        return line
    }

    /// Zeros left at the end of a clipped fraction are not a typed entry.
    private static func stripTrailingFractionZeros(_ mantissa: String) -> String {
        guard let dot = mantissa.firstIndex(of: ".") else { return mantissa }
        var fraction = mantissa[mantissa.index(after: dot)...]
        while fraction.last == "0" {
            fraction.removeLast()
        }
        if fraction.isEmpty {
            return String(mantissa[..<dot])
        }
        return String(mantissa[..<dot]) + "." + fraction
    }

    private static func needsScientific(_ value: Double) -> Bool {
        value >= 100_000_000
            || value <= -10_000_000
            || (value > 0 && value < 0.000_000_1)
            || (value < 0 && value > -0.000_001)
    }

    private static func measuredExponent(_ exponent: String) -> Int {
        var length = exponent.count
        if exponent.first != "-" { length += 1 }
        return length
    }

    private static func glyph(for character: Character) -> LCDCell.Glyph {
        switch character {
        case "-":
            return .minus
        case "0"..."9":
            return .digit(character)
        case "e", "r", "o", "n", "f", "i":
            return .letter(character)
        default:
            return .blank
        }
    }
}
