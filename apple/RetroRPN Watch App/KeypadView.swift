import RetroRPNEngine
import SwiftUI

private struct ShiftFace: Equatable {
    enum Ink: Equatable { case g, f, h, program, shift, primary }
    let label: String
    let ink: Ink
    var hold = false
    var cue: MacroSymbol?
}

struct KeySpec: Identifiable, Equatable {
    enum Role: Equatable {
        case normal
        case f
        case g
        case h
        case enter
    }

    let code: Int
    let title: String
    var fLabel: String
    let gLabel: String
    let role: Role
    /// Trig labels sit together, as `sin` plus a blue inverse.
    let tight: Bool
    var id: Int { code }

    /// Where the orange and blue legends sit. The corner keys pull inward so the curve does not eat them.
    enum LegendAnchor: Equatable {
        case center
        case leading
        case trailing
    }

    var legendAnchor: LegendAnchor = .center
    var customMacro = false
    var customStoreCue = false
    var customStoreCueOnRight = false
    var showsChordCue = true
    var customized = false
    /// H and G+H legends drawn on the key face when the rail is not squished.
    var hLabel = ""
    var ghLabel = ""
    var ghBeforeH = false

    /// X on top points the roll arrows the other way. The keys themselves stay put.
    func matchingRoll(xOnTop: Bool) -> KeySpec {
        guard code == 18, xOnTop, fLabel == "R↓", gLabel == "R↑" else { return self }
        var rolled = KeySpec(code: code, title: title, fLabel: "R↑", gLabel: "R↓", role: role, tight: tight, legendAnchor: legendAnchor)
        rolled.hLabel = hLabel
        rolled.ghLabel = ghLabel
        rolled.ghBeforeH = ghBeforeH
        rolled.customMacro = customMacro
        rolled.customStoreCue = customStoreCue
        rolled.customStoreCueOnRight = customStoreCueOnRight
        rolled.customized = customized
        return rolled
    }

    var accessibilityText: String {
        switch code {
        case 14: return "enter, g clear x, f delete"
        case 15: return "plus, g store, f recall. Hold while shifted for numbered storage"
        default:
            break
        }
        switch role {
        case .f: return "g, play, iterate"
        case .g: return "f, record, stop"
        case .h: return "h, advanced shift"
        case .enter: return "enter"
        case .normal:
            var parts = [title]
            if !fLabel.isEmpty { parts.append("g \(fLabel)") }
            if !gLabel.isEmpty { parts.append("f \(gLabel)") }
            return parts.joined(separator: ", ")
        }
    }
}

enum Keypad {
    static func title(for code: Int) -> String {
        (top + second + third + fourth + [enter, h]).first { $0.code == code }?.title ?? ""
    }

    static let top = [
        KeySpec(code: 0, title: "÷", fLabel: "a", gLabel: "", role: .normal, tight: false),
        KeySpec(code: 1, title: "7", fLabel: "b", gLabel: "", role: .normal, tight: false),
        KeySpec(code: 2, title: "8", fLabel: "c", gLabel: "", role: .normal, tight: false),
        KeySpec(code: 3, title: "9", fLabel: "d", gLabel: "", role: .normal, tight: false),
        KeySpec(code: 4, title: "g", fLabel: "▶", gLabel: "", role: .f, tight: false),
    ]
    static let second = [
        KeySpec(code: 5, title: "×", fLabel: "yˣ", gLabel: "√x", role: .normal, tight: false),
        KeySpec(code: 6, title: "4", fLabel: "eˣ", gLabel: "ln", role: .normal, tight: false),
        KeySpec(code: 7, title: "5", fLabel: "10ˣ", gLabel: "log", role: .normal, tight: false),
        KeySpec(code: 8, title: "6", fLabel: "1/x", gLabel: "int", role: .normal, tight: false),
        KeySpec(code: 9, title: "f", fLabel: "●", gLabel: "", role: .g, tight: false),
    ]
    static let third = [
        KeySpec(code: 10, title: "−", fLabel: "ran", gLabel: "|x|", role: .normal, tight: false),
        KeySpec(code: 11, title: "1", fLabel: "sin", gLabel: "⁻¹", role: .normal, tight: true),
        KeySpec(code: 12, title: "2", fLabel: "cos", gLabel: "⁻¹", role: .normal, tight: true),
        KeySpec(code: 13, title: "3", fLabel: "tan", gLabel: "⁻¹", role: .normal, tight: true),
    ]
    static let fourth = [
        KeySpec(code: 15, title: "+", fLabel: "ST", gLabel: "RC", role: .normal, tight: false, legendAnchor: .trailing),
        KeySpec(code: 16, title: "0", fLabel: "e", gLabel: "π", role: .normal, tight: false),
        KeySpec(code: 17, title: "·", fLabel: "over", gLabel: "x↔y", role: .normal, tight: false),
        KeySpec(code: 18, title: "+/−", fLabel: "R↓", gLabel: "R↑", role: .normal, tight: false),
    ]
    static let h = KeySpec(code: RPNCalculator.advancedFunctionKeys.upperBound + 1, title: "h", fLabel: "", gLabel: "", role: .h, tight: false)
    static let advancedFunctions = [11, 12, 13, 10, 5, 6, 7, 8, 4, 0, 1, 6, 15, 16, 4, 18, 8, 11, 12, 13, 17, 16, 14, 7, 15, 18, 15, 10, 2, 3, 4, 5, 2, 3, 4, h.code, h.code, 15, 15] + [5, 5, 6, 6, 7, 7, 8, 8, 10, 10, 11, 11, 12, 12, 13, 13, 7, 7]
    // Each pair is ordered by the G and F legends on its physical key.
    static let tipKey = 10
    static let cupsKey = 7
    static let percentKey = 16
    static let conversions: [(code: Int, g: String, f: String)] = [
        (5, "°C", "°F"),
        (6, "m", "ft"),
        (cupsKey, "mL", "cup"),
        (8, "km", "mi"),
        (tipKey, "Tip", "Tot"),
        (11, "kg", "lb"),
        (12, "€", "$"),
        (13, "¥", "$"),
    ]

    static let enter = KeySpec(code: 14, title: "ENTER", fLabel: "Cx", gLabel: "⌫", role: .enter, tight: false, legendAnchor: .leading)
}

struct KeypadMode: RawRepresentable, Hashable, Codable {
    let rawValue: String

    static let conversions = Self(rawValue: "Conversions")
    static let classic = Self(rawValue: "Classic")
    static let advanced = Self(rawValue: "Advanced")
    static let financial = Self(rawValue: "Financial")
    static let builtIns: [Self] = [.conversions, .classic, .advanced, .financial]

    var title: String { rawValue.hasPrefix("custom-") ? "Custom" : rawValue }
}

struct KeypadPage: Codable, Equatable {
    var mode: KeypadMode
    var hasG = true
    var hasF = true
    var hasH = false

    static let defaults = KeypadMode.builtIns.map { Self(mode: $0, hasH: $0 == .advanced) }

    var slots: [String] {
        ["Tap"] + (hasG ? ["G"] : []) + (hasF ? ["F"] : []) + (hasH ? ["H"] : []) + (hasH && hasG ? ["GH"] : [])
    }

    var shiftCount: Int { [hasG, hasF, hasH].filter(\.self).count }
    /// Three function keys use the short advanced rail. Fewer use classic row heights.
    var compactRail: Bool { shiftCount >= 3 }

    func includes(_ code: Int) -> Bool {
        switch code {
        case 4: hasG
        case 9: hasF
        case Keypad.h.code: hasH
        default: true
        }
    }
}

@Observable private final class KeypadMotion {
    var position: CGFloat?
}

private struct KeypadPageOffset: ViewModifier {
    let motion: KeypadMotion
    let firstPosition: Int
    let restingPosition: Int
    let width: CGFloat

    func body(content: Content) -> some View {
        let x = (CGFloat(firstPosition) - (motion.position ?? CGFloat(restingPosition))) * width
        return content.visualEffect { view, _ in view.offset(x: x) }
    }
}

private struct KeypadPageIndicators: View {
    let motion: KeypadMotion
    let restingPosition: Int
    let count: Int
    let usesLed: Bool
    let height: CGFloat

    var body: some View {
        KeypadDots(position: motion.position ?? CGFloat(restingPosition),
                   count: count, usesLed: usesLed, height: height)
    }
}

private struct KeypadDots: View, Animatable {
    var position: CGFloat
    let count: Int
    let usesLed: Bool
    let height: CGFloat

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let nearest = Int(floor(position + 0.5))
        let selected = (nearest % count + count) % count
        return HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(usesLed ? Theme.ledCredit : Color.white)
                    .opacity(index == selected ? 0.9 : 0.35)
                    .shadow(color: usesLed && index == selected ? Theme.ledCredit.opacity(0.65) : .clear, radius: 1.5)
                    .frame(width: 4, height: 4)
                    .frame(width: 11, height: height)
            }
        }
    }
}

/// Pressed-key state lives here so a tap does not rebuild the keypad.
/// The view that owns the grid must not read these; only the highlight does.
private final class KeyPress: ObservableObject {
    @Published var code: Int?
    @Published var moved = false
    var swiping = false
    var holdTask: Task<Void, Never>?
    var didHold = false
    var previewingHold = false
    /// Tap already run for this finger. Release keeps it. A hold or a swipe rolls it back.
    var speculative: SpeculativeTap?
}

/// Branch prediction for a finger that is probably a tap.
private enum SpeculativeTap {
    /// The tap has been applied. A private checkpoint can still undo it.
    case fired(hArmed: Bool, hWithG: Bool)
    /// Plain Enter. It waits for release so a hold can show the exponent without a stack lift.
    case waiting
}

private struct PressableKey<Content: View>: View {
    let press: KeyPress
    var code: Int
    var activePage: Bool
    var flashed: Bool
    @ViewBuilder var content: () -> Content
    @State private var held = false

    private var down: Bool { activePage && (held || flashed) }

    var body: some View {
        content()
            .overlay { KeyDepression(down: down) }
            .scaleEffect(down ? 0.95 : 1)
            .offset(y: down ? 1.6 : 0)
            .animation(.easeOut(duration: 0.08), value: flashed)
            .onReceive(press.$code.combineLatest(press.$moved)) { pressed, moved in
                let next = activePage && !moved && pressed == code
                guard next != held else { return }
                withAnimation(moved ? nil : .easeOut(duration: 0.08)) { held = next }
            }
    }
}

/// Owns the finger state so a tap does not rebuild the key grid. The grid's
/// gesture state used to invalidate every key before the digit was drawn.
private struct KeypadTouchLayer: View {
    @GestureState private var touching = false
    var onChanged: (DragGesture.Value) -> Void
    var onEnded: (DragGesture.Value) -> Void
    var onCancel: () -> Void

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($touching) { _, active, _ in active = true }
                    .onChanged(onChanged)
                    .onEnded(onEnded)
            )
            .onChange(of: touching) { _, active in
                guard !active else { return }
                // A cancelled gesture has no onEnded. Let a normal end run first.
                Task { @MainActor in
                    await Task.yield()
                    if !touching { onCancel() }
                }
            }
            .accessibilityHidden(true)
    }
}

