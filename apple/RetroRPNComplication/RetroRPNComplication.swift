import SwiftUI
import WidgetKit

@main
struct RetroRPNComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RetroRPNLauncher", provider: LauncherTimeline()) { _ in
            LauncherView()
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("RetroRPN")
        .description("Open the RetroRPN calculator.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

private struct LauncherTimeline: TimelineProvider {
    struct Entry: TimelineEntry {
        let date: Date
    }

    func placeholder(in context: Context) -> Entry { Entry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [placeholder(in: context)], policy: .never))
    }
}

private struct LauncherView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Label("RetroRPN", systemImage: "calculator")
        case .accessoryRectangular:
            HStack {
                CalculatorMark().frame(width: 34, height: 34)
                    .accessibilityHidden(true)
                Text("RetroRPN").font(.headline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            CalculatorMark()
                .padding(4)
                .accessibilityLabel("RetroRPN calculator")
        }
    }
}

private struct CalculatorMark: View {
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let fullColor = renderingMode == .fullColor
        Canvas { context, size in
            let unit = min(size.width, size.height) / 32
            let origin = CGPoint(x: (size.width - 32 * unit) / 2, y: (size.height - 32 * unit) / 2)
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: origin.x + x * unit, y: origin.y + y * unit, width: w * unit, height: h * unit)
            }

            let casePath = Path(roundedRect: rect(2, 2, 28, 28), cornerRadius: 3.5 * unit)
            let displayRect = rect(2, 2, 28, 8)
            if fullColor {
                var face = context
                face.clip(to: casePath)
                face.fill(casePath, with: .color(Color(red: 0.13, green: 0.15, blue: 0.12)))
                face.fill(Path(displayRect), with: .color(Color(red: 0.19, green: 0.06, blue: 0.07)))
            } else {
                context.stroke(casePath, with: .foreground, lineWidth: 1.2 * unit)
            }

            let readout = Text("RPN")
                .font(.system(size: 6.5 * unit, weight: .bold, design: .monospaced))
                .foregroundColor(fullColor ? Color(red: 1, green: 82 / 255, blue: 72 / 255) : nil)
            context.draw(readout, at: CGPoint(x: displayRect.midX, y: displayRect.midY))
            for row in 0..<3 {
                for column in 0..<3 {
                    let x = 4 + CGFloat(column) * 8.3
                    let y = 11 + CGFloat(row) * 6
                    if fullColor {
                        let accented = column == 2 && row < 2
                        let color: Color = accented ? (row == 0 ? .orange : .blue) : Color(white: 0.23)
                        let key = Path(roundedRect: rect(x, y, 7.4, 5.2), cornerRadius: unit)
                        context.fill(key, with: .color(color))
                        let dot = Path(roundedRect: rect(x + 2.55, y + 1.35, 2.3, 2.3), cornerRadius: 0.35 * unit)
                        context.fill(dot, with: .color(Color(white: accented ? 0.12 : 0.94)))
                    } else {
                        let key = Path(roundedRect: rect(x + 1.1, y + 0.65, 5.2, 3.9), cornerRadius: unit)
                        context.fill(key, with: .foreground)
                    }
                }
            }
        }
    }
}
