import CoreText
import RetroRPNEngine
import SwiftUI
import UIKit

enum DisplayContrast: String, CaseIterable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"

    var inactiveOpacity: Double {
        switch self {
        case .low: 1
        case .medium: 0.75
        case .high: 0
        }
    }

    var glowOpacity: Double {
        switch self {
        case .low: 0.45
        case .medium: 0.18
        case .high: 0
        }
    }

    var next: Self {
        switch self {
        case .low: .medium
        case .medium: .high
        case .high: .low
        }
    }
}

private struct StorageRowSnap: ScrollTargetBehavior {
    let pitch: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let end = max(0, context.contentSize.height - context.containerSize.height)
        target.rect.origin.y = min(end, max(0, (target.rect.minY / pitch).rounded() * pitch))
    }
}

struct LCDView: View {
    private static let stackRowGap: CGFloat = 3
    private static let indicatorWidth: CGFloat = 8
    private static let stackLabelGap: CGFloat = 1.5

    @ObservedObject var calc: RPNCalculator
    var showsStack: Bool
    var registers: [(label: String, value: Double)]? = nil
    static let visibleStorageRows = 6
    var storagePosition: Binding<Int?>? = nil
    var onStorageTap: (() -> Void)? = nil
    var usesLed = false
    var contrast: DisplayContrast = .medium
    var showsH = false
    var hArmed = false
    var hWithG = false
    /// The expanded face draws the credit beside this view, so the rows can fill what remains.
    var showsCredit: Bool = true
    var drawsChrome: Bool = true
    /// False is the manual's order, ST down to X. True is X on top.
    var stackXOnTop: Bool = false
    var onLabelTap: (() -> Void)? = nil
    var onDigitsTap: (() -> Void)? = nil
    /// Covers a calculator-word readout after the wrist turns around.
    var censorsAudience = false
    /// When set, the running or stopped stopwatch is read here at draw time.
    /// A timeline tick must not bake a newer sample that lands after the touch.
    var stopwatchClock: StopwatchClock? = nil
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let screen = GeometryReader { geo in
            let creditHeight: CGFloat = showsStack && showsCredit ? max(14, geo.size.height * 0.075) : 0
            let rows = registers?.count ?? (showsStack ? 5 : 1)
            let annunciatorWidth = Self.indicatorWidth
            // The stack labels sit to the left of the digits. The digits give up a little width for them.
            let labelWidth = showsStack ? Self.stackLabelWidth(geo.size.width) : 0
            let labelSize = showsStack ? min(13, max(8, geo.size.width * 0.0414)) : 0
            let cellWidth = Self.cellWidth(geo.size.width, labelWidth: labelWidth)
            let rowArea = max(1, geo.size.height - creditHeight)
            let naturalHeight = Self.digitHeight(geo.size.width, showsStack: showsStack)
            let rowGap = showsStack ? Self.stackRowGap : 0
            let gapHeight = rowGap * CGFloat(rows - 1)
            let fittedHeight = max(1, (rowArea - (showsStack ? gapHeight : 4)) / CGFloat(rows))
            let cellHeight = min(naturalHeight, fittedHeight)
            let digits = VStack(spacing: rowGap) {
                ForEach(0..<rows, id: \.self) { row in
                    let register = Self.stackRegister(row, rows: rows, xOnTop: stackXOnTop)
                    let entry = registers?[row]
                    let label = entry?.label ?? Self.registerLabel(register)
                    let line = entry.map { calc.registerReadout($0.value) } ?? calc.readout(for: register)
                    let censored = censorsAudience && CalculatorWords.spelled(by: line) != nil
                    HStack(spacing: showsStack ? Self.stackLabelGap : 0) {
                        if showsStack {
                            stackLabel(label, value: censored ? nil : entry?.value.formatted(),
                                       width: labelWidth, height: cellHeight, size: labelSize)
                        }
                        if showsStack, let onDigitsTap {
                            ImmediateButton(action: onDigitsTap) {
                                HStack(spacing: 0) {
                                    readout(line, cellWidth: cellWidth, cellHeight: cellHeight, censored: censored)
                                    marks(entry == nil ? register : -1, width: annunciatorWidth, height: cellHeight)
                                }
                            }
                        } else {
                            HStack(spacing: 0) {
                                readout(line, cellWidth: cellWidth, cellHeight: cellHeight, censored: censored)
                                marks(entry == nil ? register : -1, width: annunciatorWidth, height: cellHeight)
                            }
                        }
                    }
                }
            }
            VStack(spacing: 0) {
                if let storagePosition, let registers {
                    storageRows(registers, position: storagePosition, width: geo.size.width, height: rowArea)
                } else {
                    digits.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
                if showsStack && showsCredit {
                    creditLine(width: geo.size.width)
                        .frame(height: creditHeight, alignment: .bottom)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        if drawsChrome {
            let rim = RoundedRectangle(cornerRadius: 4, style: .continuous)
            screen
                .padding(.leading, 3)
                .padding(.trailing, showsStack ? 3 : 2)
                .padding(.vertical, showsStack ? 3 : 2)
                .background(usesLed ? Theme.led : Theme.lcd, in: rim)
                .overlay {
                    rim.strokeBorder(
                        LinearGradient(colors: usesLed
                            ? [Theme.ledInactive, Theme.ledRimHighlight]
                            : [Theme.lcdInactive, Theme.lcdRimHighlight],
                            startPoint: .top, endPoint: .bottom),
                        lineWidth: 0.75
                    )
                        .allowsHitTesting(false)
                }
        } else {
            screen
        }
    }

    private func storageRows(_ registers: [(label: String, value: Double)], position: Binding<Int?>,
                             width: CGFloat, height: CGFloat) -> some View {
        let railWidth: CGFloat = 24
        let labelWidth = Self.stackLabelWidth(width)
        let cellWidth = max(1, (width - railWidth - labelWidth - Self.stackLabelGap) / CGFloat(LCDReadout.cellCount))
        let visible = CGFloat(Self.visibleStorageRows)
        let gap = Self.stackRowGap
        let cellHeight = max(1, min(cellWidth * (53 / 43), (height - (visible - 1) * gap) / visible))
        let current = position.wrappedValue ?? 0
        let last = max(0, registers.count - Self.visibleStorageRows)
        return HStack(spacing: 0) {
            ScrollView {
                VStack(spacing: gap) {
                    ForEach(registers.indices, id: \.self) { index in
                        let entry = registers[index]
                        let line = calc.registerReadout(entry.value)
                        let censored = censorsAudience && CalculatorWords.spelled(by: line) != nil
                        HStack(spacing: Self.stackLabelGap) {
                            stackLabel(entry.label, value: censored ? nil : entry.value.formatted(), width: labelWidth, height: cellHeight, size: min(12, cellHeight), centered: true)
                            readout(line, cellWidth: cellWidth, cellHeight: cellHeight, censored: censored)
                        }
                    }
                }
                .scrollTargetLayout()
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture().onEnded { onStorageTap?() })
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(StorageRowSnap(pitch: cellHeight + gap))
            .scrollPosition(id: position, anchor: .top)
            .frame(height: visible * (cellHeight + gap) - gap)
            .clipped()
            VStack {
                storageArrow("up", enabled: current > 0) { position.wrappedValue = max(0, current - 1) }
                Spacer(minLength: 0)
                storageArrow("down", enabled: current < last) { position.wrappedValue = min(last, current + 1) }
            }
            .frame(width: railWidth, height: visible * (cellHeight + gap) - gap)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func storageArrow(_ direction: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2), action)
        } label: {
            Image(systemName: "chevron.\(direction)")
                .font(.system(size: 10, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
        .opacity(enabled ? 1 : 0.28)
        .disabled(!enabled)
        .accessibilityLabel("Scroll \(direction)")
    }

    fileprivate static let stopwatchReadyReadout = LCDRenderer.render(
        value: 88_888_888, text: "88888888", allowScientificFallback: false
    )

    fileprivate static func stopwatchReadout(_ seconds: TimeInterval) -> LCDReadout {
        let milliseconds = floor(max(0, seconds) * 1000)
        let value = milliseconds / 1000
        let wholeDigits = max(1, String(format: "%.0f", floor(value)).count)
        let decimals = min(3, max(0, LCDReadout.cellCount - wholeDigits))
        return LCDRenderer.render(value: value, text: String(format: "%.*f", decimals, value))
    }

    static func idealStackHeight(width: CGFloat) -> CGFloat {
        digitHeight(width, showsStack: true) * 5 + stackRowGap * 4
    }

    private static func stackLabelWidth(_ width: CGFloat) -> CGFloat {
        min(20, max(12, width * 0.07))
    }

    private static func cellWidth(_ width: CGFloat, labelWidth: CGFloat) -> CGFloat {
        let reservedWidth = indicatorWidth + (labelWidth > 0 ? labelWidth + stackLabelGap : 0)
        return max(1, (width - reservedWidth) / CGFloat(LCDReadout.cellCount))
    }

    static func compactDisplayHeight(width: CGFloat) -> CGFloat {
        digitHeight(width, showsStack: false) + 6
    }

    // Keep the previous row height while redistributing horizontal space.
    private static func digitHeight(_ width: CGFloat, showsStack: Bool) -> CGFloat {
        let heightReferenceLabelWidth = showsStack ? min(28, max(16, width * 0.09)) : 0
        return max(1, (width - 13 - 6 - heightReferenceLabelWidth) / 7) * (53 / 43)
    }

    /// Marketing version from the watch bundle, so the face stays in step with the build.
    static var marketingVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0"
    }

    static var creditTitle: String { "RetroRPN \(marketingVersion)" }

    /// The Wear stack screen prints the version at the left and the author at the right.
    private func creditLine(width: CGFloat) -> some View {
        let title = Self.creditTitle
        return HStack(spacing: 4) {
            Text(title)
            Spacer(minLength: 4)
            Text("Ashley Feniello")
        }
        .font(.system(size: max(7, width * 0.042), weight: .medium))
        .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
        .shadow(color: usesLed ? Theme.ledCredit.opacity(contrast.glowOpacity) : .clear, radius: 1.15)
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .padding(.horizontal, 4)
        .padding(.bottom, 3)
    }

    /// Top to bottom. The manual puts X at the bottom. X on top is the other way.
    private static func stackRegister(_ row: Int, rows: Int, xOnTop: Bool) -> Int {
        if rows == 1 || xOnTop { return row }
        return rows - 1 - row
    }

    private static func registerLabel(_ register: Int) -> String {
        switch register {
        case 1: return "y"
        case 2: return "z"
        case 3: return "t"
        case 4: return "ST"
        default: return "x"
        }
    }

    @ViewBuilder
    private func stackLabel(_ label: String, value: String?, width: CGFloat, height: CGFloat, size: CGFloat, centered: Bool = false) -> some View {
        let text = Text(label)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .accessibilityValue(Text(value ?? ""))
            .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
            .shadow(color: usesLed ? Theme.ledCredit.opacity(contrast.glowOpacity) : .clear, radius: 1.15)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: width, height: height, alignment: centered ? .center : .trailing)
        if let onLabelTap {
            ImmediateButton(action: onLabelTap, expands: false) {
                text.accessibilityLabel("flip the stack")
            }
        } else {
            text
        }
    }

    @ViewBuilder
    private func marks(_ register: Int, width: CGFloat, height: CGFloat) -> some View {
        if register == 0 {
            annunciators
                .frame(width: width, height: height)
        } else {
            Color.clear.frame(width: width, height: height)
        }
    }

    private func readout(_ line: LCDReadout, cellWidth: CGFloat, cellHeight: CGFloat, censored: Bool = false) -> some View {
        let led = usesLed
        let ink = contrast
        let scale = displayScale
        let width = cellWidth * CGFloat(line.cells.count)
        return Group {
            if let clock = stopwatchClock {
                // The hold flag changes while a paused timeline is not rebuilding this view.
                StopwatchDigits(clock: clock, fallback: line, censored: censored, usesLed: led, contrast: ink,
                                cellWidth: cellWidth, cellHeight: cellHeight, scale: scale)
            } else {
                Self.digitCanvas(line, cellWidth: cellWidth, cellHeight: cellHeight, usesLed: led, contrast: ink, scale: scale)
                    .frame(width: width, height: cellHeight)
                    .overlay(alignment: .topLeading) {
                        if censored, let placement = CensorMosaic.placement(for: line, cellWidth: cellWidth, cellHeight: cellHeight) {
                            CensorMosaic(line: line, usesLed: led, contrast: ink, placement: placement,
                                         cellWidth: cellWidth, cellHeight: cellHeight)
                                .frame(width: placement.width, height: placement.height)
                                .offset(x: placement.left, y: placement.top)
                        }
                    }
                    .accessibilityHidden(censored)
            }
        }
    }

    fileprivate static func digitCanvas(_ line: LCDReadout, cellWidth: CGFloat, cellHeight: CGFloat,
                                    usesLed: Bool, contrast: DisplayContrast, scale: CGFloat) -> some View {
        Canvas { context, _ in
            LCDSpriteCache.draw(line, in: context, cellWidth: cellWidth, cellHeight: cellHeight,
                                usesLed: usesLed, contrast: contrast, scale: scale)
        }
    }

    private var annunciators: some View {
        VStack(spacing: 0) {
            sprite(calc.model.recMode ? "sym_rec" : "sym_rec_none")
            if calc.model.awaitingFixDigit {
                Text("F\nI\nX")
                    .font(.system(size: 4.5, weight: .bold, design: .monospaced))
                    .lineSpacing(-1)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
                    .accessibilityLabel("FIX, choose decimal places")
                    .fixedSize()
                    .frame(maxHeight: .infinity)
            } else {
                if showsH {
                    sprite(hArmed ? "sym_h" : "sym_h_none")
                        .accessibilityLabel(hArmed ? "H shift on" : "")
                        .accessibilityHidden(!hArmed)
                }
                sprite(calc.model.fMode || hWithG ? "sym_g" : "sym_g_none")
                sprite(calc.model.gMode ? "sym_f" : "sym_f_none")
            }
            sprite(calc.model.editing ? "sym_editing" : "sym_editing_none")
        }
    }

    private func sprite(_ name: String) -> some View {
        let inactive = name.hasSuffix("_none")
        let asset = usesLed ? "led_" + (inactive ? name : "active_" + name) : name
        let glow = usesLed && !inactive ? 0.55 : 0
        let image = LCDSpriteCache.image(
            named: asset, size: CGSize(width: 32, height: 32), scale: displayScale,
            glowRadius: glow, glowAlpha: CGFloat(contrast.glowOpacity)
        )
        return Group {
            if let image {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .opacity(inactive ? contrast.inactiveOpacity : 1)
            }
        }
    }
}

struct ContrastPreview: View {
    let usesLed: Bool
    let contrast: DisplayContrast

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array("42"), id: \.self) { digit in
                DigitCell(cell: LCDCell(glyph: .digit(digit), dot: false), usesLed: usesLed,
                          contrast: contrast, width: 10, height: 14, segmentsOnly: true)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Same censor as the site: four rows of blocks, sampled from the lit digits, only over the glyphs that spell the word.
private struct CensorMosaic: View {
    let line: LCDReadout
    let usesLed: Bool
    let contrast: DisplayContrast
    let placement: Placement
    let cellWidth: CGFloat
    let cellHeight: CGFloat

    struct Placement {
        var left: CGFloat
        var top: CGFloat
        var width: CGFloat
        var height: CGFloat
    }

    var body: some View {
        Canvas { context, size in
            let rows = 4
            let columns = max(rows, Int((size.width / (size.height / CGFloat(rows))).rounded()))
            let sample = Self.sample(line: line, usesLed: usesLed, contrast: contrast, placement: placement,
                                     cellWidth: cellWidth, cellHeight: cellHeight, columns: columns, rows: rows)
            let blockWidth = size.width / CGFloat(sample.columns)
            let blockHeight = size.height / CGFloat(sample.rows)
            for row in 0..<sample.rows {
                for column in 0..<sample.columns {
                    let index = (row * sample.columns + column) * 4
                    guard index + 3 < sample.pixels.count else { continue }
                    let color = Color(red: Double(sample.pixels[index]) / 255,
                                      green: Double(sample.pixels[index + 1]) / 255,
                                      blue: Double(sample.pixels[index + 2]) / 255)
                    let rect = CGRect(x: CGFloat(column) * blockWidth, y: CGFloat(row) * blockHeight,
                                      width: blockWidth + 0.5, height: blockHeight + 0.5)
                    context.fill(Path(rect), with: .color(color))
                }
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Self.ground(usesLed).opacity(0.22)))
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func placement(for line: LCDReadout, cellWidth: CGFloat, cellHeight: CGFloat) -> Placement? {
        let shown = line.cells.indices.filter { line.cells[$0].glyph != .blank }
        guard let first = shown.first, let last = shown.last, cellWidth > 1, cellHeight > 2 else { return nil }
        let extend: CGFloat = 1
        let pad = cellWidth * 0.16
        let left = max(0, CGFloat(first) * cellWidth - pad)
        let right = min(CGFloat(line.cells.count) * cellWidth, CGFloat(last + 1) * cellWidth + pad)
        return Placement(left: left, top: -extend, width: max(1, right - left), height: cellHeight + extend * 2)
    }

    private struct Sample {
        var columns: Int
        var rows: Int
        var pixels: [UInt8]
    }

    private static var cache: [String: Sample] = [:]

    private static func ground(_ usesLed: Bool) -> Color {
        usesLed ? Color(red: 48 / 255, green: 16 / 255, blue: 19 / 255)
            : Color(red: 116 / 255, green: 128 / 255, blue: 110 / 255)
    }

    private static func sample(line: LCDReadout, usesLed: Bool, contrast: DisplayContrast, placement: Placement,
                               cellWidth: CGFloat, cellHeight: CGFloat, columns: Int, rows: Int) -> Sample {
        let width = max(1, Int(placement.width.rounded()))
        let height = max(1, Int(placement.height.rounded()))
        let key = "\(line.debugText)|\(usesLed)|\(contrast.rawValue)|\(columns)x\(rows)|\(width)x\(height)"
        if let cached = cache[key] { return cached }
        let pixels = rasterize(line: line, usesLed: usesLed, contrast: contrast, placement: placement,
                               cellWidth: cellWidth, cellHeight: cellHeight, columns: columns, rows: rows,
                               width: width, height: height)
        let sample = Sample(columns: columns, rows: rows, pixels: pixels)
        if cache.count > 12 { cache.removeAll() }
        cache[key] = sample
        return sample
    }

    private static func rasterize(line: LCDReadout, usesLed: Bool, contrast: DisplayContrast, placement: Placement,
                                  cellWidth: CGFloat, cellHeight: CGFloat, columns: Int, rows: Int,
                                  width: Int, height: Int) -> [UInt8] {
        guard let full = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                   bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
        full.translateBy(x: 0, y: CGFloat(height))
        full.scaleBy(x: 1, y: -1)
        full.interpolationQuality = .high
        full.setFillColor((usesLed ? CGColor(red: 48 / 255, green: 16 / 255, blue: 19 / 255, alpha: 1)
                           : CGColor(red: 116 / 255, green: 128 / 255, blue: 110 / 255, alpha: 1)))
        full.fill(CGRect(x: 0, y: 0, width: width, height: height))
        UIGraphicsPushContext(full)
        let includeFaint = contrast.inactiveOpacity >= 0.9
        for index in line.cells.indices {
            let cell = line.cells[index]
            let origin = CGPoint(x: CGFloat(index) * cellWidth - placement.left, y: -placement.top)
            let glyph = CGRect(x: origin.x, y: origin.y, width: cellWidth * 35 / 43, height: cellHeight)
            if includeFaint {
                draw(usesLed ? "led_ghost_segments" : "ghost_segments", in: glyph)
            }
            if cell.glyph != .blank {
                draw((usesLed ? "led_" : "") + "active_" + DigitCell.imageName(cell.glyph), in: glyph)
            }
            if cell.dot || (usesLed && includeFaint) {
                let dot = usesLed ? (cell.dot ? "led_active_dot" : "led_dot_none") : "dot"
                let dotSize = CGSize(width: cellWidth * 10 / 43, height: cellHeight * 8 / 53)
                let center = CGPoint(x: origin.x + cellWidth * 36 / 43, y: origin.y + cellHeight * 49 / 53)
                draw(dot, in: CGRect(x: center.x - dotSize.width / 2, y: center.y - dotSize.height / 2,
                                     width: dotSize.width, height: dotSize.height))
            }
        }
        UIGraphicsPopContext()
        guard let picture = full.makeImage() else { return [] }
        var pixels = [UInt8](repeating: 0, count: columns * rows * 4)
        pixels.withUnsafeMutableBytes { buffer in
            guard let small = CGContext(
                data: buffer.baseAddress, width: columns, height: rows, bitsPerComponent: 8,
                bytesPerRow: columns * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            small.interpolationQuality = .high
            small.translateBy(x: 0, y: CGFloat(rows))
            small.scaleBy(x: 1, y: -1)
            small.draw(picture, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        }
        return pixels
    }

    private static func draw(_ name: String, in rect: CGRect) {
        UIImage(named: name)?.draw(in: rect)
    }
}

/// Vector digits are rasterized once per pixel size. Drawing them again as live
/// SVGs, one shadow per cell, was most of a keystroke on an older watch.
private enum LCDSpriteCache {
    private struct Key: Hashable {
        var name: String
        var width: Int
        var height: Int
        var glow: Int
    }

    private static var images: [Key: CGImage] = [:]
    private static var prepared: Set<Key> = []
    private static let glowColor = UIColor(red: 1, green: 56 / 255, blue: 46 / 255, alpha: 1)

    static func image(named name: String, size: CGSize, scale: CGFloat, glowRadius: CGFloat = 0, glowAlpha: CGFloat = 0) -> CGImage? {
        let width = max(1, Int((size.width * scale).rounded()))
        let height = max(1, Int((size.height * scale).rounded()))
        let glow = glowRadius > 0 && glowAlpha > 0
            ? Int((glowRadius * scale * 100).rounded()) + Int((glowAlpha * 1000).rounded()) << 12
            : 0
        let key = Key(name: name, width: width, height: height, glow: glow)
        if let cached = images[key] { return cached }
        guard let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        if glow > 0 {
            ctx.setShadow(offset: .zero, blur: glowRadius * scale,
                          color: glowColor.withAlphaComponent(glowAlpha).cgColor)
        }
        UIGraphicsPushContext(ctx)
        UIImage(named: name)?.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
        UIGraphicsPopContext()
        let rendered = ctx.makeImage()
        if let rendered {
            if images.count > 180 { images.removeAll() }
            images[key] = rendered
        }
        return rendered
    }

    static func draw(_ line: LCDReadout, in context: GraphicsContext, cellWidth: CGFloat, cellHeight: CGFloat,
                     usesLed: Bool, contrast: DisplayContrast, scale: CGFloat, includeDots: Bool = true) {
        let glyphSize = CGSize(width: cellWidth * 35 / 43, height: cellHeight)
        let glowRadius = usesLed ? cellHeight * 0.025 : 0
        let glowAlpha = CGFloat(contrast.glowOpacity)
        prepareDigits(glyphSize: glyphSize, scale: scale, usesLed: usesLed, glowRadius: glowRadius, glowAlpha: glowAlpha)
        let prefix = usesLed ? "led_" : ""
        for (index, cell) in line.cells.enumerated() {
            let origin = CGPoint(x: CGFloat(index) * cellWidth, y: 0)
            let glyphRect = CGRect(origin: origin, size: glyphSize)
            if contrast.inactiveOpacity > 0,
               let ghost = image(named: prefix + "ghost_segments", size: glyphSize, scale: scale) {
                var faded = context
                faded.opacity = contrast.inactiveOpacity
                faded.draw(Image(decorative: ghost, scale: scale), in: glyphRect)
            }
            if cell.glyph != .blank,
               let active = image(named: prefix + "active_" + DigitCell.imageName(cell.glyph),
                                  size: glyphSize, scale: scale, glowRadius: glowRadius, glowAlpha: glowAlpha) {
                context.draw(Image(decorative: active, scale: scale), in: glyphRect)
            }
            if includeDots && (cell.dot || usesLed) {
                let dotName = usesLed ? (cell.dot ? "led_active_dot" : "led_dot_none") : "dot"
                let dotSize = CGSize(width: cellWidth * 10 / 43, height: cellHeight * 8 / 53)
                let dotRect = CGRect(x: origin.x + cellWidth * 36 / 43 - dotSize.width / 2,
                                     y: origin.y + cellHeight * 49 / 53 - dotSize.height / 2,
                                     width: dotSize.width, height: dotSize.height)
                if let dot = image(named: dotName, size: dotSize, scale: scale,
                                   glowRadius: cell.dot ? glowRadius : 0, glowAlpha: cell.dot ? glowAlpha : 0) {
                    var layer = context
                    layer.opacity = cell.dot ? 1 : contrast.inactiveOpacity
                    layer.draw(Image(decorative: dot, scale: scale), in: dotRect)
                }
            }
        }
    }

    private static func prepareDigits(glyphSize: CGSize, scale: CGFloat, usesLed: Bool, glowRadius: CGFloat, glowAlpha: CGFloat) {
        let marker = Key(name: usesLed ? "led" : "lcd",
                         width: max(1, Int((glyphSize.width * scale).rounded())),
                         height: max(1, Int((glyphSize.height * scale).rounded())),
                         glow: glowRadius > 0 ? 1 : 0)
        guard prepared.insert(marker).inserted else { return }
        let prefix = usesLed ? "led_" : ""
        _ = image(named: prefix + "ghost_segments", size: glyphSize, scale: scale)
        for digit in 0...9 {
            _ = image(named: prefix + "active_display\(digit)", size: glyphSize, scale: scale,
                      glowRadius: glowRadius, glowAlpha: glowAlpha)
        }
        for suffix in ["neg", "e", "n", "r", "f", "o", "i"] {
            _ = image(named: prefix + "active_display_\(suffix)", size: glyphSize, scale: scale,
                      glowRadius: glowRadius, glowAlpha: glowAlpha)
        }
    }
}

private struct DigitCell: View {
    let cell: LCDCell
    let usesLed: Bool
    let contrast: DisplayContrast
    var width: CGFloat
    var height: CGFloat
    var segmentsOnly = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { context, _ in
            if !segmentsOnly {
                context.fill(Path(CGRect(x: 0, y: 0, width: width, height: height)),
                             with: .color(usesLed ? Theme.led : Theme.lcd))
            }
            var line = LCDReadout()
            var shown = cell
            if segmentsOnly { shown.dot = false }
            line.cells = [shown]
            LCDSpriteCache.draw(line, in: context, cellWidth: width, cellHeight: height,
                                usesLed: usesLed, contrast: contrast, scale: displayScale,
                                includeDots: !segmentsOnly)
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }

    fileprivate static func imageName(_ glyph: LCDCell.Glyph) -> String {
        switch glyph {
        case .blank:
            return "display_none"
        case .minus:
            return "display_neg"
        case .digit(let character):
            return "display\(character)"
        case .letter(let character):
            return "display_\(character)"
        }
    }
}

/// Reads the hold flag itself, so all eights appear while the finger is still down.
private struct StopwatchDigits: View {
    @ObservedObject var clock: StopwatchClock
    @State private var now = StopwatchClock.now
    var fallback: LCDReadout
    var censored: Bool
    var usesLed: Bool
    var contrast: DisplayContrast
    var cellWidth: CGFloat
    var cellHeight: CGFloat
    var scale: CGFloat

    var body: some View {
        digits(now: now)
            .task(id: clock.running) {
                guard clock.running else { return }
                while !Task.isCancelled && clock.running {
                    now = StopwatchClock.now
                    do { try await Task.sleep(for: .milliseconds(33)) }
                    catch { return }
                }
            }
    }

    private func digits(now: TimeInterval) -> some View {
        let seconds = clock.elapsed(now: now)
        let line = clock.ready ? LCDView.stopwatchReadyReadout : seconds.map(LCDView.stopwatchReadout) ?? fallback
        let hide = censored && !clock.ready && seconds == nil
        return LCDView.digitCanvas(line, cellWidth: cellWidth, cellHeight: cellHeight,
                                   usesLed: usesLed, contrast: contrast, scale: scale)
            .frame(width: cellWidth * CGFloat(fallback.cells.count), height: cellHeight)
            .overlay(alignment: .topLeading) {
                if hide, let placement = CensorMosaic.placement(for: line, cellWidth: cellWidth, cellHeight: cellHeight) {
                    CensorMosaic(line: line, usesLed: usesLed, contrast: contrast, placement: placement,
                                 cellWidth: cellWidth, cellHeight: cellHeight)
                        .frame(width: placement.width, height: placement.height)
                        .offset(x: placement.left, y: placement.top)
                }
            }
            .accessibilityHidden(hide)
    }
}

/// The wiki face mark, drawn as the same dark LCD ink, with the empty cells left visible.
struct FacePortraitView: View {
    var usesLed = false
    var onHowdy: () -> Void
    var onClose: () -> Void
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geometry in
            let frame = geometry.frame(in: .global)
            let pitchInPixels = PortraitRaster.pitch(size: geometry.size, scale: displayScale)
            let pitch = CGFloat(pitchInPixels) / displayScale
            let width = CGFloat(PortraitRaster.columns) * pitch
            let height = CGFloat(FaceBits.side) * pitch
            // Snap the bitmap origin to the device pixel grid.
            let centerX = frame.minX + (geometry.size.width - width) / 2
            let centerY = frame.minY + (geometry.size.height - height) / 2
            let x = (centerX * displayScale).rounded() / displayScale - frame.minX
            let y = (centerY * displayScale).rounded() / displayScale - frame.minY
            ZStack(alignment: .topLeading) {
                Color.clear
                if let bitmap = PortraitRaster.bitmap(pitch: pitchInPixels, usesLed: usesLed) {
                    Image(decorative: bitmap, scale: displayScale)
                        .interpolation(.none)
                        .offset(x: x, y: y)
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                let bubble = CGRect(x: x + 56 * pitch, y: y + 45 * pitch, width: 45 * pitch, height: 17 * pitch)
                if bubble.contains(tap.location) { onHowdy() } else { onClose() }
            })
        }
        .accessibilityLabel("Portrait saying Howdy!")
        .accessibilityAction(named: "Play Outpost", onHowdy)
        .accessibilityAction(named: "Close portrait", onClose)
    }
}

// NSCache supports concurrent lookup and insertion from preparation and display.
enum PortraitRaster {
    static let columns = 100
    private static let bitmaps: NSCache<NSNumber, CGImage> = {
        let cache = NSCache<NSNumber, CGImage>()
        cache.totalCostLimit = 8 * 1024 * 1024
        return cache
    }()

    static func pitch(size: CGSize, scale: CGFloat) -> Int {
        let fit = min(size.width * 0.96 / CGFloat(columns), size.height / CGFloat(FaceBits.side))
        return max(1, Int((fit * scale).rounded(.down)))
    }

    static func cacheKey(size: CGSize, scale: CGFloat, usesLed: Bool) -> Int {
        pitch(size: size, scale: scale) * 2 + (usesLed ? 1 : 0)
    }

    static func prepare(size: CGSize, scale: CGFloat, usesLed: Bool) {
        _ = bitmap(pitch: pitch(size: size, scale: scale), usesLed: usesLed)
    }

    static func bitmap(pitch: Int, usesLed: Bool) -> CGImage? {
        let key = NSNumber(value: pitch * 2 + (usesLed ? 1 : 0))
        if let cached = bitmaps.object(forKey: key) { return cached }
        let palette: [UInt32] = usesLed
            ? [0x391417, 0xdc514a, 0x702326, 0xff382e, 0x301013]
            : [0x697561, 0x414839, 0x171b15, 0x171b15, 0x747f6e]
        let rows = FaceBits.side
        let width = columns * pitch, height = rows * pitch
        let side = max(1, pitch - 1)
        let colors = palette.map { rgb in
            UInt32(0xFF000000 | (rgb & 0xFF00) | ((rgb & 0xFF) << 16) | (rgb >> 16)).littleEndian
        }
        let levels = FaceBits.levels
        var pixels = [UInt32](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            for row in 0..<rows {
                for column in 0..<columns {
                    let level = column < rows ? min(Int(levels[row * rows + column]), 2) : 0
                    let speechRow = row - 46, speechColumn = column - 57
                    let symbol = speech.indices.contains(speechRow) && speech[speechRow].indices.contains(speechColumn)
                        ? speech[speechRow][speechColumn] : 0
                    let color = colors[symbol == 35 ? 3 : symbol == 43 ? 4 : level]
                    for y in 0..<side {
                        let start = (row * pitch + y) * width + column * pitch
                        (base + start).update(repeating: color, count: side)
                    }
                }
            }
        }
        let bytes = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: bytes as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: colorSpace,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        bitmaps.setObject(image, forKey: key, cost: bytes.count)
        return image
    }

    // '#' is bubble ink, '+' is lettering, and '.' leaves the portrait visible.
    private static let speech = [
        "...........#########################...",
        ".........#############################.",
        "........###############################",
        "........###+##+###############+######+#",
        "........###+##+###############+######+#",
        "........###+##+##++##+###+##+++#+##+#+#",
        "......#####++++#+##+#+#+#+#+##+#+##+#+#",
        "....#######+##+#+##+#+#+#+#+##+#+##+#+#",
        "###########+##+#+##+#+#+#+#+##+##+++###",
        "...########+##+##++###+#+###+++####+#+#",
        "......##########################+++####",
        "........###############################",
        "........###############################",
        ".........#############################.",
        "...........#########################..."
    ].map { Array($0.utf8) }

}

private enum FaceBits {
    static let side = 80
    /// Two bits per pixel, row-major. 0 is an unlit cell, 1 is the face, 2 is the ink.
    static let packed = "AAAAAAAAAAAAKAAqAAAAAAAAAAAAAAAAAAAAAAKqqqqgAAAAAAAAAAAAAAAAAAAAKqqqqqgAAAAAAAAAAAAAAAAAAAKqqqqqqgAAAAAAAAAAAAAAAAAAqqqqqqqqgAAAAAAAAAAAAAAAACqqqqqqqqogAAAAAAAAAAAAAAACqqqqqqqqqqgAAAAAAAAAAAAAAAqqqqqqqqqqqgAAAAAAAAAAAAAACqqqqqqqqqqqgAAAAAAAAAAAAAAqqqqqqqqqqqqgAAAAAAAAAAAAACqqqqqqqqqqqqgAAAAAAAAAAAAAqqqqqqlZqqqqqgAAAAAAAAAAAACqqqqqVVVaqqqqAAAAAAAAAAAAAKqqqpVVVVVqqqqgAAAAAAAAAAACqqqpVVVVVVaqqqAAAAAAAAAAAAqqqpVVVVVVVWqqqAAAAAAAAAAAKqqqVVVVVVVVWqqqAAAAAAAAAAAqqqpVVVVVVVVWqqgAAAAAAAAAACqqqlVVVVVVVVaqqgAAAAAAAAAAqqqpVVVVVVVVVaqqAAAAAAAAAACqqqVVVVVVVVVVqqoAAAAAAAAAAKqqpVVVVVVVVVVqqgAAAAAAAAAAqqqVVVVVVVVVVWqqAAAAAAAAAACqqpVVVVVVVVVVaqgAAAAAAAAAAKqqpVVVVVVVVVVaqAAAAAAAAAAAKqqlVVVVVVVVVVqoAAAAAAAAAAAqqqVVVVVVVVVVWqAAAAAAAAAAACqqqVVVVVVVVVVaqAAAAAAAAAAACqqlVVVVVVVVVVqoAAAAAAAAAAAKqqlVValVVVVVWqAAAAAAAAAAAAqqqlVqqVVWqVVaoAAAAAAAAAAAKqqWWqqpVVaqqVqgAAAAAAAAAAAKqqmqqqlVVqqqWqAAAAAAAAAAAAqqlqpVWpVaWpqaoAAAAAAAAAAACqqaqlZWlWlZVqqgAAAAAAAAAAAKqlaqqqWlWqqmlqAAAAAAAAAAAAqqVqqqaaVaqqqWoAAAAAAAAAAACqpVqmlVpVVaWlaAAAAAAAAAAAAKqlVqqVWVVWpqVoAAAAAAAAAAACqqVWVVVVVVVVVWgAAAAAAAAAAAKqqVWVVVVVVVVVaAAAAAAAAAAAAqqpVVVVVVVVVVVoAAAAAAAAAAACqqlVVVVVVVVVVWgAAAAAAAAAAACqqVVVVWVVVVVVYAAAAAAAAAAAAKqpVVVVlVVZVVVgAAAAAAAAAAAAmqpVVVWWlVZVVWAAAAAAAAAAAACaqlVVVZqlplVVYAAAAAAAAAAAAAqqVVVVqqqllVVgAAAAAAAAAAAAJqpVVVWqqqVVVWAAAAAAAAAAAAAKqpVVVqqqqWVVYAAAAAAAAAAAAAKqqVVaqqqqmVVgAAAAAAAAAAAAAqqlVmqqVaqpVaAAAAAAAAAAAAACqqlWqqlWqqpWoAAAAAAAAAAAAACqqVaqqqlaqlaAAAAAAAAAAAAAAqqpVqqlVVWpVoAAAAAAAAAAAAAAqqlWqpVVVWVagAAAAAAAAAAAAACqqVWqqqqpVVoAAAAAAAAAAAAAAKqqlVaqqqlZWgAAAAAAAAAAAAAAKqqVWaqWqZlqAAAAAAAAAAAAAAAKqqaZWZWWVqgAAAAAAAAAAAAAACqqqqpqpVqqqAAAAAAAAAAAAACqqqqqqqmqqqqgAAAAAAAAAAAAAKqqqqqqqqqmqoAAAAAAAAAAAAAAKqqqqqqqqmaqgAAAAAAAAAAAAAAKqqqqqqqqqqoAAAAAAAAAAAAAAAKqqqqqqqqqqAAAAAAAAAAAAAAAAKqqqqqqqqqgAAAAAAAAAAAAAAAAKqqqqqqqqqAAAAAAAAAAAAAAAAAKqqqqqqqqoAAAAAAAAAAAAAAAAAKqqqqqqqqAAAAAAAAAAAAAAAAAAKqqqqqqqoAAAAAAAAAAAAAAAAAAKqqqqqqqgAAAAAAAAAAAAAAAAAAKqqqqqZoAAAAAAAAAAAAAAAAAAAKqqqqlZgAAAAAAAAAAAAAAAAAAAKqqqqmaAAAAAAAAAAAAAAAAAAAAKqVqqagAAAAAAAAAAAAAAAAAAAAKlVWqpYAAAAAAAAAAAAAAAAAAAAJVVWVmgAAAAAAAAAAAAAAAAAAAAJVVVVWAAAAAAAAAAAAAAAAAAAAAKVVVVYAAAAAAAAAA=="

    static let levels: [UInt8] = {
        let data = Data(base64Encoded: packed) ?? Data()
        var out = [UInt8](repeating: 0, count: side * side)
        let limit = min(out.count, data.count * 4)
        for index in 0..<limit {
            let byte = data[data.index(data.startIndex, offsetBy: index / 4)]
            let shift = UInt8((3 - (index % 4)) * 2)
            out[index] = (byte >> shift) & 3
        }
        return out
    }()

}

/// A small original maze with geometric target drones.
struct OutpostGameView: View {
    let usesLed: Bool
    let isActive: Bool
    let hasDiscoveredPrize: Bool
    var onFindPrize: () -> Void
    var onExit: () -> Void
    @Environment(\.displayScale) private var displayScale
    @State private var player = CGPoint(x: 6.5, y: 1.5)
    @State private var heading = 0.0
    @State private var activeTargets: Set<Int> = [0, 1, 2]
    @State private var shotUntil = Date.distantPast
    @State private var walking = false
    @State private var firstPrizeVisit = false
    @State private var showingPrize = false
    @State private var showingStopwatchInstructions = false
    @State private var prizeStarted = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var backElapsed: Double?
    @State private var backHeading = 0.0
    @State private var creditScroll = 0
    @State private var readableCreditTicks = 0
    @GestureState private var touching = false
    @State private var dragAxis: DragAxis?
    @State private var dragX: CGFloat = 0
    @Environment(\.scenePhase) private var scenePhase

    private enum DragAxis { case turn, travel }

    private static let map = [
        "##############",
        "#............#",
        "#.#..#..##...#",
        "#............#",
        "#..#.#.#.....#",
        "#........#...#",
        "##############"
    ]
    private static let targets = [
        CGPoint(x: 11.5, y: 1.5), CGPoint(x: 9.5, y: 3.5), CGPoint(x: 2.5, y: 1.5),
        CGPoint(x: 7.5, y: 5.5), CGPoint(x: 7.5, y: 1.5), CGPoint(x: 6.5, y: 3.5),
        CGPoint(x: 10.5, y: 2.5), CGPoint(x: 12.5, y: 3.5), CGPoint(x: 8.5, y: 4.5),
        CGPoint(x: 1.5, y: 5.5), CGPoint(x: 3.5, y: 3.5)
    ]
    private static let creditsCenter = CGPoint(x: 11.5, y: 6)
    private static let creditsLeft = 10.15
    private static let creditsRight = 12.85

    private static let trophyDoorDigits = [
        "11111   11111",
        "00001   00001",
        "00010   00010",
        "00100   00100",
        "01000   01000"
    ].map { Array($0.utf8) }

    var body: some View {
        VStack(spacing: 3) {
            if !showingPrize || showingStopwatchInstructions {
                HStack {
                    Spacer()
                    Button(showingStopwatchInstructions ? "Close" : "Exit") {
                        if showingStopwatchInstructions {
                            showingStopwatchInstructions = false
                            showingPrize = false
                        } else {
                            onExit()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                }
            }
            if showingStopwatchInstructions {
                VStack(spacing: 10) {
                    Text("RetroRPN Stopwatch Unlocked!")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text("Hold the calculator display, then release to start.")
                    Text("Tap anywhere to stop.")
                }
                .font(.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if showingPrize {
                TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion || scenePhase != .active)) { timeline in
                    Canvas { context, size in
                        let angle = reduceMotion ? -0.35 : timeline.date.timeIntervalSince(prizeStarted) - 0.35
                        drawOutpostRaster(in: context, size: size, displayScale: displayScale) { layer, scale, x, y in
                            if let frame = HP01Prize.frame(angle: angle, usesLed: usesLed) {
                                layer.draw(Image(decorative: frame, scale: 1).interpolation(.none),
                                           in: CGRect(x: x, y: y, width: 72 * scale, height: 54 * scale))
                            }
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { showingStopwatchInstructions = true }
                .accessibilityLabel("HP-01 calculator watch")
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Opens stopwatch instructions")
                .accessibilityAction { showingStopwatchInstructions = true }
                Text("You found the HP-01!")
                    .accessibilityAddTraits(.isHeader)
            } else {
                Canvas { context, size in
                    draw(in: context, size: size, firing: shotUntil > Date())
                    if readingCredits { drawReadableCredits(in: context, size: size) }
                }
                .task(id: shotUntil) {
                    guard isActive && shotUntil > Date() else { return }
                    try? await Task.sleep(for: .milliseconds(130))
                    if !Task.isCancelled { shotUntil = .distantPast }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($touching) { _, active, _ in active = true }
                        .onChanged { gesture in
                            let dx = gesture.translation.width
                            let dy = gesture.translation.height
                            if dragAxis == nil && hypot(dx, dy) >= 8 {
                                dragAxis = abs(dx) > abs(dy) ? .turn : .travel
                            }
                            if dragAxis == .turn {
                                heading += Double(dx - dragX) * 0.022
                                dragX = dx
                            }
                        }
                        .onEnded { gesture in
                            let dx = gesture.translation.width
                            let dy = gesture.translation.height
                            if dragAxis == .turn { heading += Double(dx - dragX) * 0.022 }
                            else if dragAxis == .travel || (hypot(dx, dy) >= 8 && abs(dy) >= abs(dx)) {
                                if dy < 0 { startWalking() }
                                else if dy > 0 { stopOrStepBack() }
                            } else if hypot(dx, dy) < 8 { fire() }
                            resetDrag()
                        }
                )
                .onChange(of: touching) { _, active in
                    if !active {
                        Task { @MainActor in
                            await Task.yield()
                            if !touching { resetDrag() }
                        }
                    }
                }
                .task(id: isActive && moving && scenePhase == .active) {
                    guard isActive && moving && scenePhase == .active else { return }
                    let clock = ContinuousClock()
                    var previous = clock.now
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .milliseconds(33))
                        guard !Task.isCancelled else { return }
                        let now = clock.now
                        let elapsed = previous.duration(to: now).components
                        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
                        advanceMovement(min(seconds, 0.07))
                        if !moving { return }
                        previous = now
                    }
                }
                .onChange(of: readingCredits) { _, _ in readableCreditTicks = 0 }
                .task(id: isActive && scenePhase == .active && nearCredits) {
                    guard isActive && scenePhase == .active && nearCredits else { return }
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .milliseconds(55))
                        if !Task.isCancelled {
                            creditScroll = (creditScroll + 1) % OutpostCreditsTexture.wall.height
                            if readingCredits { readableCreditTicks += 1 }
                        }
                    }
                }
                .accessibilityLabel(nearCredits ? "Outpost target range near the credits wall" : "Outpost target range")
                .accessibilityAction(named: "Fire", fire)
                .accessibilityAction(named: "Turn left") { heading -= .pi / 5 }
                .accessibilityAction(named: "Turn right") { heading += .pi / 5 }
                .accessibilityAction(named: "Start walking", startWalking)
                .accessibilityAction(named: "Stop or step back", stopOrStepBack)
                Text("Swipe to move · Tap to fire")
                    .lineLimit(1).minimumScaleFactor(0.65)
            }
        }
        .task(id: isActive && !showingPrize && activeTargets.count < 3 && scenePhase == .active) {
            guard isActive && !showingPrize && activeTargets.count < 3 && scenePhase == .active else { return }
            while activeTargets.count < 3 && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                let available = Self.targets.indices.filter {
                    !activeTargets.contains($0) && bearing(to: Self.targets[$0]).distance > 1.2
                }
                if let next = available.randomElement() { activeTargets.insert(next) }
            }
        }
        .font(.caption2)
        .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
        .padding(.horizontal, 5)
        .padding(.top, 3)
        .padding(.bottom, 9)
        .background(usesLed ? Theme.led : Theme.lcd)
    }

    private var readingCredits: Bool {
        let panel = bearing(to: Self.creditsCenter)
        return !moving && panel.distance < 2.5 && abs(panel.offset) < 0.30 &&
            abs(player.x - Self.creditsCenter.x) < 1.05 && panel.distance <= ray(heading + panel.offset) + 0.05
    }

    private func drawReadableCredits(in context: GraphicsContext, size: CGSize) {
        let width = size.width * 0.97
        let height = min(size.height * 0.82, 138)
        let rect = CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
        let background = usesLed ? Theme.led : Theme.lcd
        let ink = usesLed ? Theme.ledCredit : Theme.credit
        let outline = Path(rect)
        context.fill(outline, with: .color(background))
        context.stroke(Path(rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(ink.opacity(0.65)), lineWidth: 1)
        let rows = OutpostCreditsTexture.rows
        let rowHeight = 16.0
        let cycle = height + Double(rows.count) * rowHeight
        let scroll = (Double(readableCreditTicks) * 1.92).truncatingRemainder(dividingBy: cycle)
        let start = rect.maxY + rowHeight / 2 - scroll
        var clipped = context
        clipped.clip(to: Path(rect.insetBy(dx: 4, dy: 4)))
        let first = max(0, Int(floor((rect.minY - start) / rowHeight)))
        let end = min(rows.count, Int(ceil((rect.maxY - start) / rowHeight)) + 1)
        guard first < end else { return }
        for row in first..<end where !rows[row].isEmpty {
            let line = rows[row]
            let maxSize: CGFloat = line.hasPrefix("(") && line.hasSuffix(")") ? 10 : 12
            let fontSize = min(maxSize, (width - 10) / (CGFloat(line.count) * 0.63))
            let text = Text(line)
                .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                .foregroundStyle(ink)
            let y = start + Double(row) * rowHeight
            clipped.draw(text, at: CGPoint(x: rect.midX, y: y))
        }
    }

    private var nearCredits: Bool {
        let panel = bearing(to: Self.creditsCenter)
        return panel.distance < 4 && abs(panel.offset) < 0.9
    }

    private func resetDrag() {
        dragAxis = nil
        dragX = 0
    }

    private var moving: Bool { walking || backElapsed != nil }

    private func startWalking() {
        backElapsed = nil
        walking = true
    }

    private func stopOrStepBack() {
        if moving {
            walking = false
            backElapsed = nil
        } else {
            backHeading = heading
            backElapsed = 0
        }
    }

    private func advanceMovement(_ seconds: Double) {
        if walking {
            if !move(seconds * 1.2) { walking = false }
        } else if let elapsed = backElapsed {
            let duration = 0.4
            let next = min(duration, elapsed + seconds)
            func distance(_ time: Double) -> Double {
                0.65 * (1 - pow(1 - time / duration, 2))
            }
            let moved = move(distance(elapsed) - distance(next), direction: backHeading)
            backElapsed = moved && next < duration ? next : nil
        }
    }

    private func move(_ distance: Double, direction: Double? = nil) -> Bool {
        let previous = player
        let distance = min(2, max(-2, distance))
        let steps = max(1, Int(ceil(abs(distance) / 0.05)))
        let dx = cos(direction ?? heading) * distance / Double(steps)
        let dy = sin(direction ?? heading) * distance / Double(steps)
        for _ in 0..<steps {
            if !Self.wall(player.x + dx, player.y) { player.x += dx }
            if !Self.wall(player.x, player.y + dy) { player.y += dy }
        }
        return hypot(player.x - previous.x, player.y - previous.y) > 0.0001
    }

    private func bearing(to point: CGPoint) -> (distance: Double, offset: Double) {
        let dx = Double(point.x - player.x), dy = Double(point.y - player.y)
        let angle = atan2(dy, dx) - heading
        return (hypot(dx, dy), atan2(sin(angle), cos(angle)))
    }

    private func fire() {
        walking = false
        backElapsed = nil
        shotUntil = Date().addingTimeInterval(0.13)
        let reachable = activeTargets.filter { index in
            let target = bearing(to: Self.targets[index])
            return abs(target.offset) < atan2(0.30, target.distance) &&
                target.distance < ray(heading + target.offset)
        }
        let nearest = reachable.min { bearing(to: Self.targets[$0]).distance < bearing(to: Self.targets[$1]).distance }
        let droneDistance = nearest.map { bearing(to: Self.targets[$0]).distance } ?? .infinity
        let panel = trophyDoorDistance(heading)
        if panel <= 4, panel < droneDistance, abs(panel - ray(heading)) <= 0.05 {
            firstPrizeVisit = !hasDiscoveredPrize
            if firstPrizeVisit { onFindPrize() }
            prizeStarted = Date()
            showingPrize = true
        } else if let nearest {
            activeTargets.remove(nearest)
        }
    }

    // The west wall at the end of the southwest passage.
    private func trophyDoorDistance(_ direction: Double) -> Double {
        let west = cos(direction)
        guard west < 0 else { return .infinity }
        let distance = (1 - Double(player.x)) / west
        let hitY = Double(player.y) + sin(direction) * distance
        return (5.08...5.92).contains(hitY) ? distance : .infinity
    }

    private static func wall(_ x: CGFloat, _ y: CGFloat) -> Bool {
        let row = Int(floor(y)), column = Int(floor(x))
        guard map.indices.contains(row), column >= 0, column < map[row].count else { return true }
        return map[row][map[row].index(map[row].startIndex, offsetBy: column)] == "#"
    }

    private func ray(_ angle: Double) -> Double {
        let dx = cos(angle), dy = sin(angle)
        var distance = 0.04
        while distance < 14 && !Self.wall(player.x + dx * distance, player.y + dy * distance) {
            distance += 0.04
        }
        return distance
    }

    private func draw(in context: GraphicsContext, size: CGSize, firing: Bool) {
        drawOutpostRaster(in: context, size: size, displayScale: displayScale) { layer, scale, x, y in
            drawPixels(in: layer, width: 72, height: 54, scale: scale, ox: x, oy: y, firing: firing)
        }
    }

    private func drawPixels(in context: GraphicsContext, width: Double, height: Double,
                            scale: Double, ox: Double, oy: Double, firing: Bool) {
        func fill(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
            let x0 = max(0, x.rounded()), y0 = max(0, y.rounded())
            let x1 = min(width, x.rounded() + max(1, w.rounded()))
            let y1 = min(height, y.rounded() + max(1, h.rounded()))
            guard x1 > x0, y1 > y0 else { return }
            let cell = CGRect(x: ox + x0 * scale, y: oy + y0 * scale,
                              width: (x1 - x0) * scale, height: (y1 - y0) * scale)
            context.fill(Path(cell), with: .color(color), style: FillStyle(antialiased: false))
        }
        let colors = usesLed
            ? [Color(red: 0.16, green: 0.04, blue: 0.06), Theme.led, Color(red: 0.36, green: 0.08, blue: 0.1),
               Color(red: 0.60, green: 0.12, blue: 0.13), Color(red: 0.76, green: 0.16, blue: 0.16), Theme.ledCredit]
            : [Theme.lcd, Color(red: 0.40, green: 0.45, blue: 0.36), Color(red: 0.33, green: 0.38, blue: 0.29),
               Color(red: 0.25, green: 0.29, blue: 0.22), Color(red: 0.17, green: 0.21, blue: 0.15), Theme.credit]
        let horizon = height * 0.5
        fill(0, 0, width, horizon, colors[0])
        fill(0, horizon, width, horizon, colors[1])
        let field = 1.1
        let focal = width / (2 * tan(field / 2))
        let columns = 72
        var depths: [Double] = []
        for column in 0..<columns {
            let offset = atan((Double(column) + 0.5 - Double(columns) / 2) * width / Double(columns) / focal)
            let direction = heading + offset
            let measured = ray(direction)
            let depth = max(0.06, measured * cos(offset))
            depths.append(depth)
            let wallHeight = min(height * 2, focal / depth)
            let shade = depth < 2.5 ? 4 : depth < 5 ? 3 : 2
            fill(Double(column) * width / Double(columns), horizon - wallHeight / 2,
                 ceil(width / Double(columns)), wallHeight, colors[shade])

            let secret = trophyDoorDistance(direction)
            if abs(secret - measured) <= 0.05 {
                let panelHeight = focal * 0.36 / depth
                let top = horizon - panelHeight / 2
                let hitY = Double(player.y) + sin(direction) * secret
                let u = Int((5.92 - hitY) / 0.84 * 23)
                for row in max(0, Int(ceil(top)))..<min(Int(height), Int(ceil(top + panelHeight))) {
                    let v = Int((Double(row) - top) / panelHeight * 9)
                    let letters = Self.trophyDoorDigits
                    let textPixel = letters.indices.contains(v - 2) && letters[v - 2].indices.contains(u - 5)
                        && letters[v - 2][u - 5] == 49
                    let lit = v == 0 || v == 8 || u <= 0 || u >= 22 || textPixel
                    fill(Double(column), Double(row), 1, 1, lit ? colors[5] : colors[0])
                }
            }

            // Sample the panel texture at the point where this ray meets the south wall.
            let south = sin(direction)
            guard south > 0 else { continue }
            let surface = (Double(Self.creditsCenter.y) - Double(player.y)) / south
            guard abs(surface - measured) <= 0.05 else { continue }
            let hitX = Double(player.x) + cos(direction) * surface
            guard hitX >= Self.creditsLeft, hitX < Self.creditsRight else { continue }
            let credits = OutpostCreditsTexture.wall
            let panelHeight = focal * 0.88 / max(0.06, surface * cos(offset))
            let top = horizon - panelHeight / 2
            let u = min(credits.width - 1, Int((Self.creditsRight - hitX) / (Self.creditsRight - Self.creditsLeft) * Double(credits.width)))
            let first = max(0, Int(ceil(top)))
            let end = min(Int(height), Int(ceil(top + panelHeight)))
            guard first < end else { continue }
            for row in first..<end {
                let v = (Int((Double(row) - top) * Double(credits.window) / panelHeight) + creditScroll) % credits.height
                fill(Double(column), Double(row), 1, 1, credits.bits[v * credits.width + u] >= 112 ? colors[5] : colors[0])
            }
        }
        let drones = activeTargets
            .map { bearing(to: Self.targets[$0]) }.sorted { $0.distance > $1.distance }
        for drone in drones where abs(drone.offset) < field {
            let depth = max(0.1, drone.distance * cos(drone.offset))
            let center = width / 2 + tan(drone.offset) * focal
            let radius = min(height * 0.36, focal * 0.30 / depth)
            for column in 0..<columns where depth < depths[column] {
                let dx = Double(column) + 0.5 - center
                guard abs(dx) < radius else { continue }
                let first = max(0, Int(floor(horizon - radius)))
                let end = min(Int(height), Int(ceil(horizon + radius)))
                for row in first..<end {
                    let distance = hypot(dx, Double(row) + 0.5 - horizon) / radius
                    guard distance <= 1 else { continue }
                    let ink = distance > 0.81 ? colors[0] : distance > 0.57 || distance < 0.29 ? colors[5] : colors[0]
                    fill(Double(column), Double(row), 1, 1, ink)
                }
            }
        }
        let center = width / 2
        fill(center - 1, horizon - 3, 1, 6, colors[firing ? 5 : 4])
        fill(center - 3, horizon, 5, 1, colors[firing ? 5 : 4])
        fill(center - 4, height - 5, 8, 5, colors[4])
        fill(center - 2, height - (firing ? 10 : 7), 4, 5, colors[firing ? 5 : 3])
    }
}

// Both the maze and the trophy draw on the same integer-scaled fat-pixel grid.
private func drawOutpostRaster(in context: GraphicsContext, size: CGSize, displayScale: CGFloat,
                               draw: (GraphicsContext, Double, Double, Double) -> Void) {
    let width = 72.0, height = 54.0
    let scale = min((Double(size.width) / width * displayScale).rounded(.down),
                    (Double(size.height) / height * displayScale).rounded(.down)) / displayScale
    guard scale > 0 else { return }
    let ox = ((Double(size.width) - width * scale) / 2 * displayScale).rounded() / displayScale
    let oy = ((Double(size.height) - height * scale) / 2 * displayScale).rounded() / displayScale
    context.drawLayer { layer in
        draw(layer, scale, ox, oy)
        let gap = 1 / displayScale
        if scale > gap {
            var grid = Path()
            for column in 1...Int(width) {
                grid.addRect(CGRect(x: ox + Double(column) * scale - gap, y: oy,
                                    width: gap, height: height * scale))
            }
            for row in 1...Int(height) {
                grid.addRect(CGRect(x: ox, y: oy + Double(row) * scale - gap,
                                    width: width * scale, height: gap))
            }
            var eraser = layer
            eraser.blendMode = .destinationOut
            eraser.fill(grid, with: .color(.black), style: FillStyle(antialiased: false))
        }
    }
}

private enum HP01Prize {
    struct Vertex {
        let point: CGPoint
        let depth: Double
    }

    struct Face {
        let vertices: [Vertex]
        let depth: Double
        let color: Int
    }

    static func frame(angle: Double, usesLed: Bool) -> CGImage? {
        guard let raster = CGContext(data: nil, width: 72, height: 54, bitsPerComponent: 8,
                                     bytesPerRow: 72 * 4, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        raster.setShouldAntialias(false)
        raster.translateBy(x: 0, y: 54)
        raster.scaleBy(x: 1, y: -1)
        let cosine = cos(angle), sine = sin(angle)
        let palette: [UInt32] = usesLed
            ? [0x4e1419, 0x862226, 0xb53633, 0xe65b50, 0xff7e6a, 0x280a10, 0xff382e]
            : [0x252b23, 0x3f493b, 0x576451, 0x78886c, 0x9caa8e, 0x20261e, 0xbdcbb1]
        var faces: [Face] = []
        func project(_ point: CGPoint, _ surfaceZ: Double) -> Vertex {
            let z = surfaceZ + 1.35
            let x = Double(point.x), y = Double(point.y)
            let depth = z * cosine - x * sine
            return Vertex(point: CGPoint(x: 36 + 7.6 * (x * cosine + z * sine),
                                         y: 27 + 7.6 * (y + depth * 0.16)), depth: depth)
        }
        func paint(_ vertices: [Vertex], _ color: Int) {
            let rgb = palette[color]
            raster.setFillColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                                blue: CGFloat(rgb & 255) / 255, alpha: 1)
            raster.beginPath()
            raster.addLines(between: vertices.map(\.point))
            raster.closePath()
            raster.fillPath()
        }
        func prism(_ far: [Vertex], _ near: [Vertex], _ face: Int, _ edge: Int) {
            func emit(_ vertices: [Vertex], _ color: Int) {
                let a = vertices[0].point, b = vertices[1].point, c = vertices[2].point
                let area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
                guard area > 0 else { return }
                let depth = vertices.reduce(0) { $0 + $1.depth } / Double(vertices.count)
                faces.append(Face(vertices: vertices, depth: depth, color: color))
            }
            emit(near, face)
            emit(Array(far.reversed()), edge)
            for index in near.indices {
                let next = (index + 1) % near.count
                emit([near[next], near[index], far[index], far[next]], edge)
            }
        }
        func solid(_ outline: [CGPoint], _ back: Double, _ front: Double, _ face: Int, _ edge: Int) {
            prism(outline.map { project($0, back) }, outline.map { project($0, front) }, face, edge)
        }
        func chamfer(_ width: Double, _ height: Double, _ radius: Double, y: Double = 0) -> [CGPoint] {
            let x = width / 2, top = y - height / 2, bottom = y + height / 2
            return [CGPoint(x: -x + radius, y: top), CGPoint(x: x - radius, y: top),
                    CGPoint(x: x, y: top + radius), CGPoint(x: x, y: bottom - radius),
                    CGPoint(x: x - radius, y: bottom), CGPoint(x: -x + radius, y: bottom),
                    CGPoint(x: -x, y: bottom - radius), CGPoint(x: -x, y: top + radius)]
        }
        // The case bridges the open front of an elliptical, linked bracelet.
        let links = 20
        func braceletPoint(_ index: Int, _ side: Double, _ outside: Bool) -> Vertex {
            let angle = 0.44 + (2 * Double.pi - 0.88) * Double(index) / Double(links)
            let taper = max(0, 1 - Double(min(index, links - index)) / 4)
            let x = side * (0.80 + 0.50 * taper)
            let y = (outside ? 3.08 : 2.84) * sin(angle)
            let z = -1.50 + (outside ? 1.68 : 1.44) * cos(angle)
            return project(CGPoint(x: x, y: y), z)
        }
        for link in 0..<links {
            func vertices(_ outside: Bool) -> [Vertex] {
                [braceletPoint(link, -1, outside), braceletPoint(link, 1, outside),
                 braceletPoint(link + 1, 1, outside), braceletPoint(link + 1, -1, outside)]
            }
            prism(vertices(false), vertices(true), link.isMultiple(of: 2) ? 3 : 2, 1)
        }
        solid(chamfer(2.85, 2.96, 0.23), -0.44, 0.19, 3, 1)
        solid(chamfer(2.69, 2.78, 0.18), 0.19, 0.24, 4, 2)
        for face in faces.sorted(by: { $0.depth < $1.depth }) { paint(face.vertices, face.color) }
        guard cosine > 0 else { return raster.makeImage() }

        // The face markings are printed on the same plane so they stay visible as it turns.
        func face(_ outline: [CGPoint], _ color: Int) {
            paint(outline.map { project($0, 0.245) }, color)
        }
        func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ color: Int) {
            face([CGPoint(x: x, y: y), CGPoint(x: x + width, y: y), CGPoint(x: x + width, y: y + height),
                  CGPoint(x: x, y: y + height)], color)
        }
        face(chamfer(2.55, 2.65, 0.17), 5)
        face(chamfer(2.36, 0.60, 0.12, y: -0.87), 0)
        let segments = [(0.0, 0.0, 0.17, 0.05), (0.15, 0.03, 0.05, 0.17), (0.15, 0.20, 0.05, 0.17),
                        (0, 0.35, 0.17, 0.05), (-0.02, 0.20, 0.05, 0.17), (-0.02, 0.03, 0.05, 0.17), (0, 0.175, 0.17, 0.05)]
        // 11:34:10, as shown on the reference watch.
        var x = -1.02
        for digit in ["12", "12", ":", "01236", "1256", ":", "12", "012345"] {
            if digit == ":" {
                rect(x, -0.95, 0.055, 0.06, 6)
                rect(x, -0.80, 0.055, 0.06, 6)
                x += 0.12
            } else {
                for index in digit.compactMap(\.wholeNumberValue) {
                    let (dx, dy, width, height) = segments[index]
                    rect(x + dx, -1.08 + dy, width, height, 6)
                }
                x += 0.30
            }
        }
        for dash in 0..<9 { rect(-0.82 + Double(dash) * 0.193, -0.48, 0.083, 0.045, 3) }
        for row in 0..<4 {
            for column in 0..<7 {
                let cx = Double(column - 3) * 0.325, cy = -0.21 + Double(row) * 0.343
                let key = (0..<8).map { corner in
                    let phase = Double(corner) * .pi / 4
                    return CGPoint(x: cx + 0.133 * cos(phase), y: cy + 0.129 * sin(phase))
                }
                face(key, row == 0 || row == 3 ? 3 : 2)
                rect(cx - 0.040, cy - 0.039, 0.080, 0.075, 4)
            }
        }
        return raster.makeImage()
    }
}

private struct OutpostCreditsTexture {
    let width: Int
    let height: Int
    let window = 34
    let bits: [UInt8]

    static let rows = content()

    static let wall: Self = {
        let rows = pixelRows()
        let width = 108, height = rows.count * 10 + 34
        var bits = [UInt8](repeating: 0, count: width * height)
        bits.withUnsafeMutableBytes { buffer in
            guard let graphics = CGContext(data: buffer.baseAddress, width: width, height: height,
                                           bitsPerComponent: 8, bytesPerRow: width,
                                           space: CGColorSpaceCreateDeviceGray(),
                                           bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            graphics.setFillColor(gray: 1, alpha: 1)
            graphics.setShouldAntialias(false)
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Menlo-Bold" as CFString, 9, nil),
                NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
            ]
            for (index, row) in rows.enumerated() where !row.isEmpty {
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: row, attributes: attributes))
                let measure = CTLineGetTypographicBounds(line, nil, nil, nil)
                let scale = min(1, Double(width - 6) / max(1, measure))
                graphics.textMatrix = CGAffineTransform(scaleX: scale, y: 1)
                graphics.textPosition = CGPoint(x: (Double(width) - measure * scale) / 2,
                                                y: Double(height - 10 - index * 10))
                CTLineDraw(line, graphics)
            }
        }
        return Self(width: width, height: height, bits: bits)
    }()

    private static func content() -> [String] {
        guard let url = Bundle.main.url(forResource: "outpost-credits", withExtension: "js"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let start = text.range(of: "const OUTPOST_CREDITS = ")?.upperBound,
              let end = text.lastIndex(of: ";"),
              let sections = (try? JSONSerialization.jsonObject(with: Data(text[start..<end].utf8))) as? [[Any]]
        else { return ["CREDITS"] }
        return ["CREDITS", ""] + sections.flatMap { section -> [String] in
            guard section.count == 2, let heading = section[0] as? String,
                  let entries = section[1] as? [String] else { return [] }
            return (heading.isEmpty ? [] : [heading]) + entries + [""]
        }
    }

    private static func pixelRows() -> [String] {
        rows.flatMap { line -> [String] in
            var lines = [""]
            for word in line.split(separator: " ") {
                let current = lines[lines.count - 1]
                let next = current.isEmpty ? String(word) : current + " " + word
                if !current.isEmpty && next.count > 18 { lines.append(String(word)) }
                else { lines[lines.count - 1] = next }
            }
            return lines
        }
    }
}