struct KeypadView: View, Equatable {
    @Environment(\.keypadContrast) private var contrast
    private var palette: KeypadPalette { .init(contrast: contrast) }

    /// Inputs only. The key closures stay with the view SwiftUI already has, so a
    /// stack open or close does not lay the keypad out again.
    static func == (lhs: KeypadView, rhs: KeypadView) -> Bool {
        lhs.flashedCode == rhs.flashedCode && lhs.xOnTop == rhs.xOnTop && lhs.leftHanded == rhs.leftHanded
            && lhs.mode == rhs.mode && lhs.pages == rhs.pages && lhs.usesLed == rhs.usesLed
            && lhs.hArmed == rhs.hArmed && lhs.hWithG == rhs.hWithG
            && lhs.fShift == rhs.fShift && lhs.gShift == rhs.gShift && lhs.shiftLabels == rhs.shiftLabels
            && lhs.awaitingFixDigit == rhs.awaitingFixDigit
            && lhs.awaitingRegisterSelection == rhs.awaitingRegisterSelection
            && lhs.selectingTVMRegister == rhs.selectingTVMRegister && lhs.recording == rhs.recording
            && lhs.screenSize == rhs.screenSize && lhs.keypadWidth == rhs.keypadWidth && lhs.bottomPad == rhs.bottomPad
            && lhs.conversions == rhs.conversions && lhs.assignments == rhs.assignments
            && lhs.displayContrast == rhs.displayContrast
    }

    static let indicatorHeight: CGFloat = 7

    var flashedCode: Int?
    var xOnTop: Bool = false
    var leftHanded = false
    @Binding var mode: KeypadMode
    var pages: [KeypadPage]
    var usesLed: Bool

    private var modes: [KeypadMode] { pages.map(\.mode) }
    private func pageIndex(_ page: KeypadMode) -> Int { modes.firstIndex(of: page) ?? 0 }
    private func pageAt(_ position: Int) -> KeypadMode { modes[(position % modes.count + modes.count) % modes.count] }
    private func pageConfig(_ mode: KeypadMode) -> KeypadPage {
        pages.first { $0.mode == mode } ?? KeypadPage(mode: mode)
    }
    @Binding var hArmed: Bool
    @Binding var hWithG: Bool
    var fShift = false
    var gShift = false
    var shiftLabels = false
    var awaitingFixDigit = false
    var awaitingRegisterSelection = false
    var selectingTVMRegister = false
    private var awaitingNumberedRegister: Bool { awaitingRegisterSelection && !selectingTVMRegister }
    var recording = false
    let screenSize: CGSize
    let keypadWidth: CGFloat
    let bottomPad: CGFloat
    var conversions: [Int: ConversionChoice]
    var assignments: [String: KeyAssignments]
    var displayContrast: DisplayContrast = .medium
    var readLiveModel: () -> RPNCalculator.Model
    var onEditAssignment: (KeypadMode, Int) -> Void
    var onApplyConversion: (Int, Bool) -> Bool
    var onLiveConversion: (Int, Bool) -> Bool
    var onLiveKey: (Int) -> Void
    var onEnterDown: () -> Void
    var onBeginHoldPreview: () -> Void
    var onFinishHoldPreview: (Bool) -> Void
    var onKey: (Int) -> Void

    @State private var press = KeyPress()
    // Keep the animated strip position separate from the saved selection.
    @State private var motion = KeypadMotion()
    @State private var restingPosition: Int?
    @State private var settling = false

    private var centeredPosition: Int { restingPosition ?? pageIndex(mode) }
    @State private var layoutCache = LayoutCache()

    private struct LayoutInputs: Equatable {
        let pages: [KeypadPage]
        let assignments: [String: KeyAssignments]
        let conversions: [Int: ConversionChoice]
        let leftHanded: Bool
        let xOnTop: Bool
        let recording: Bool
    }

    private final class PageLegends {
        let rows: [[KeySpec]]
        let units: [String: KeypadDefinitions.LegendContext]
        var shiftedFaces: [[Bool]: [Int: ShiftFace]] = [:]

        init(rows: [[KeySpec]], units: [String: KeypadDefinitions.LegendContext]) {
            self.rows = rows
            self.units = units
        }
    }

    private struct PageDrawing: Equatable {
        let legends: ObjectIdentifier
        let frame: CGRect
        let screen: CGSize
        let contrast: DisplayContrast
        let active: Bool
        let shifts: [Bool]
        let flashedCode: Int?
    }

