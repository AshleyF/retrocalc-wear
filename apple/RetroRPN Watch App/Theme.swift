import SwiftUI

enum Theme {
    static let background = Color(red: 35 / 255, green: 38 / 255, blue: 33 / 255)
    static let lcd = Color(red: 116 / 255, green: 127 / 255, blue: 110 / 255)
    static let led = Color(red: 48 / 255, green: 16 / 255, blue: 19 / 255)
    static let lcdInactive = Color(red: 108 / 255, green: 118 / 255, blue: 103 / 255)
    static let ledInactive = Color(red: 74 / 255, green: 25 / 255, blue: 29 / 255)
    static let lcdRimHighlight = Color(red: 146 / 255, green: 158 / 255, blue: 137 / 255)
    static let ledRimHighlight = Color(red: 103 / 255, green: 40 / 255, blue: 46 / 255)
    static let ledCredit = Color(red: 1, green: 56 / 255, blue: 46 / 255)
    static let credit = Color(red: 40 / 255, green: 40 / 255, blue: 40 / 255)
    static let label = Color(red: 0.96, green: 0.96, blue: 0.95)
    static let gLabel = Color(red: 86 / 255, green: 168 / 255, blue: 214 / 255)
    static let fLabel = Color(red: 221 / 255, green: 126 / 255, blue: 73 / 255)
    static let program = Color(red: 154 / 255, green: 28 / 255, blue: 28 / 255)
    /// Legend marks that sit on the key's dark skirt, so they use the skirt hues.
    static let gShadow = Color(red: 27 / 255, green: 78 / 255, blue: 120 / 255)
    static let fShadow = Color(red: 140 / 255, green: 76 / 255, blue: 34 / 255)
    static let fKeyLip = Color(red: 238 / 255, green: 162 / 255, blue: 119 / 255)
    static let fKeyFace = Color(red: 225 / 255, green: 126 / 255, blue: 73 / 255)
    static let fKeySkirt = Color(red: 150 / 255, green: 78 / 255, blue: 36 / 255)
    static let gKeyLip = Color(red: 140 / 255, green: 196 / 255, blue: 230 / 255)
    static let gKeyFace = Color(red: 69 / 255, green: 146 / 255, blue: 208 / 255)
    static let gKeySkirt = Color(red: 28 / 255, green: 78 / 255, blue: 122 / 255)
    // Lift each sRGB channel by 92 from the surface behind the hold cue.
    static let memoryHoldLabel = Color(white: 118 / 255)
    static let hLabel = Color(white: 211 / 255)
    static let exponentLabel = Color(white: 122 / 255)
    static let hKeyLip = Color(white: 108 / 255)
    static let hKeyFace = Color(white: 72 / 255)
    static let hKeySkirt = Color(white: 44 / 255)
    // Opaque colors for the edge of the opening in the calculator case.
    static let keyRimDeepShadow = Color(red: 10 / 255, green: 11 / 255, blue: 9 / 255)
    static let keyRimShadow = Color(red: 16 / 255, green: 17 / 255, blue: 15 / 255)
    static let keyRimLight = Color(red: 60 / 255, green: 63 / 255, blue: 58 / 255)
    static let keyRimHighlight = Color(red: 78 / 255, green: 81 / 255, blue: 76 / 255)
    // Rim colors with 12% of the adjacent function key's skirt mixed in.
    static let fKeyRimLight = Color(red: 71 / 255, green: 65 / 255, blue: 55 / 255)
    static let fKeyRimHighlight = Color(red: 87 / 255, green: 81 / 255, blue: 71 / 255)
    static let gKeyRimLight = Color(red: 56 / 255, green: 65 / 255, blue: 66 / 255)
    static let gKeyRimHighlight = Color(red: 72 / 255, green: 81 / 255, blue: 82 / 255)
    static let keyLip = Color(white: 80 / 255)
    static let keyFace = Color(white: 45 / 255)
    static let keySkirt = Color(white: 19 / 255)
    static let legend = Color(red: 0.05, green: 0.05, blue: 0.05)
}

extension EnvironmentValues {
    @Entry var keypadContrast = DisplayContrast.medium
}

struct KeypadPalette {
    let contrast: DisplayContrast

    var label: Color { tone(Theme.label, medium: 0xf8f7f5, high: 0xffffff) }
    var fLabel: Color { tone(Theme.fLabel, medium: 0xe78e4f, high: 0xffb45c) }
    var gLabel: Color { tone(Theme.gLabel, medium: 0x64b7e2, high: 0x85d9ff) }
    var program: Color { tone(Theme.program, medium: 0xbe2422, high: 0xc32623) }
    var memoryHoldLabel: Color { tone(Theme.memoryHoldLabel, medium: 0x868686, high: 0xacacac) }
    var fKeyLip: Color { tone(Theme.fKeyLip, medium: 0xf3b17e, high: 0xffd48f) }
    var fKeyFace: Color { tone(Theme.fKeyFace, medium: 0xea8c4c, high: 0xffae54) }
    var fKeySkirt: Color { tone(Theme.fKeySkirt, medium: 0x9b5123, high: 0xa65820) }
    var gKeyLip: Color { tone(Theme.gKeyLip, medium: 0x98cfee, high: 0xb3e9ff) }
    var gKeyFace: Color { tone(Theme.gKeyFace, medium: 0x4fa0de, high: 0x67bfff) }
    var gKeySkirt: Color { tone(Theme.gKeySkirt, medium: 0x1e537e, high: 0x235e87) }
    var hLabel: Color { tone(Theme.hLabel, medium: 0xdbdbdb, high: 0xe3e3e3) }
    var hKeyLip: Color { tone(Theme.hKeyLip, medium: 0x727272, high: 0x7d7d7d) }
    var hKeyFace: Color { tone(Theme.hKeyFace, medium: 0x4d4d4d, high: 0x545454) }
    var hKeySkirt: Color { tone(Theme.hKeySkirt, medium: 0x2e2e2e, high: 0x2e2e2e) }

    private func tone(_ original: Color, medium: UInt32, high: UInt32) -> Color {
        guard contrast != .low else { return original }
        let rgb = contrast == .high ? high : medium
        return Color(red: Double((rgb >> 16) & 255) / 255,
                     green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255)
    }
}