    private struct MountedPage<Content: View>: View, Equatable {
        let drawing: PageDrawing
        @ViewBuilder var content: () -> Content

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.drawing == rhs.drawing }
        var body: some View { content() }
    }

    private final class LayoutCache {
        var inputs: LayoutInputs?
        var pages: [KeypadMode: PageLegends] = [:]
    }

    private func preparedPages() -> [KeypadMode: PageLegends] {
        let inputs = LayoutInputs(pages: pages, assignments: assignments, conversions: conversions,
                                  leftHanded: leftHanded, xOnTop: xOnTop, recording: recording)
        if layoutCache.inputs != inputs {
            layoutCache.pages = Dictionary(uniqueKeysWithValues: modes.map { page in
                let units = KeypadDefinitions.keypadConversionUnits(pageConfig(page), assignments: assignments, conversions: conversions)
                return (page, PageLegends(rows: keyRows(for: page, keypadUnits: units), units: units))
            })
            layoutCache.inputs = inputs
        }
        return layoutCache.pages
    }

    var body: some View {
        GeometryReader { geo in
            let inset = (geo.size.width - keypadWidth) / 2
            let screenFrame = geo.frame(in: .named("watchFace"))
            let origin = CGPoint(x: screenFrame.minX + inset, y: screenFrame.minY)
            let size = CGSize(width: keypadWidth, height: geo.size.height - bottomPad)
            let prepared = preparedPages()
            let center = centeredPosition
            let first = modes.count > 1 ? center - 1 : center
            let last = modes.count > 1 ? center + 1 : center
            VStack(spacing: 0) {
                // Mount both neighbors before a touch. Only this strip's
                // translation changes while the finger is moving.
                HStack(spacing: 0) {
                    ForEach(first...last, id: \.self) { position in
                        let page = pageAt(position)
                        let grid = grid(for: page, size: size)
                        if let legends = prepared[page] {
                            let active = position == center
                            let drawing = PageDrawing(
                                legends: ObjectIdentifier(legends), frame: CGRect(origin: origin, size: size),
                                screen: screenSize, contrast: displayContrast, active: active,
                                shifts: active ? [fShift, gShift, hArmed, hWithG, shiftLabels, awaitingFixDigit,
                                                  awaitingRegisterSelection, selectingTVMRegister] : [],
                                flashedCode: active ? flashedCode : nil
                            )
                            MountedPage(drawing: drawing) {
                                let faces = active && showsShiftFaces
                                    ? cachedShiftFaces(legends, drawing: drawing, page: page) : [:]
                                keyLayer(grid: grid, rows: legends.rows, origin: origin, page: page,
                                         keypadUnits: legends.units, active: active, faces: faces)
                            }
                            .equatable()
                            .frame(width: geo.size.width, height: size.height)
                            .accessibilityHidden(!active)
                        }
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                .geometryGroup()
                .modifier(KeypadPageOffset(motion: motion, firstPosition: first,
                                           restingPosition: center, width: geo.size.width))
                .frame(width: geo.size.width, height: size.height, alignment: .leading)
                .clipped()
                pageIndicators
                Spacer(minLength: 0)
            }
            .overlay {
                let activeGrid = grid(for: mode, size: size)
                let activeRows = prepared[mode]?.rows ?? []
                KeypadTouchLayer(
                    onChanged: { value in
                        touchChanged(value, grid: activeGrid, rows: activeRows, inset: inset, pageWidth: geo.size.width)
                    },
                    onEnded: { value in
                        touchEnded(value)
                    },
                    onCancel: {
                        if press.code != nil || press.moved || press.didHold || press.previewingHold || press.speculative != nil {
                            if press.moved { settlePage(at: centeredPosition) }
                            resetPress()
                        }
                    }
                )
            }
        }
        .onChange(of: modes) { _, _ in
            motion.position = nil
            restingPosition = nil
            settling = false
            resetPress()
        }
        .onChange(of: mode) { _, page in
            guard let restingPosition, pageAt(restingPosition) != page else { return }
            motion.position = nil
            self.restingPosition = nil
            settling = false
        }
        .onReceive(ConfigurationSync.shared.liveKeys) { input in
            let code = input.code
            guard (0...18).contains(code) || code == Keypad.h.code else { return }
            let model = readLiveModel()
            var keypad = keypadWithCurrentShifts()
            keypad.onKey = onLiveKey
            keypad.onApplyConversion = onLiveConversion
            ConfigurationSync.shared.liveRandomDraws = input.randomValues
            if input.held {
                if !model.awaitingFixDigit, !keypad.awaitingNumberedRegister,
                   let command = keypad.holdCommand(for: code) { keypad.performHold(command) }
            } else {
                if code == 14 { onEnterDown() }
                keypad.sendKey(code)
            }
            ConfigurationSync.shared.liveRandomDraws = []
        }
        .onDisappear { resetPress() }
    }

    private var pageIndicators: some View {
        KeypadPageIndicators(motion: motion, restingPosition: centeredPosition,
                             count: modes.count, usesLed: usesLed, height: Self.indicatorHeight)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(mode.title) keypad")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: settlePage(at: centeredPosition + 1)
            case .decrement: settlePage(at: centeredPosition - 1)
            @unknown default: break
            }
        }
    }

    private func upperCaption(_ slot: String, upper: KeyAssignments, main: Int?, inverse: Bool, percent: Bool,
                              page: KeypadMode, units: [String: KeypadDefinitions.LegendContext]) -> String {
        guard slot != "GH" || pageConfig(page).hasG, let code = slot == "GH" ? upper[slot] : main else { return "" }
        let label = KeypadDefinitions.legend(code, conversions: conversions, assignments: upper,
                                             slot: slot, keypadUnits: units, xOnTop: xOnTop)
        let caption = slot == "GH" && inverse ? "⁻¹" : slot == "GH" && percent ? "Δ" : label
        return (code == 215 || code == 235 ? "·" : "") + caption
    }

    private func cachedShiftFaces(_ legends: PageLegends, drawing: PageDrawing, page: KeypadMode) -> [Int: ShiftFace] {
        if let faces = legends.shiftedFaces[drawing.shifts] { return faces }
        var faces: [Int: ShiftFace] = [:]
        for row in legends.rows {
            for spec in row where faces[spec.code] == nil {
                faces[spec.code] = shiftFace(spec, page: page, units: legends.units)
            }
        }
        legends.shiftedFaces[drawing.shifts] = faces
        return faces
    }

    private func keyLayer(grid: KeypadGrid, rows: [[KeySpec]], origin: CGPoint, page: KeypadMode,
                          keypadUnits: [String: KeypadDefinitions.LegendContext], active: Bool, faces: [Int: ShiftFace]) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<4, id: \.self) { row in
                ForEach(0..<5, id: \.self) { column in
                    let spec = rows[row][column]
                    if spec.code != 14 || row == 0 || rows[row - 1][column].code != 14 {
                        let frame = grid.frame(row: row, column: column, tall: spec.code == 14)
                        key(spec, frame: frame, origin: origin, grid: grid, page: page, keypadUnits: keypadUnits, active: active, shifted: faces[spec.code])
                        let custom = assignments[KeypadDefinitions.key(page, spec.code)]
                        let upper = custom ?? KeypadDefinitions.defaults(page, spec.code)
                        let upperSlot = spec.role == .h ? "F" : "H"
                        let main = spec.code == 14 ? nil : upper[upperSlot]
                        let inverse = (41...43).contains(upper["H"] ?? 0) && upper["GH"] == (upper["H"] ?? 0) + 17
                        let percent = upper["H"] == 65 && upper["GH"] == 67
                        if grid.advanced, !(active && showsShiftFaces), main != nil || upper["GH"] != nil {
                            let size = grid.upperLegendSize
                            let lift: CGFloat = spec.code == 5 || spec.code == 16 ? 0.3 : 0
                            let hColor = spec.role == .h ? palette.gLabel : palette.hLabel
                            let showsH = spec.role != .h || pageConfig(page).hasF
                            UpperLegend(
                                h: showsH ? upperCaption(upperSlot, upper: upper, main: main, inverse: inverse, percent: percent,
                                                page: page, units: keypadUnits) : "",
                                gh: upperCaption("GH", upper: upper, main: main, inverse: inverse, percent: percent,
                                                 page: page, units: keypadUnits),
                                ghFirst: percent,
                                fused: inverse || percent,
                                hColor: hColor,
                                ghColor: palette.fLabel,
                                size: size,
                                width: frame.width
                            )
                            .position(x: frame.midX, y: frame.minY - grid.rowGap * 0.49 + 0.65 - lift)
                            .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .frame(width: grid.size.width, height: grid.size.height, alignment: .topLeading)
    }

    private func grid(for page: KeypadMode, size: CGSize) -> KeypadGrid {
        let compact = pageConfig(page).compactRail
        return KeypadGrid(size: size, railColumn: compact ? (leftHanded ? 0 : 4) : nil, advanced: compact)
    }

    private func hasLetterMacros(_ page: KeypadMode) -> Bool {
        guard pageConfig(page).hasG || pageConfig(page).hasF else { return false }
        return (0...18).contains { code in
            (assignments[KeypadDefinitions.key(page, code)] ?? KeypadDefinitions.defaults(page, code))["Macro"] != nil
        }
    }

    private func keyRows(for page: KeypadMode, keypadUnits: [String: KeypadDefinitions.LegendContext]) -> [[KeySpec]] {
        let config = pageConfig(page)
        let shifts = [Keypad.h, Keypad.top[4], Keypad.second[4]].filter { config.includes($0.code) }
        let rail = shifts + Array(repeating: Keypad.enter, count: 4 - shifts.count)
        let showsMacroCues = hasLetterMacros(page)
        let numberRows = [Array(Keypad.top.prefix(4)), Array(Keypad.second.prefix(4)), Keypad.third, Keypad.fourth]
        return zip(numberRows, rail).map { keys, shift in
            let row = leftHanded ? [shift] + keys.dropFirst() + [keys[0]] : keys + [shift]
            return row.map { key in
                if key.code == 4 || key.code == 9 {
                    var shift = key
                    if !showsMacroCues {
                        shift.fLabel = key.code == 9 && config.hasG && recording ? "■" : ""
                    }
                    shift.showsChordCue = config.hasG && config.hasF
                    return shift
                }
                if let custom = assignments[KeypadDefinitions.key(page, key.code)] {
                    let macro = pageConfig(page).hasG || pageConfig(page).hasF ? custom["Macro"] : nil
                    let g = pageConfig(page).hasG ? custom["G"] : nil
                    let f = pageConfig(page).hasF ? custom["F"] : nil
                    let pairedPercent = macro == nil && g == 67 && f == 65
                    let gLabel = pairedPercent ? "Δ" : macro.map(KeypadDefinitions.letter) ?? KeypadDefinitions.legend(g, conversions: conversions, assignments: custom,
                                                                                                       slot: "G", keypadUnits: keypadUnits, xOnTop: xOnTop)
                    var fLabel = KeypadDefinitions.legend(f, conversions: conversions, assignments: custom,
                                                         slot: "F", keypadUnits: keypadUnits, xOnTop: xOnTop)
                    let pairedTrig = (211...213).contains(g ?? 0) && f == (g ?? 0) + 20
                    let gHold = pageConfig(page).hasG && KeypadDefinitions.holdCommand(key.code, shift: "G", assignments: custom) != nil
                    let fHold = pageConfig(page).hasF && KeypadDefinitions.holdCommand(key.code, shift: "F", assignments: custom) != nil
                    if pairedTrig { fLabel = "⁻¹" }
                    return withFaceH(oriented(KeySpec(code: key.code, title: custom["Tap"].map { KeypadDefinitions.legend($0, conversions: conversions, keypadUnits: keypadUnits) } ?? key.title, fLabel: gLabel, gLabel: fLabel,
                                            role: key.role, tight: pairedTrig || pairedPercent, legendAnchor: key.legendAnchor,
                                            customMacro: macro != nil,
                                            customStoreCue: gHold || fHold,
                                            customStoreCueOnRight: !gHold && fHold,
                                            customized: true)), page: page, units: keypadUnits)
                }
                let factory = KeypadDefinitions.defaults(page, key.code)
                if factory["G"] == 67 && factory["F"] == 65 && pageConfig(page).hasG && pageConfig(page).hasF {
                    return withFaceH(KeySpec(code: key.code, title: key.title, fLabel: "Δ", gLabel: "%",
                                             role: key.role, tight: true), page: page, units: keypadUnits)
                }
                if page == .conversions, let entry = Keypad.conversions.first(where: { $0.code == key.code }) {
                    let pair = KeypadDefinitions.editorDefaults(page, entry.code)
                    let g = KeypadDefinitions.legend(config.hasG ? pair["G"] : nil, conversions: conversions, assignments: pair, slot: "G", keypadUnits: keypadUnits)
                    let f = KeypadDefinitions.legend(config.hasF ? pair["F"] : nil, conversions: conversions, assignments: pair, slot: "F", keypadUnits: keypadUnits)
                    return withFaceH(oriented(KeySpec(code: key.code, title: key.title, fLabel: g, gLabel: f,
                                            role: key.role, tight: false, legendAnchor: key.legendAnchor)), page: page, units: keypadUnits)
                }
                if canEdit(key.code) && key.role != .h {
                    if !factory.isEmpty || page == .financial || page.rawValue.hasPrefix("custom-") || !pageConfig(page).hasF || !pageConfig(page).hasG {
                        let g = pageConfig(page).hasG || pageConfig(page).hasF ? factory["Macro"].map(KeypadDefinitions.letter)
                            ?? KeypadDefinitions.factoryLegend(page, pageConfig(page).hasG ? factory["G"] : nil) : ""
                        let pairedTrig = key.tight && factory["G"].map { factory["F"] == $0 + 20 } == true
                        let f = pageConfig(page).hasF ? (pairedTrig && pageConfig(page).hasG ? "⁻¹" : KeypadDefinitions.factoryLegend(page, factory["F"])) : ""
                        let gHold = pageConfig(page).hasG && KeypadDefinitions.holdCommand(key.code, shift: "G", assignments: factory) != nil
                        let fHold = pageConfig(page).hasF && KeypadDefinitions.holdCommand(key.code, shift: "F", assignments: factory) != nil
                        return withFaceH(oriented(KeySpec(code: key.code, title: key.title, fLabel: g, gLabel: f,
                                                role: key.role, tight: pairedTrig && pageConfig(page).hasF && pageConfig(page).hasG, legendAnchor: key.legendAnchor,
                                                customMacro: factory["Macro"] != nil, customStoreCue: gHold || fHold,
                                                customStoreCueOnRight: !gHold && fHold,
                                                customized: page == .financial || page.rawValue.hasPrefix("custom-"))), page: page, units: keypadUnits)
                    }
                }
                return withFaceH(oriented(key), page: page, units: keypadUnits)
            }
        }
    }

    private func oriented(_ spec: KeySpec) -> KeySpec {
        var shown = spec.matchingRoll(xOnTop: xOnTop)
        if leftHanded {
            switch shown.legendAnchor {
            case .leading: shown.legendAnchor = .trailing
            case .trailing: shown.legendAnchor = .leading
            case .center: break
            }
        }
        return shown
    }

    /// With fewer than three function keys, H legends sit on the key face instead of above it.
    private func withFaceH(_ spec: KeySpec, page: KeypadMode, units: [String: KeypadDefinitions.LegendContext]) -> KeySpec {
        let config = pageConfig(page)
        guard config.hasH, !config.compactRail else { return spec }
        let source = assignments[KeypadDefinitions.key(page, spec.code)] ?? KeypadDefinitions.editorDefaults(page, spec.code)
        var shown = spec
        if spec.code == Keypad.h.code {
            if config.hasF {
                shown.hLabel = KeypadDefinitions.legend(source["F"], conversions: conversions, assignments: source,
                                                        slot: "F", keypadUnits: units, xOnTop: xOnTop)
            }
            return shown
        }
        guard canEdit(spec.code) || spec.code == 14 else { return shown }
        let hCode = source["H"] ?? 0
        let ghCode = source["GH"] ?? 0
        let inverse = (41...43).contains(hCode) && ghCode == hCode + 17
        let percent = hCode == 65 && ghCode == 67
        func caption(_ slot: String) -> String {
            if slot == "GH", !config.hasG { return "" }
            guard let command = source[slot] else { return "" }
            if slot == "GH", inverse { return "⁻¹" }
            if slot == "GH", percent { return "Δ" }
            let label = KeypadDefinitions.legend(command, conversions: conversions, assignments: source,
                                                 slot: slot, keypadUnits: units, xOnTop: xOnTop)
            return command == 215 || command == 235 ? "·" + label : label
        }
        shown.hLabel = spec.code == 14 ? "" : caption("H")
        shown.ghLabel = caption("GH")
        shown.ghBeforeH = percent
        return shown
    }

    private var showsShiftFaces: Bool {
        shiftLabels && (fShift || gShift || hArmed || awaitingFixDigit || awaitingRegisterSelection)
    }

    private func hKeyCommand(_ page: KeypadMode) -> Int? {
        let code = Keypad.h.code
        return (assignments[KeypadDefinitions.key(page, code)] ?? KeypadDefinitions.defaults(page, code))["F"]
    }

    private func usesHKeyCommand(_ code: Int) -> Bool {
        code == Keypad.h.code && gShift && !fShift && !hArmed
    }

    private func shiftFace(_ spec: KeySpec, page: KeypadMode, units: [String: KeypadDefinitions.LegendContext]) -> ShiftFace? {
        let code = spec.code
        guard page == mode, showsShiftFaces else { return nil }
        if awaitingFixDigit { return .init(label: RPNCalculator.fixChoiceLabel(for: code) ?? "", ink: .primary) }
        if awaitingRegisterSelection {
            return .init(label: RPNCalculator.registerChoiceLabel(for: code, tvm: selectingTVMRegister) ?? "", ink: .primary)
        }
        if !canEdit(code) {
            if usesHKeyCommand(code), let command = hKeyCommand(page) {
                return .init(label: KeypadDefinitions.legend(command, conversions: conversions), ink: .f)
            }
            let cue: MacroSymbol? = if code == 4 && gShift && !fShift && !hArmed && hasLetterMacros(page) {
                .iterate
            } else if code == 9 && fShift && !gShift && recording && !hArmed {
                .stop
            } else {
                nil
            }
            return .init(label: spec.title, ink: spec.role == .h ? .h : .shift, cue: cue)
        }

        let custom = assignments[KeypadDefinitions.key(page, code)]
        let both = fShift && gShift
        let factory = KeypadDefinitions.defaults(page, code)
        let shifted = custom ?? factory
        let slot = hArmed ? (hWithG ? "GH" : "H") : (fShift ? "G" : "F")
        let ink: ShiftFace.Ink = slot == "G" || slot == "GH" ? .g : slot == "F" ? .f : .h
        if !hArmed, let macro = shifted["Macro"] {
            let cue: MacroSymbol = both ? .iterate : fShift ? .play : recording ? .stop : .record
            return .init(label: KeypadDefinitions.letter(macro), ink: .program, cue: cue)
        }
        if both && !hArmed { return .init(label: "", ink: ink) }
        let command = shifted[slot]
        if page == .conversions && !both && !hArmed && custom == nil &&
            Keypad.conversions.contains(where: { $0.code == code }) {
            return .init(label: slot == "G" ? spec.fLabel : spec.gLabel, ink: ink)
        }
        if let command {
            let label = switch command {
            case 58: "sinh⁻¹"
            case 59: "cosh⁻¹"
            case 60: "tanh⁻¹"
            case _ where page == .financial && custom == nil: KeypadDefinitions.factoryLegend(page, command)
            default: KeypadDefinitions.legend(command, conversions: conversions, assignments: shifted,
                                              slot: slot, keypadUnits: units, xOnTop: xOnTop)
            }
            return .init(label: label, ink: ink, hold: KeypadDefinitions.holdCommand(code, shift: slot, assignments: shifted) != nil)
        }
        return .init(label: hArmed && !hWithG && custom == nil && page == .advanced ? spec.title : "", ink: ink)
    }

    @ViewBuilder
    private func key(_ spec: KeySpec, frame: CGRect, origin: CGPoint, grid: KeypadGrid, page: KeypadMode,
                     keypadUnits: [String: KeypadDefinitions.LegendContext], active: Bool, shifted: ShiftFace?) -> some View {
        let current = assignments[KeypadDefinitions.key(page, spec.code)] ?? KeypadDefinitions.editorDefaults(page, spec.code)
        let hold = KeypadDefinitions.holdCommand(spec.code, shift: nil, assignments: current)
        let holdLegend = canEdit(spec.code) ? KeypadDefinitions.legend(hold, conversions: conversions, keypadUnits: keypadUnits) : ""
        let enterHLegend = spec.code == 14 && pageConfig(page).hasH
            ? KeypadDefinitions.legend(current["H"], conversions: conversions, assignments: current,
                                       slot: "H", keypadUnits: keypadUnits, xOnTop: xOnTop) : ""
        let screenFrame = frame.offsetBy(dx: origin.x, dy: origin.y)
        let clearance = spec.legendAnchor == .center ? nil : ScreenCornerClearance(screen: screenSize, key: screenFrame)
        let appearance = PressableKey(press: press, code: spec.code, activePage: active, flashed: flashedCode == spec.code) {
            CalcKey(spec: spec, compactEnter: grid.advanced, upperLegendSize: grid.upperLegendSize, rowHeight: grid.rowHeight,
                    deeperFront: !pageConfig(page).hasH,
                    conversionLegend: page == .conversions && Keypad.conversions.contains { $0.code == spec.code },
                    financialLegend: page == .financial, holdLegend: holdLegend,
                    customEnterTap: spec.code == 14 && current["Tap"] != nil, enterHLegend: enterHLegend,
                    shiftFace: shifted, clearance: clearance, size: frame.size)
                .equatable()
        }
        .frame(width: frame.width, height: frame.height)
        Group {
            if let clearance { appearance.clipShape(clearance) }
            else { appearance }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shifted.map { $0.label.isEmpty ? "\(spec.title), no shifted action" : $0.label } ?? accessibilityLabel(for: spec, page: page))
        .accessibilityValue(spec.role == .h ? (hArmed ? "On" : "Off") : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            if spec.code == 14 { onEnterDown() }
            sendKey(spec.code)
        }
        .accessibilityActions {
            if !awaitingFixDigit && !awaitingNumberedRegister {
                Button("Open key editor") { onEditAssignment(page, spec.code) }
            }
            if !awaitingFixDigit, !awaitingNumberedRegister, let command = holdCommand(for: spec.code) {
                Button("Hold · \(KeypadDefinitions.legend(command, conversions: conversions))") {
                    performHold(command)
                }
            }
        }
        .position(x: frame.midX, y: frame.midY)
    }

    private func accessibilityLabel(for spec: KeySpec, page: KeypadMode) -> String {
        if spec.fLabel == "Δ" && spec.gLabel == "%" {
            return "zero, g percent change, f percent"
        }
        let config = pageConfig(page)
        if spec.role == .h { return spec.accessibilityText + (config.hasF ? ", f fixed decimals" : "") }
        if spec.role == .enter, !spec.customized {
            return ["enter", config.hasG ? "g clear x" : nil, config.hasF ? "f delete" : nil,
                    config.hasH ? "h clear stack" : nil].compactMap { $0 }.joined(separator: ", ")
        }
        if spec.code == 15, !spec.customized {
            return ["plus", config.hasG ? "g store" : nil, config.hasF ? "f recall" : nil,
                    config.hasG || config.hasF ? "hold while shifted for numbered storage" : nil]
                .compactMap { $0 }.joined(separator: ", ")
        }
        if spec.code == 4 { return spec.fLabel.isEmpty ? "g" : spec.showsChordCue ? "g, play, iterate" : "g, play" }
        if spec.code == 9 {
            if spec.fLabel == "■" { return "f, stop" }
            return spec.fLabel.isEmpty ? "f" : spec.showsChordCue ? "f, record, stop" : "f, record"
        }
        return spec.accessibilityText
    }

    private func canEdit(_ code: Int) -> Bool { code != 4 && code != 9 && code != Keypad.h.code }

    private func holdCommand(for code: Int, page: KeypadMode? = nil) -> Int? {
        guard canEdit(code), !(fShift && gShift && !hArmed) else { return nil }
        let page = page ?? mode
        let shift = hArmed ? (hWithG ? "GH" : "H") : fShift ? "G" : gShift ? "F" : nil
        let current = assignments[KeypadDefinitions.key(page, code)] ?? KeypadDefinitions.editorDefaults(page, code)
        return KeypadDefinitions.holdCommand(code, shift: shift, assignments: current)
    }

    private func performHold(_ command: Int) {
        hArmed = false
        hWithG = false
        if let reference = KeypadDefinitions.conversionReference(command) {
            if !onApplyConversion(reference.key, reference.reverse) { onKey(RPNCalculator.emptyAssignmentKey) }
        } else {
            onKey(command)
        }
    }

    private func settlePage(at position: Int) {
        guard !settling, modes.count > 1 else { return }
        settling = true
        let target = pageAt(position)
        withAnimation(.timingCurve(0.12, 0.76, 0.28, 1, duration: 0.25), completionCriteria: .logicallyComplete) {
            motion.position = CGFloat(position)
        } completion: {
            guard settling else { return }
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                restingPosition = position
                motion.position = nil
                if target != mode {
                    hArmed = false
                    hWithG = false
                    mode = target
                }
                settling = false
            }
        }
    }

    private static let tapDrift: CGFloat = 12

    private func touchChanged(_ value: DragGesture.Value, grid: KeypadGrid, rows: [[KeySpec]], inset: CGFloat, pageWidth: CGFloat) {
                guard !press.didHold && !press.previewingHold && !settling else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                let horizontal = abs(dx) > abs(dy)
                if press.moved || hypot(dx, dy) > Self.tapDrift {
                    if !press.moved {
                        press.swiping = horizontal && modes.count > 1
                        press.moved = true
                        revertSpeculation()
                        press.holdTask?.cancel()
                        press.holdTask = nil
                        press.code = nil
                    }
                    if press.swiping, pageWidth > 0 {
                        let offset = dx / pageWidth
                        let position = CGFloat(centeredPosition) - min(1, max(-1, offset))
                        if motion.position != position { motion.position = position }
                    }
                    return
                }
                guard press.code == nil else { return }
                let start = CGPoint(x: value.startLocation.x - inset, y: value.startLocation.y)
                guard let cell = grid.cell(at: start), !rows.isEmpty else { return }
                let code = rows[cell.row][cell.column].code
                guard pageConfig(mode).includes(code) else { return }
                press.code = code
                if ConfigurationSync.shared.wakeSyncToken != nil {
                    press.speculative = .waiting
                    onEnterDown()
                    return
                }
                // Decide the hold from the keypad as the finger landed. The tap
                // itself clears shifts, and that must not change what the hold does.
                let editable = !awaitingFixDigit && !awaitingNumberedRegister && (!canEdit(code) || (!fShift && !gShift && !hArmed))
                let holdCode = (awaitingFixDigit || awaitingNumberedRegister) ? nil : holdCommand(for: code)
                beginSpeculation(code)
                if editable || holdCode != nil {
                    press.holdTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(450))
                        guard !Task.isCancelled, press.code == code else { return }
                        if editable, let holdCode {
                            // The tap was a guess. The hold command replaces it.
                            revertSpeculation()
                            press.previewingHold = true
                            onBeginHoldPreview()
                            performHold(holdCode)
                            try? await Task.sleep(for: .milliseconds(1050))
                            guard !Task.isCancelled, press.code == code else { return }
                        }
                        press.didHold = true
                        if editable {
                            if press.previewingHold { finishHoldPreview(cancelled: true) }
                            else { revertSpeculation() }
                            onEditAssignment(mode, code)
                        } else if let holdCode {
                            revertSpeculation()
                            performHold(holdCode)
                        }
                    }
                }
    }

    private func touchEnded(_ value: DragGesture.Value) {
                guard !settling else { return }
                if press.previewingHold {
                    finishHoldPreview(cancelled: false)
                } else if !press.didHold {
                    let dx = value.translation.width
                    let dy = value.translation.height
                    let moved = press.moved || hypot(dx, dy) > Self.tapDrift
                    if (press.swiping || (!press.moved && abs(dx) > abs(dy))), abs(dx) >= 22 {
                        // The page change is the gesture. Take the tap back first.
                        revertSpeculation()
                        settlePage(at: centeredPosition + (dx < 0 ? 1 : -1))
                    } else if moved {
                        revertSpeculation()
                        if press.swiping { settlePage(at: centeredPosition) }
                    } else if let code = press.code {
                        if case .waiting = press.speculative {
                            press.speculative = nil
                            ConfigurationSync.shared.performWatchInput {
                                keypadWithCurrentShifts().sendKey(code)
                            }
                        } else {
                            keepSpeculation()
                        }
                    }
                }
                resetPress()
    }

    /// Plain Enter lifts the stack. Doing that on the way down, then rolling it
    /// back for the exponent, would flash the lift. Wait until the finger is up.
    private func plainEnterWaits(_ code: Int) -> Bool {
        guard code == 14, !awaitingFixDigit, !awaitingNumberedRegister else { return false }
        guard !fShift, !gShift, !hArmed else { return false }
        return assignments[KeypadDefinitions.key(mode, code)]?["Tap"] == nil
    }

    private func beginSpeculation(_ code: Int) {
        if plainEnterWaits(code) {
            press.speculative = .waiting
            onEnterDown()
            return
        }
        let armed = hArmed
        let withG = hWithG
        onBeginHoldPreview()
        sendKey(code)
        press.speculative = .fired(hArmed: armed, hWithG: withG)
    }

    private func keepSpeculation() {
        guard let spec = press.speculative else { return }
        press.speculative = nil
        guard case .fired = spec else { return }
        onFinishHoldPreview(false)
    }

    private func revertSpeculation() {
        guard let spec = press.speculative else { return }
        press.speculative = nil
        guard case .fired(let armed, let withG) = spec else { return }
        onFinishHoldPreview(true)
        hArmed = armed
        hWithG = withG
    }

    private func keypadWithCurrentShifts() -> Self {
        let model = readLiveModel()
        var keypad = self
        keypad.fShift = model.fMode
        keypad.gShift = model.gMode
        keypad.awaitingFixDigit = model.awaitingFixDigit
        keypad.awaitingRegisterSelection = model.awaitingRegisterSelection
        keypad.selectingTVMRegister = model.selectingTVMRegister
        keypad.recording = model.recMode
        return keypad
    }

    private func sendKey(_ code: Int) {
        if awaitingFixDigit {
            if RPNCalculator.fixChoiceLabel(for: code) != nil { onKey(code) }
            return
        }
        if awaitingNumberedRegister {
            if RPNCalculator.registerChoiceLabel(for: code) != nil { onKey(code) }
            return
        }
        guard pageConfig(mode).includes(code) else { return }
        if !fShift, !gShift, !hArmed, !awaitingRegisterSelection, let command = assignments[KeypadDefinitions.key(mode, code)]?["Tap"] {
            if let reference = KeypadDefinitions.conversionReference(command) {
                if !onApplyConversion(reference.key, reference.reverse) { onKey(RPNCalculator.emptyAssignmentKey) }
            } else { onKey(command) }
            return
        }
        if usesHKeyCommand(code), let command = hKeyCommand(mode) {
            hArmed = false
            hWithG = false
            if let reference = KeypadDefinitions.conversionReference(command) {
                if !onApplyConversion(reference.key, reference.reverse) { onKey(RPNCalculator.emptyAssignmentKey) }
            } else { onKey(command) }
            return
        }
        if code == Keypad.h.code {
            guard !(fShift && gShift) else { return }
            if hArmed {
                let keepG = hWithG && !fShift
                hArmed = false
                hWithG = false
                if keepG { onKey(4) } else { onEnterDown() }
            } else {
                hArmed = true
                hWithG = fShift
                onEnterDown()
            }
            return
        }
        if hArmed && code == 4 {
            hWithG.toggle()
            if !hWithG && fShift { onKey(4) } else { onEnterDown() }
            return
        }
        if hArmed && code == 9 {
            hArmed = false
            hWithG = false
            onKey(9)
            return
        }
        if code == 4 && gShift && !fShift && !hasLetterMacros(mode) {
            // Record a standalone G selection so playback does not depend on the keypad.
            onKey(254)
            return
        }
        if fShift && gShift && !hArmed && canEdit(code) {
            let key = assignments[KeypadDefinitions.key(mode, code)] ?? KeypadDefinitions.defaults(mode, code)
            onKey(key["Macro"].map { 360 + $0 } ?? RPNCalculator.emptyAssignmentKey)
            return
        }
        if let custom = assignments[KeypadDefinitions.key(mode, code)],
           (hArmed && code != Keypad.h.code) || fShift || gShift {
            let slot = hArmed ? (hWithG ? "GH" : "H") : (fShift ? "G" : "F")
            let command: Int
            if let macro = custom["Macro"], !hArmed {
                command = fShift ? 300 + macro : 330 + macro
            } else {
                command = KeypadDefinitions.command(for: slot, assignments: custom, conversions: conversions) ?? RPNCalculator.emptyAssignmentKey
            }
            hArmed = false
            hWithG = false
            if let reference = KeypadDefinitions.conversionReference(command) {
                if !onApplyConversion(reference.key, reference.reverse) { onKey(RPNCalculator.emptyAssignmentKey) }
            } else {
                onKey(command)
            }
            return
        }
        if mode == .conversions && code == Keypad.percentKey && fShift != gShift {
            onKey(fShift ? RPNCalculator.percentChangeKey : RPNCalculator.advancedFunctionKeys.lowerBound + 24)
            return
        }
        if mode == .conversions, fShift != gShift,
           let index = Keypad.conversions.firstIndex(where: { $0.code == code }) {
            if onApplyConversion(code, gShift) { return }
            // Temperature displays metric first while keeping saved macro opcodes stable.
            let useSecondOpcode = code == 5 ? fShift : gShift
            let firstOpcode = code == Keypad.cupsKey ? RPNCalculator.conversionKeys.upperBound - 1
                : RPNCalculator.conversionKeys.lowerBound + index * 2
            onKey(firstOpcode + (useSecondOpcode ? 1 : 0))
            return
        }
        if canEdit(code) && !hArmed && code != Keypad.h.code {
            let factory = KeypadDefinitions.defaults(mode, code)
            if let macro = factory["Macro"], fShift || gShift {
                onKey((fShift ? 300 : 330) + macro)
                return
            }
            if fShift != gShift {
                let command = factory[fShift ? "G" : "F"]
                if command != nil || mode == .financial || mode.rawValue.hasPrefix("custom-") {
                    onKey(command ?? RPNCalculator.emptyAssignmentKey)
                    return
                }
            }
        }
        let function = hArmed
            ? KeypadDefinitions.defaults(mode, code)[hWithG ? "GH" : "H"] ?? (hWithG || mode != .advanced ? RPNCalculator.emptyAssignmentKey : code)
            : code
        if hArmed { hArmed = false }
        if hWithG { hWithG = false }
        onKey(function)
    }

    private func finishHoldPreview(cancelled: Bool) {
        guard press.previewingHold else { return }
        press.previewingHold = false
        onFinishHoldPreview(cancelled)
    }

    private func resetPress() {
        finishHoldPreview(cancelled: true)
        revertSpeculation()
        press.holdTask?.cancel()
        press.holdTask = nil
        press.code = nil
        press.didHold = false
        press.moved = false
        press.swiping = false
    }
}

/// Drawing and touch routing share these dimensions. A gap is split between
/// its two neighbors, and the two cells occupied by Enter resolve to one key.
private struct KeypadGrid {
    let size: CGSize
    let railColumn: Int?
    let advanced: Bool

    var gap: CGFloat { max(2, size.width * 0.012) }
    var keyWidth: CGFloat { (size.width - 4 * gap) / 5 }
    var rowGap: CGFloat { advanced ? max(gap, size.width * 0.040) : gap }
    var upperLegendSize: CGFloat { rowGap * 0.90 }
    var topBand: CGFloat { advanced ? rowGap : 0 }
    var rowHeight: CGFloat { (size.height - topBand - 3 * rowGap) / 4 }

    var railKeyHeight: CGFloat { advanced ? rowHeight * 0.92 : rowHeight }

    func frame(row: Int, column: Int, tall: Bool = false) -> CGRect {
        let isRail = column == railColumn
        let spacing = isRail ? gap : rowGap
        let regularHeight = isRail ? railKeyHeight : rowHeight
        let top = topBand + CGFloat(row) * (regularHeight + spacing)
        let height = tall ? size.height - top : regularHeight
        return CGRect(x: CGFloat(column) * (keyWidth + gap), y: top, width: keyWidth, height: height)
    }

    func cell(at point: CGPoint) -> (row: Int, column: Int)? {
        guard keyWidth > 0, rowHeight > 0 else { return nil }
        let column = min(4, max(0, Int((point.x + gap / 2) / (keyWidth + gap))))
        let spacing = column == railColumn ? gap : rowGap
        // In the advanced grid the band above each regular key is its H legend.
        // Route that whole band to the key it labels.
        let leadingBand = advanced && column != railColumn ? spacing : spacing / 2
        let height = column == railColumn ? railKeyHeight : rowHeight
        let row = min(3, max(0, Int((point.y - topBand + leadingBand) / (height + spacing))))
        return (row, column)
    }
}

/// Leaves a small inset from the rounded bottom of the physical display.
private struct ScreenCornerClearance: Shape, Equatable {
    let screen: CGSize
    let key: CGRect

    /// The point widths distinguish the different corner curves measured
    /// from the simulator masks. Use the deeper Ultra curve for other sizes.
    private var profile: (width: CGFloat, height: CGFloat, curve: CGFloat) {
        switch Int(screen.width.rounded()) {
        case 162: return (0.23, 0.18, 2.7)
        case 184: return (0.23, 0.18, 2.5)
        case 187: return (0.30, 0.24, 2.5)
        case 208: return (0.29, 0.24, 2.4)
        default: return (0.36, 0.30, 2.8)
        }
    }

    /// Distance from either screen edge to the usable contour, at a distance `y` down this key.
    private func inset(at y: CGFloat) -> CGFloat {
        let gap: CGFloat = 2
        let cornerWidth = screen.width * profile.width
        let cornerHeight = screen.height * profile.height
        let depth = key.minY + y - (screen.height - gap - cornerHeight)
        let t = min(1, max(0, depth / cornerHeight))
        return gap + cornerWidth * (1 - pow(1 - pow(t, profile.curve), 1 / profile.curve))
    }

    /// How far the screen curve cuts into this key. The label uses the same contour as the cap.
    func cuts(atLocalY y: CGFloat) -> (leading: CGFloat, trailing: CGFloat) {
        let cut = inset(at: y)
        return (max(0, cut - key.minX), max(0, key.maxX - (screen.width - cut)))
    }

    func path(in rect: CGRect) -> Path {
        // Sample both sides of the same contour so handedness needs no special cases.
        let samples = 32
        let rows = (0...samples).map { rect.height * CGFloat($0) / CGFloat(samples) }
        let left = rows.map { y in
            CGPoint(x: max(0, inset(at: y) - key.minX), y: y)
        }
        let right = rows.reversed().map { y in
            CGPoint(x: min(rect.width, screen.width - inset(at: y) - key.minX), y: y)
        }
        var outline = Path()
        outline.addLines(left + right)
        outline.closeSubpath()
        return outline
    }
}

private struct CalcKey: View, Equatable {
    @Environment(\.keypadContrast) private var contrast
    private var palette: KeypadPalette { .init(contrast: contrast) }

    let spec: KeySpec
    var compactEnter = false
    var upperLegendSize: CGFloat
    let rowHeight: CGFloat
    var deeperFront = false
    var conversionLegend = false
    var financialLegend = false
    var holdLegend = ""
    var customEnterTap = false
    var enterHLegend = ""
    var shiftFace: ShiftFace?
    var clearance: ScreenCornerClearance?
    let size: CGSize

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.spec == rhs.spec && lhs.compactEnter == rhs.compactEnter && lhs.upperLegendSize == rhs.upperLegendSize
            && lhs.rowHeight == rhs.rowHeight && lhs.deeperFront == rhs.deeperFront && lhs.conversionLegend == rhs.conversionLegend
            && lhs.financialLegend == rhs.financialLegend && lhs.holdLegend == rhs.holdLegend
            && lhs.customEnterTap == rhs.customEnterTap && lhs.enterHLegend == rhs.enterHLegend && lhs.shiftFace == rhs.shiftFace
            && lhs.clearance == rhs.clearance && lhs.size == rhs.size
    }

    var body: some View {
        let height = size.height
        let width = size.width
        let stops = bevelStops(width: width, height: height)
        return ZStack {
            KeyCap(size: size, clearance: clearance, role: spec.role, anchor: spec.legendAnchor,
                   plusCorner: spec.code == 15, lipEnd: stops.lip, faceEnd: stops.face, skirtStart: stops.skirt)
                .equatable()
            if let shiftFace {
                activeLabel(shiftFace, width: width, height: height)
            }
            labels(width: width, height: height)
                .padding(.horizontal, 1)
                .opacity(shiftFace == nil ? 1 : 0)
                .accessibilityHidden(shiftFace != nil)
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder
    private func activeLabel(_ face: ShiftFace, width: CGFloat, height: CGFloat) -> some View {
        let color: Color = switch face.ink {
        case .g: palette.fLabel
        case .f: palette.gLabel
        case .h: palette.hLabel
        case .program: palette.program
        case .shift: .black
        case .primary: palette.label
        }
        let stops = bevelStops(width: width, height: height)
        let center = (height * (stops.lip + stops.skirt) - 0.75) / 2
        if face.label == spec.title && (spec.role == .f || spec.role == .g || spec.role == .h) {
            let fontSize = height * titleScale
            if let cue = face.cue {
                MacroSymbolView(symbol: cue, mark: width * 0.38)
                    .position(x: width / 2, y: center)
            } else {
                Text(spec.title)
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(spec.role == .h ? palette.hLabel : .black)
                    .position(x: width / 2, y: center + fontSize * titleInkOffset)
            }
        } else {
            let room = labelRoom(at: center)
            let leading = max(3, room.leading)
            let trailing = max(3, room.trailing)
            let availableWidth = max(1, width - leading - trailing)
            let fontSize = (spec.role == .enter ? rowHeight : height) * 0.52
            DynamicLegend(face: face, color: color, dotColor: palette.memoryHoldLabel,
                          dotDiameter: width * 0.075, fontSize: fontSize)
                .frame(width: availableWidth, height: height)
            .position(x: leading + availableWidth / 2, y: center)
        }
    }

    private func bevelStops(width: CGFloat, height: CGFloat) -> (lip: CGFloat, face: CGFloat, skirt: CGFloat) {
        let skirtBand = width * (compactEnter ? 0.34 : deeperFront ? 0.36 : 0.28)
        let blend = width * (compactEnter ? 0.08 : 0.12)
        // Measure Enter's lower bevel against a single row and align
        // both stops to the bottom of the key, alongside the other bottom keys.
        let isAdvancedShift = compactEnter && (spec.role == .f || spec.role == .g || spec.role == .h)
        let bevelHeight = spec.role == .enter || isAdvancedShift ? rowHeight : height
        let skirtStop = min(0.94, max(0.5, (bevelHeight - skirtBand) / bevelHeight))
        let faceStop = min(skirtStop - 0.02, max(0.35, (bevelHeight - skirtBand - blend) / bevelHeight))
        // Match the regular row's bevel depth from the top of each shift key.
        // The shorter shift caps then have a shallower skirt.
        let bevelOrigin = spec.role == .enter ? height - bevelHeight : 0
        let skirtStart = (bevelOrigin + skirtStop * bevelHeight) / height
        let faceEnd = (bevelOrigin + faceStop * bevelHeight) / height
        let lipEnd = min(faceEnd - 0.02, max(0.04, 2.5 / height))
        return (lipEnd, faceEnd, skirtStart)
    }

    @ViewBuilder
    private func labels(width: CGFloat, height: CGFloat) -> some View {
        let inward = spec.legendAnchor != .center
        let bottomRow = (14...18).contains(spec.code)
        let classicMacroLetter = !compactEnter && (spec.customMacro || (!spec.customized && (0...3).contains(spec.code)))
        let standardLegendScale = spec.code == 17 ? 0.24 : (bottomRow ? 0.25 : 0.27)
        let shiftSize = width * (financialLegend ? 0.21 : conversionLegend ? 0.25 : standardLegendScale)
        let legend = ShiftLabels(
            fLabel: spec.fLabel,
            gLabel: spec.gLabel,
            hLabel: spec.hLabel,
            ghLabel: spec.ghLabel,
            ghBeforeH: spec.ghBeforeH,
            fColor: spec.role == .enter ? palette.fLabel : fColor,
            gColor: palette.gLabel,
            hColor: spec.role == .h ? palette.gLabel : palette.hLabel,
            size: spec.role == .h ? shiftSize * 0.78 : shiftSize,
            tight: spec.tight,
            macroLetter: classicMacroLetter,
            numberedMemoryCue: spec.customStoreCue || (!spec.customized && spec.code == 15 && (spec.fLabel == "ST" || spec.gLabel == "RC")),
            showsChordCue: spec.showsChordCue,
            memoryCueOnRight: spec.customStoreCueOnRight,
            spacing: inward ? 1.2 : conversionLegend ? 2 : nil,
            anchor: spec.legendAnchor,
            squeeze: spec.code == 17 ? 0.92 : 1,
            shrinkLongConversion: conversionLegend
        )
        .frame(height: shiftSize * 1.15)
        // The corner labels share the row's baseline. Measure the curve at
        // the text's ink line, above the blank descent at the bottom of the line box.
        let bottom = width * 0.03 + (deeperFront ? 1 : 0)
        let edge = width * 0.02
        let room = labelRoom(at: height - bottom - shiftSize * 0.28, margin: 0.75)
        let usesMacroIcon = spec.role == .f || spec.role == .g
        if spec.role == .enter {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                if compactEnter || customEnterTap {
                    Text(spec.title)
                        .font(.system(size: width * 0.26, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .frame(width: width * 0.82)
                    if !holdLegend.isEmpty {
                        Text(holdLegend)
                            .font(.system(size: width * 0.15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.exponentLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(0.45)
                            .frame(maxWidth: width * 0.9)
                            .padding(.top, width * 0.01)
                            .accessibilityHidden(true)
                    }
                } else {
                    VStack(spacing: -width * 0.085) {
                        ForEach(Array("ENTER".enumerated()), id: \.offset) { _, character in
                            Text(String(character))
                                .font(.system(size: width * 0.32, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.label)
                        }
                    }
                }
                Spacer(minLength: 0)
                if !enterHLegend.isEmpty {
                    Group {
                        if enterHLegend == "CLR" {
                            Text("CLR")
                                .font(.system(size: upperLegendSize, weight: .semibold, design: .rounded))
                        } else {
                            legendText(enterHLegend, size: upperLegendSize, weight: .semibold)
                                .lineLimit(1)
                                .minimumScaleFactor(0.45)
                        }
                    }
                        .foregroundStyle(palette.hLabel)
                        .frame(maxWidth: .infinity, alignment: spec.legendAnchor == .leading ? .leading : .trailing)
                        .padding(.horizontal, width * 0.085)
                        .padding(.bottom, 4)
                        .accessibilityHidden(true)
                }
                legend
                    .padding(.leading, (spec.legendAnchor == .leading ? edge : 0) + room.leading)
                    .padding(.trailing, (spec.legendAnchor == .trailing ? edge : 0) + room.trailing)
                    .padding(.bottom, bottom)
            }
            .overlay {
                if !holdLegend.isEmpty && !compactEnter && !customEnterTap {
                    legendText(holdLegend, size: width * 0.19, weight: .semibold)
                        .foregroundStyle(Theme.exponentLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .frame(width: height * 0.62)
                        .rotationEffect(.degrees(-90))
                        .position(x: width * 0.26, y: height * 0.46)
                        .accessibilityHidden(true)
                }
            }
        } else {
            let stops = bevelStops(width: width, height: height)
            let fontSize = height * titleScale * (holdLegend.isEmpty ? 1 : 0.82)
            let flatCenter = (height * (stops.lip + stops.skirt) - 0.75) / 2
            let holdLength = height * 0.48
            let holdFontSize = width * 0.15
            // After rotation, the bottom of the label is closest to the screen curve.
            let holdBottom = min(height, flatCenter + holdLength / 2)
            let leadingCut = clearance?.cuts(atLocalY: holdBottom).leading ?? 0
            let holdCenter = max(width * 0.12, leadingCut + holdFontSize / 2 + 1)
            let titleInset = holdLegend.isEmpty ? 0 : holdCenter - width * 0.12
            let titleWidth = holdLegend.isEmpty ? width - 2 : width * 0.70 - titleInset
            let titleCenter = holdLegend.isEmpty ? (width - 2) / 2 : width * 0.58 + titleInset / 2
            legend
                .padding(.leading, (spec.legendAnchor == .leading ? edge : 0) + room.leading)
                .padding(.trailing, (spec.legendAnchor == .trailing ? edge : 0) + room.trailing)
                .padding(.bottom, usesMacroIcon ? bottom + 0.6 : bottom)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .overlay {
                    Text(spec.title)
                        .font(.system(size: fontSize, weight: spec.role == .normal ? .medium : .bold, design: .rounded))
                        .foregroundStyle(spec.role == .h ? Color(white: 0.96) : (spec.role == .normal ? palette.label : Theme.legend))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .frame(width: max(1, titleWidth))
                        .position(x: titleCenter, y: flatCenter + fontSize * titleInkOffset)
                }
                .overlay {
                    if !holdLegend.isEmpty {
                        legendText(holdLegend, size: holdFontSize, weight: .semibold)
                            .foregroundStyle(Theme.exponentLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(0.45)
                            .frame(width: holdLength)
                            .rotationEffect(.degrees(-90))
                            .position(x: holdCenter, y: flatCenter)
                            .accessibilityHidden(true)
                    }
                }
        }
    }

    /// How much of this key the screen curve removes on the outer side of a corner legend.
    /// The inner edge keeps its own margin. A straight edge removes nothing.
    private func labelRoom(at y: CGFloat, margin: CGFloat = 2) -> (leading: CGFloat, trailing: CGFloat) {
        guard spec.legendAnchor != .center, let clearance else { return (0, 0) }
        let cuts = clearance.cuts(atLocalY: min(size.height, max(0, y)))
        let leading = spec.legendAnchor == .trailing && cuts.leading > 0 ? cuts.leading + margin : 0
        let trailing = spec.legendAnchor == .leading && cuts.trailing > 0 ? cuts.trailing + margin : 0
        return (leading, trailing)
    }

    private var titleInkOffset: CGFloat {
        switch spec.role {
        case .f: -0.21 // Lowercase g has ink below the baseline.
        case .g, .h: -0.02
        case .normal: deeperFront ? -0.03 : 0
        case .enter: 0
        }
    }

    /// Shift letters are larger than digits. Plus/minus stays small enough to fit.
    private var titleScale: CGFloat {
        if spec.code == 18 { return 0.42 }
        return spec.role == .normal ? 0.52 : 0.58
    }

    private var fColor: Color {
        if spec.role == .f || spec.role == .g { return palette.program }
        if spec.customMacro || (!spec.customized && spec.gLabel.isEmpty && (0...3).contains(spec.code)) { return palette.program }
        return palette.fLabel
    }
}

/// The plastic cap only changes with geometry or its palette. Shift labels overlay it independently.
private struct KeyCap: View, Equatable {
    @Environment(\.keypadContrast) private var contrast
    private var palette: KeypadPalette { .init(contrast: contrast) }

    let size: CGSize
    let clearance: ScreenCornerClearance?
    let role: KeySpec.Role
    let anchor: KeySpec.LegendAnchor
    let plusCorner: Bool
    let lipEnd: CGFloat
    let faceEnd: CGFloat
    let skirtStart: CGFloat

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.size == rhs.size && lhs.clearance == rhs.clearance && lhs.role == rhs.role
            && lhs.anchor == rhs.anchor && lhs.plusCorner == rhs.plusCorner
            && lhs.lipEnd == rhs.lipEnd && lhs.faceEnd == rhs.faceEnd && lhs.skirtStart == rhs.skirtStart
    }

    var body: some View {
        let rect = CGRect(origin: .zero, size: size)
        let cap = RoundedRectangle(cornerRadius: min(size.width, size.height) * 0.18, style: .continuous).path(in: rect)
        let clearancePath = clearance?.path(in: rect)
        let shape = clearancePath.map { cap.intersection($0) } ?? cap
        let straightTransition = skirtStart - 0.75 / size.height
        return shape.fill(bevel).overlay {
            if let curvedTransition = cornerRimTransition(clearancePath, width: size.width, height: size.height) {
                let innerOnLeft = anchor == .leading
                let innerWidth = min(4, size.width / 4)
                // Only the outer contour catches the raised highlight. The straight side
                // facing the rest of the keypad follows the ordinary bevel.
                ZStack {
                    rim(shape, transition: curvedTransition)
                        .mask(alignment: innerOnLeft ? .trailing : .leading) {
                            Rectangle().frame(width: size.width - innerWidth)
                        }
                    rim(shape, transition: straightTransition)
                        .mask(alignment: innerOnLeft ? .leading : .trailing) {
                            Rectangle().frame(width: innerWidth)
                        }
                }
                .clipShape(shape)
            } else {
                rim(shape, transition: straightTransition)
                    .clipShape(shape)
            }
        }
    }

    private func rim(_ shape: Path, transition: CGFloat) -> some View {
        let fade = 3.5 / size.height
        let reflection: (light: Color, highlight: Color) = switch role {
        case .f: (Theme.fKeyRimLight, Theme.fKeyRimHighlight)
        case .g: (Theme.gKeyRimLight, Theme.gKeyRimHighlight)
        default: (Theme.keyRimLight, Theme.keyRimHighlight)
        }
        return shape.stroke(
            LinearGradient(stops: [
                .init(color: Theme.keyRimDeepShadow, location: 0),
                .init(color: Theme.keyRimShadow, location: max(0, transition - fade)),
                .init(color: reflection.light, location: min(1, transition + fade)),
                .init(color: reflection.highlight, location: 1)
            ], startPoint: .top, endPoint: .bottom),
            lineWidth: 1.6
        )
    }

    private func cornerRimTransition(_ clearance: Path?, width: CGFloat, height: CGFloat) -> CGFloat? {
        guard let clearance else { return nil }
        if plusCorner { return 0.20 }
        let outerEdge = anchor == .leading ? width - 0.5 : 0.5
        // Finish the fade as the outside edge starts curving toward the bottom.
        for row in 1..<32 {
            let fraction = CGFloat(row) / 32
            if !clearance.contains(CGPoint(x: outerEdge, y: height * fraction)) {
                return max(0.12, fraction - 3.5 / height)
            }
        }
        return nil
    }

    /// Flat top face, then a darker lower band the height of one key's legend.
    /// The tall ENTER key keeps that band at the label, instead of scaling it up.
    private var bevel: LinearGradient {
        let lip: Color
        let face: Color
        let skirt: Color
        switch role {
        case .f:
            lip = palette.fKeyLip
            face = palette.fKeyFace
            skirt = palette.fKeySkirt
        case .g:
            lip = palette.gKeyLip
            face = palette.gKeyFace
            skirt = palette.gKeySkirt
        case .h:
            lip = palette.hKeyLip
            face = palette.hKeyFace
            skirt = palette.hKeySkirt
        case .normal, .enter:
            lip = Theme.keyLip
            face = Theme.keyFace
            skirt = Theme.keySkirt
        }
        return LinearGradient(
            stops: [
                .init(color: lip, location: 0),
                .init(color: face, location: lipEnd),
                .init(color: face, location: max(faceEnd, skirtStart - 2 / size.height)),
                .init(color: skirt, location: skirtStart),
                .init(color: skirt, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// Size raised marks explicitly so they have consistent ink across fonts.
private func legendText(_ label: String, size: CGFloat, weight: Font.Weight) -> Text {
    let font = Font.system(size: size, weight: weight, design: .rounded)
    let markFont = Font.system(size: size * 0.78, weight: weight, design: .rounded)
    func raised(_ mark: String) -> Text {
        Text(verbatim: mark).font(markFont).baselineOffset(size * 0.29)
    }
    if label == "logₓ y" {
        let base = Text(verbatim: "x")
            .font(.system(size: size * 0.95, weight: weight, design: .rounded))
            .baselineOffset(-size * 0.18)
        return Text("log\(base) y").font(font)
    }
    if label == "ˣ√y" {
        return Text("\(raised("x"))\(Text(verbatim: "√y"))").font(font)
    }
    if label == "⁻¹" { return raised("−1") }
    if label.hasSuffix("ˣ") || label == "x²" {
        let base = Text(verbatim: String(label.dropLast()))
        let mark = raised(label == "x²" ? "2" : "x")
        return Text("\(base)\(mark)").font(font)
    }
    return Text(verbatim: label).font(font)
}

/// Bottom legend. Wide pairs squeeze sideways so the letters stay tall.
/// A corner legend is only narrowed by the width its own screen curve leaves.
private struct ShiftLabels: View {
    @Environment(\.keypadContrast) private var contrast
    private var palette: KeypadPalette { .init(contrast: contrast) }

    let fLabel: String
    let gLabel: String
    var hLabel = ""
    var ghLabel = ""
    var ghBeforeH = false
    let fColor: Color
    let gColor: Color
    var hColor: Color = .gray
    let size: CGFloat
    let tight: Bool
    var macroLetter = false
    var numberedMemoryCue = false
    var showsChordCue = true
    var memoryCueOnRight = false
    var spacing: CGFloat?
    var anchor: KeySpec.LegendAnchor = .center
    /// Pulls a wide pair in from the key edges without shortening the letters.
    var squeeze: CGFloat = 1
    var shrinkLongConversion = false

    @State private var naturalWidth: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let available = max(geo.size.width, 1)
            let fit = naturalWidth > 1 ? min(1, available / naturalWidth) : 1
            let scale = fit * squeeze
            let heightScale = shrinkLongConversion ? min(1, fit / 0.62) : 1
            marks(horizontalScale: scale)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: true)
            .background { NaturalWidth(width: $naturalWidth) }
            .scaleEffect(x: scale, y: heightScale, anchor: scaleAnchor)
            .frame(width: geo.size.width, height: geo.size.height, alignment: frameAlignment)
        }
    }

    @ViewBuilder
    private func marks(horizontalScale: CGFloat) -> some View {
        if fLabel == "▶" {
            MacroCues(kind: .play, size: size, showsChordCue: showsChordCue)
        } else if fLabel == "●" {
            MacroCues(kind: .record, size: size, showsChordCue: showsChordCue)
        } else if fLabel == "■" && gLabel.isEmpty {
            MacroSymbolView(symbol: .stop, mark: size * 0.663)
        } else {
            HStack(alignment: numberedMemoryCue ? .firstTextBaseline : .center, spacing: spacing ?? (tight ? 0 : 2)) {
                if numberedMemoryCue && !memoryCueOnRight { memoryDot(horizontalScale: horizontalScale) }
                if !fLabel.isEmpty {
                    legendText(fLabel, size: size, weight: macroLetter ? .heavy : .bold)
                        .foregroundStyle(fColor)
                }
                if numberedMemoryCue && memoryCueOnRight { memoryDot(horizontalScale: horizontalScale) }
                if !gLabel.isEmpty {
                    legendText(gLabel, size: size, weight: .bold)
                        .foregroundStyle(gColor)
                }
                if ghBeforeH, !ghLabel.isEmpty {
                    legendText(ghLabel, size: size, weight: .bold)
                        .foregroundStyle(fColor)
                }
                if !hLabel.isEmpty {
                    legendText(hLabel, size: size, weight: .bold)
                        .foregroundStyle(hColor)
                }
                if !ghBeforeH, !ghLabel.isEmpty {
                    legendText(ghLabel, size: size, weight: .bold)
                        .foregroundStyle(fColor)
                }
            }
        }
    }

    private func memoryDot(horizontalScale: CGFloat) -> some View {
        Circle()
            .fill(palette.memoryHoldLabel)
            .frame(width: size * 0.24, height: size * 0.24)
            .scaleEffect(x: 1 / max(0.25, horizontalScale), y: 1)
            .padding(.trailing, size * 0.24)
            .alignmentGuide(.firstTextBaseline) { $0[.top] + size * 0.70 }
            .accessibilityHidden(true)
    }

    private var frameAlignment: Alignment {
        switch anchor {
        case .center: return .bottom
        case .leading: return .bottomLeading
        case .trailing: return .bottomTrailing
        }
    }

    private var scaleAnchor: UnitPoint {
        switch anchor {
        case .center: return .bottom
        case .leading: return .bottomLeading
        case .trailing: return .bottomTrailing
        }
    }
}

/// Paints the shifted legend at its final size without a layout/measurement pass
/// for each child. Widths are reused for labels that recur on any keypad.
private struct DynamicLegend: View {
    let face: ShiftFace
    let color: Color
    let dotColor: Color
    let dotDiameter: CGFloat
    let fontSize: CGFloat

    private static let widths: NSCache<NSString, NSNumber> = {
        let cache = NSCache<NSString, NSNumber>()
        cache.countLimit = 512
        return cache
    }()

    var body: some View {
        Canvas { context, size in
            let text = context.resolve(legendText(face.label, size: fontSize, weight: .medium).foregroundColor(color))
            let key = "\(fontSize):\(face.label)" as NSString
            let textWidth: CGFloat
            if let cached = Self.widths.object(forKey: key) {
                textWidth = CGFloat(cached.doubleValue)
            } else {
                textWidth = text.measure(in: CGSize(width: 10_000, height: size.height)).width
                Self.widths.setObject(NSNumber(value: Double(textWidth)), forKey: key)
            }
            let mark = fontSize * 0.46
            let cueWidth = face.cue.map { $0.width(for: mark) } ?? 0
            let naturalWidth = textWidth + (face.hold ? dotDiameter + 2 : 0)
                + (face.cue != nil ? cueWidth + 2 : 0)
            let scale = min(1, size.width / max(1, naturalWidth))
            var ink = context
            ink.translateBy(x: (size.width - naturalWidth * scale) / 2, y: size.height / 2)
            ink.scaleBy(x: scale, y: 1)
            var x: CGFloat = 0
            if let cue = face.cue {
                cue.draw(in: ink, rect: CGRect(x: x, y: -mark / 2, width: cueWidth, height: mark))
                x += cueWidth + 2
            }
            if face.hold {
                ink.fill(Path(ellipseIn: CGRect(x: x, y: -dotDiameter / 2, width: dotDiameter, height: dotDiameter)),
                         with: .color(dotColor))
                x += dotDiameter + 2
            }
            ink.draw(text, at: CGPoint(x: x + textWidth / 2, y: 0))
        }
        .accessibilityHidden(true)
    }
}

private enum MacroSymbol: Equatable {
    case play, iterate, record, stop

    func width(for mark: CGFloat) -> CGFloat {
        switch self {
        case .play: mark * 0.86
        case .iterate: mark * 1.06
        case .record, .stop: mark
        }
    }

    func draw(in context: GraphicsContext, rect: CGRect) {
        switch self {
        case .play: context.fill(PlayTriangle().path(in: rect), with: .color(Theme.program))
        case .iterate: context.fill(IterateMark().path(in: rect), with: .color(Theme.gShadow))
        case .record: context.fill(Path(ellipseIn: rect), with: .color(Theme.program))
        case .stop:
            let inset = rect.width * (1 - CGFloat.pi.squareRoot() / 2) / 2
            context.fill(Path(rect.insetBy(dx: inset, dy: inset)), with: .color(Theme.fShadow))
        }
    }
}

private struct MacroSymbolView: View {
    let symbol: MacroSymbol
    let mark: CGFloat

    var body: some View {
        switch symbol {
        case .play:
            PlayTriangle().fill(Theme.program).frame(width: mark * 0.86, height: mark)
        case .iterate:
            IterateMark().fill(Theme.gShadow).frame(width: mark * 1.06, height: mark)
        case .record:
            Circle().fill(Theme.program).frame(width: mark, height: mark)
        case .stop:
            Rectangle().fill(Theme.fShadow).frame(width: mark, height: mark)
                .scaleEffect(CGFloat.pi.squareRoot() / 2)
        }
    }
}

private struct MacroCues: View {
    enum Kind { case play, record }
    var kind: Kind
    var size: CGFloat
    var showsChordCue: Bool

    var body: some View {
        let mark = size * 0.663
        HStack(spacing: mark * 0.28) {
            MacroSymbolView(symbol: kind == .play ? .play : .record, mark: mark)
            if showsChordCue {
                MacroSymbolView(symbol: kind == .play ? .iterate : .stop, mark: mark)
            }
        }
        .offset(y: -size * 0.08)
    }
}

private struct PlayTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Two play marks, the "do it again" cue for g then f then a letter.
private struct IterateMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let gap = rect.width * 0.16
        let width = (rect.width - gap) / 2
        triangle(in: &path, from: rect.minX, width: width, rect: rect)
        triangle(in: &path, from: rect.minX + width + gap, width: width, rect: rect)
        return path
    }

    private func triangle(in path: inout Path, from x: CGFloat, width: CGFloat, rect: CGRect) {
        path.move(to: CGPoint(x: x, y: rect.minY))
        path.addLine(to: CGPoint(x: x + width, y: rect.midY))
        path.addLine(to: CGPoint(x: x, y: rect.maxY))
        path.closeSubpath()
    }
}

/// GH takes its full width first. H shrinks into whatever is left, so a short GH mark cannot be clipped away.
private struct UpperLegend: View {
    let h: String
    let gh: String
    var ghFirst = false
    var fused = false
    let hColor: Color
    let ghColor: Color
    let size: CGFloat
    let width: CGFloat

    var body: some View {
        let gap: CGFloat = h.isEmpty || gh.isEmpty ? 0 : (fused ? size * 0.08 : size * 0.34)
        HStack(alignment: .firstTextBaseline, spacing: gap) {
            if ghFirst { ghMark }
            if !h.isEmpty {
                legendText(h, size: size, weight: .semibold)
                    .foregroundStyle(hColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
            }
            if !ghFirst { ghMark }
        }
        .frame(width: width)
    }

    @ViewBuilder private var ghMark: some View {
        if !gh.isEmpty {
            legendText(gh, size: size, weight: .semibold)
                .foregroundStyle(ghColor)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
        }
    }
}

/// Reads this legend's own width. A preference would travel up through every key
/// and lay the whole keypad out again whenever one label was measured.
private struct NaturalWidth: View {
    @Binding var width: CGFloat

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { publish(proxy.size.width) }
                .onChange(of: proxy.size.width) { _, new in publish(new) }
        }
    }

    private func publish(_ measured: CGFloat) {
        guard measured > 1, abs(width - measured) > 0.5 else { return }
        width = measured
    }
}

/// Fires when the finger lands. A normal button action waits for the finger to
/// lift, and the watch also pauses to see if the touch is a scroll.
/// Not focusable, so the crown stays on the calculator instead of moving between keys.
struct ImmediateButton<Label: View>: View {
    var action: () -> Void
    /// Stack labels and the name keep their own width.
    var expands: Bool = true
    @ViewBuilder var label: () -> Label
    @State private var gate = PressGate()

    var body: some View {
        Button(action: { gate.pressUp(action) }) {
            label()
                .frame(maxWidth: expands ? .infinity : nil, maxHeight: .infinity)
        }
        .buttonStyle(ImmediatePressStyle(onPress: { gate.pressDown(action) }))
        .focusable(false)
        .buttonBorderShape(.roundedRectangle)
    }
}

private struct ImmediatePressStyle: ButtonStyle {
    var onPress: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { onPress() }
            }
    }
}

/// A pushed key loses its top highlight and picks up a soft pool of light.
/// The light is clipped to the key face, so it reads as the plastic, not a badge.
private struct KeyDepression: View {
    var down: Bool

    var body: some View {
        GeometryReader { geo in
            let shape = RoundedRectangle(
                cornerRadius: min(geo.size.width, geo.size.height) * 0.18,
                style: .continuous
            )
            if down {
                ZStack {
                    shape.fill(
                        LinearGradient(
                            colors: [Color.black.opacity(0.55), Color.black.opacity(0.16), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .blendMode(.multiply)
                    shape.fill(
                        RadialGradient(
                            colors: [
                                Color(red: 1, green: 0.93, blue: 0.78).opacity(0.42),
                                Color(red: 1, green: 0.86, blue: 0.62).opacity(0.12),
                                Color.clear,
                            ],
                            center: UnitPoint(x: 0.5, y: 0.46),
                            startRadius: 0,
                            endRadius: min(geo.size.width, geo.size.height) * 0.75
                        )
                    )
                    .blendMode(.plusLighter)
                }
                .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(false)
    }
}

private final class PressGate {
    private var lastFire = Date.distantPast
    /// Downs that already counted. Each one consumes its matching release,
    /// however long the finger stayed down. VoiceOver has no down, so its
    /// release still counts.
    private var pendingReleases = 0

    func pressDown(_ action: () -> Void) {
        if fire(action) {
            pendingReleases += 1
        }
    }

    /// Finger-up, or VoiceOver with no press. A flickery touch reports both,
    /// and sometimes reports the down twice. One contact counts once.
    func pressUp(_ action: () -> Void) {
        if pendingReleases > 0 {
            pendingReleases -= 1
            return
        }
        fire(action)
    }

    @discardableResult
    private func fire(_ action: () -> Void) -> Bool {
        let now = Date()
        guard now.timeIntervalSince(lastFire) > 0.08 else { return false }
        lastFire = now
        action()
        return true
    }
}

extension Keypad {
    /// Which key contains a point in the keypad's own coordinates.
    static func code(at local: CGPoint, size: CGSize) -> Int? {
        let gap = max(2, size.width * 0.012)
        let keyWidth = (size.width - gap * 4) / 5
        let rowHeight = (size.height - gap * 3) / 4
        let strideX = keyWidth + gap
        let strideY = rowHeight + gap
        guard local.x >= 0, local.y >= 0, local.x < size.width, local.y < size.height else { return nil }
        let column = min(4, Int(local.x / strideX))
        let row = min(3, Int(local.y / strideY))
        let codes = [
            [0, 1, 2, 3, 4],
            [5, 6, 7, 8, 9],
            [10, 11, 12, 13, 14],
            [15, 16, 17, 18, 14],
        ]
        return codes[row][column]
    }
}
