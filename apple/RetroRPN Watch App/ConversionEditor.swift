import RetroRPNEngine
import SwiftUI

struct ConversionUnit: Codable, Equatable {
    let short: String
    let name: String
    let scale: Double
    let offset: Double
    var region: String?

    var regionPath: [String] { region?.components(separatedBy: " / ") ?? [] }
}

struct ConversionChoice: Codable, Equatable {
    static let defaultTip = Self(category: "Tip", rate: 15, manual: true)

    let category: String
    var from: ConversionUnit?
    var to: ConversionUnit?
    var rate: Double?
    var date: String?
    var fetched: Date?
    var lastUsed: Date?
    var manual = false
    var customPair: Int?
    var swapped: Bool?

    var labels: (String, String) {
        let (left, right) = baseLabels
        return category != "Custom factor" && swapped == true ? (right, left) : (left, right)
    }

    func directionalLabel(reverse: Bool) -> String {
        let (target, source) = labels
        if category == "Tip" { return reverse ? source : target }
        return reverse ? "\(target)→\(source)" : "\(source)→\(target)"
    }

    var factorRateBasis: String { "\(labels.1) units per \(labels.0) unit" }
    var displayedRate: Double? { rate.map { category == "Currency" && swapped == true ? 1 / $0 : $0 } }

    private var baseLabels: (String, String) {
        switch category {
        case "Tip": return ("Tip", "Tot")
        case "Custom factor":
            let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
            let pair = customPair ?? 0
            let i = (0..<13).contains(pair) ? 2 * pair : 0
            return (String(letters[i]), String(letters[i + 1]))
        default: return (to?.short ?? "", from?.short ?? "")
        }
    }

    static let quoteLifetime: TimeInterval = 86_400

    var needsQuote: Bool {
        category == "Currency" && !manual && (fetched?.timeIntervalSinceNow ?? -.infinity) <= -Self.quoteLifetime
    }

    func refreshingQuote() async throws -> Self {
        struct Quote: Decodable { let rate: Double; let date: String }
        guard let from, let to,
              let url = URL(string: "https://api.frankfurter.dev/v2/rate/\(from.short)/\(to.short)") else {
            throw URLError(.badURL)
        }
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let quote = try JSONDecoder().decode(Quote.self, from: data)
        guard quote.rate.isFinite, quote.rate > 0, !quote.date.isEmpty else { throw URLError(.cannotParseResponse) }
        var updated = self
        updated.rate = quote.rate
        updated.date = quote.date
        updated.fetched = Date()
        updated.manual = false
        return updated
    }

    func units(reverse: Bool) -> (from: ConversionUnit, to: ConversionUnit)? {
        guard let from, let to else { return nil }
        return reverse != (swapped == true) ? (to, from) : (from, to)
    }

    func recipe(reverse: Bool) -> RPNCalculator.Conversion? {
        let label = reverse ? labels.1 : labels.0
        if category == "Tip", let rate {
            return .init(label: label, scale: rate / 100 + (reverse ? 1 : 0), keepsInput: !reverse)
        }
        if let rate {
            let reverseRate = reverse != (category == "Custom factor" || swapped == true)
            return .init(label: label, scale: reverseRate ? 1 / rate : rate)
        }
        guard let (source, target) = units(reverse: reverse) else { return nil }
        // Use the direct formula to avoid subtracting two rounded Kelvin offsets.
        switch (source.short, target.short) {
        case ("°C", "°F"): return .init(label: label, scale: 1.8, offset: 32)
        case ("°F", "°C"): return .init(label: label, scale: 5 / 9, offset: -32 * (5 / 9))
        default: break
        }
        return .init(label: label, scale: source.scale / target.scale, offset: (source.offset - target.offset) / target.scale)
    }
}

private struct ConversionCategory {
    let name: String
    let units: [ConversionUnit]

    static let catalog: [Self] = {
        guard let url = Bundle.main.url(forResource: "conversion-units", withExtension: "js"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let start = text.range(of: "const CONVERSION_UNITS = ")?.upperBound,
              let end = text.lastIndex(of: ";"),
              let entries = (try? JSONSerialization.jsonObject(with: Data(text[start..<end].utf8))) as? [[Any]]
        else { return [] }
        return entries.compactMap { entry in
            guard entry.count == 2, let name = entry[0] as? String, let units = entry[1] as? [[Any]] else { return nil }
            return Self(name: name, units: units.compactMap { unit in
                guard unit.count >= 4, let short = unit[0] as? String, let name = unit[1] as? String,
                      let scale = unit[2] as? Double, let offset = unit[3] as? Double else { return nil }
                return ConversionUnit(short: short, name: name, scale: scale, offset: offset,
                                      region: unit.count > 4 ? unit[4] as? String : nil)
            })
        }
    }()
}

/// Back moves one level; Close dismisses the live editor from any page.
private struct KeyEditorToolbar: ViewModifier {
    let title: String
    var back: (() -> Void)?
    var help: (() -> Void)?
    let close: () -> Void

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .toolbar {
                if let back {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(action: back) {
                            Label("Back", systemImage: "chevron.left").labelStyle(.iconOnly)
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) { closeButton }
                } else {
                    ToolbarItem(placement: .cancellationAction) { closeButton }
                    if let help {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(action: help) {
                                Label("What this key does", systemImage: "questionmark.circle").labelStyle(.iconOnly)
                            }
                        }
                    }
                }
            }
    }

    private var closeButton: some View {
        Button(action: close) {
            Label("Close key editor", systemImage: "xmark").labelStyle(.iconOnly)
        }
    }
}

struct ConversionEditor: View {
    static func defaultChoice(for code: Int) -> ConversionChoice? {
        if code == Keypad.tipKey { return .defaultTip }
        let defaults: [Int: (String, String, String)] = [
            5: ("Temperature", "°F", "°C"), 6: ("Length", "ft", "m"),
            7: ("Cooking", "cup", "mL"), 8: ("Length", "mi", "km"),
            11: ("Mass", "lb", "kg"), 12: ("Currency", "USD", "EUR"), 13: ("Currency", "USD", "JPY")
        ]
        guard let (category, source, target) = defaults[code],
              let units = ConversionCategory.catalog.first(where: { $0.name == category })?.units,
              let from = units.first(where: { $0.short == source }),
              let to = units.first(where: { $0.short == target }) else { return nil }
        return .init(category: category, from: from, to: to)
    }

    let nextCustomPair: Int
    let single: Bool
    let onBack: () -> Void
    let onClose: () -> Void
    let onSave: (ConversionChoice) -> Void

    @State private var commitsQuote = false
    @State private var category: ConversionCategory?
    @State private var source: ConversionUnit?
    @State private var currencyPath: [String] = []
    @State private var sourceCurrencyPath: [String] = []
    @State private var draft: ConversionChoice?
    @State private var enteringValue = false
    @State private var tipCrownPosition = 0.0
    @FocusState private var tipCrownFocused: Bool
    @State private var value = ""
    @State private var replacingValue = false
    @State private var status = ""
    @State private var automatic: ConversionChoice?
    @State private var request: Task<Void, Never>?

    var body: some View {
        Group {
            if enteringValue {
                VStack {
                    keypad
                    Button("Apply") {
                        guard let typedRate else {
                            status = draft?.category == "Tip" ? "Enter a valid percentage." : "Enter a positive rate."
                            return
                        }
                        status = ""
                        applyValue(typedRate)
                    }
                    if !status.isEmpty {
                        Text(status).font(.caption).multilineTextAlignment(.center)
                    }
                }
                .modifier(KeyEditorToolbar(title: valueTitle, back: { enteringValue = false }, close: onClose))
            } else {
                Group {
                    if let draft, draft.category == "Tip" {
                        tipDetails(draft)
                    } else {
                        conversionList
                    }
                }
                .modifier(KeyEditorToolbar(title: title, back: back, close: onClose))
            }
        }
        .onDisappear { request?.cancel() }
    }

    private var conversionList: some View {
        ScrollView {
            VStack(spacing: 5) {
                if let draft {
                    details(draft)
                } else if let category {
                    unitChoices(in: category)
                } else {
                    if ConversionCategory.catalog.isEmpty {
                        Text("Conversion categories are unavailable.")
                    }
                    ForEach(ConversionCategory.catalog, id: \.name) { item in
                        Button(item.name) {
                            category = item
                            if item.units.isEmpty { edit(.init(category: item.name), saves: true) }
                        }
                    }
                }
            }
        }
        .id(title)
    }

    @ViewBuilder private func unitChoices(in category: ConversionCategory) -> some View {
        let units = category.units.filter {
            $0.short != source?.short && $0.regionPath.starts(with: currencyPath)
        }
        if units.isEmpty {
            Text("No matching units in this group.")
        } else if category.name == "Currency" && currencyPath.count < 2 {
            let groups = Set(units.compactMap { $0.regionPath.dropFirst(currencyPath.count).first })
            ForEach(groups.sorted(), id: \.self) { group in
                Button(group) { currencyPath.append(group) }
            }
        } else {
            let visible = category.name == "Currency" ? units.sorted { $0.name.localizedCompare($1.name) == .orderedAscending } : units
            ForEach(visible, id: \.short) { unit in
                Button(category.name == "Currency" ? "\(unit.short) · \(unit.name)" : unit.name) {
                    select(unit, in: category)
                }
            }
        }
    }

    private func tipDetails(_ choice: ConversionChoice) -> some View {
        VStack(spacing: 5) {
            Button("Tip percentage · \(choice.rate ?? ConversionChoice.defaultTip.rate ?? 15, format: .number)%") { enterValue(choice) }
            Text("Turn Crown to adjust").font(.caption2).foregroundStyle(.secondary)
        }
        .focusable()
        .focused($tipCrownFocused)
        .focusEffectDisabled()
        .digitalCrownRotation(
            $tipCrownPosition, from: -100_000, through: 100_000, by: 1,
            sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true
        )
        .onAppear { tipCrownFocused = true }
        .onChange(of: tipCrownPosition) { previous, current in
            let steps = current.rounded() - previous.rounded()
            guard steps != 0, draft?.category == "Tip", let rate = draft?.rate else { return }
            draft?.rate = max(0, rate + steps)
            commit()
        }
    }

    private func choiceTitle(_ choice: ConversionChoice) -> String {
        if choice.category == "Tip", let rate = choice.rate {
            return "Tip \(KeypadDefinitions.tipPercentage(rate))"
        }
        if choice.from != nil && choice.to != nil {
            return single ? choice.directionalLabel(reverse: false) : "\(choice.labels.0) ↔ \(choice.labels.1)"
        }
        return choice.category
    }

    private var title: String {
        if let draft { return choiceTitle(draft) }
        if category != nil {
            let heading = single ? (source.map { "\($0.short) → …" } ?? "From")
                : (source.map { "\($0.short) ↔ …" } ?? "Left Unit")
            return currencyPath.last.map { "\(heading) · \($0)" } ?? heading
        }
        return single ? "Conversion" : "Conversion Pair"
    }

    private func select(_ unit: ConversionUnit, in category: ConversionCategory) {
        guard let source else {
            self.source = unit
            sourceCurrencyPath = currencyPath
            currencyPath = []
            return
        }
        // Pair labels name the destination of each shift. The first pick goes on G.
        edit(.init(category: category.name, from: source, to: unit, swapped: single ? nil : true), saves: true)
    }

    private func back() {
        if draft != nil {
            request?.cancel()
            draft = nil
            if category?.units.isEmpty == true { category = nil }
        } else if !currencyPath.isEmpty {
            currencyPath.removeLast()
        } else if source != nil {
            source = nil
            currencyPath = sourceCurrencyPath
            sourceCurrencyPath = []
        } else if category != nil {
            category = nil
        } else {
            onBack()
        }
    }

    private var valueTitle: String {
        switch draft?.category {
        case "Tip": "Tip percentage"
        case "Currency": "Custom rate"
        default: "Factor"
        }
    }

    private func commit() {
        guard let draft, draft.rate != nil || (draft.from != nil && draft.to != nil) else { return }
        commitsQuote = true
        onSave(automatic ?? draft)
    }

    private func edit(_ choice: ConversionChoice, saves: Bool = false) {
        var choice = choice
        if choice.category == "Tip" && choice.rate == nil { choice = .defaultTip }
        if choice.category == "Custom factor" && choice.customPair == nil { choice.customPair = nextCustomPair }
        draft = choice
        status = ""
        automatic = nil
        commitsQuote = false
        if saves { commit() }
        if choice.category == "Currency" && !choice.manual {
            lookup(choice)
        }
    }

    private func lookup(_ choice: ConversionChoice) {
        request?.cancel()
        if choice.rate != nil && !choice.needsQuote {
            automatic = choice
            status = ""
            return
        }
        automatic = nil
        status = "Looking up rate…"
        request = Task { @MainActor in
            do {
                var quote = try await choice.refreshingQuote()
                guard !Task.isCancelled else { return }
                quote.swapped = draft?.swapped
                automatic = quote
                status = ""
                if commitsQuote { onSave(quote) }
            } catch {
                if !Task.isCancelled { status = "Rate unavailable. You can enter a custom rate." }
            }
        }
    }

    private func useAutomatic(_ choice: ConversionChoice) {
        var choice = choice
        choice.manual = false
        choice.rate = nil
        edit(choice, saves: true)
    }

    private func enterValue(_ choice: ConversionChoice) {
        let initial = choice.manual ? choice.displayedRate : automatic?.displayedRate ?? choice.displayedRate
        value = initial.map { NSDecimalNumber(value: $0).stringValue } ?? ""
        replacingValue = !value.isEmpty
        status = ""
        enteringValue = true
    }

    private var typedRate: Double? {
        let text = value == "." ? "" : (value.hasSuffix(".") ? String(value.dropLast()) : value)
        guard let rate = Double(text), rate.isFinite else { return nil }
        if draft?.category == "Tip" { return rate >= 0 ? rate : nil }
        return rate > 0 && (1 / rate).isFinite ? rate : nil
    }

    private func applyValue(_ rate: Double) {
        request?.cancel()
        draft?.rate = draft?.category == "Currency" && draft?.swapped == true ? 1 / rate : rate
        draft?.manual = true
        draft?.date = nil
        draft?.fetched = nil
        automatic = nil
        status = ""
        enteringValue = false
        commit()
    }

    private func swapLegends() {
        let swapped = draft?.swapped != true
        draft?.swapped = swapped
        automatic?.swapped = swapped
        commit()
    }

    @ViewBuilder private func details(_ choice: ConversionChoice) -> some View {
        switch choice.category {
        case "Currency":
            Text("\(choice.labels.0) per \(choice.labels.1)").font(.caption)
            Button("Swap", action: swapLegends)
            if choice.manual {
                Button("Custom rate · \(choice.displayedRate ?? 0, format: .number)") { enterValue(choice) }
                Button("Use automatic rate") { useAutomatic(choice) }
            } else {
                if let automatic, let rate = automatic.displayedRate {
                    Text("Automatic rate · \(rate, format: .number)").font(.caption)
                    if let date = automatic.date { Text(date).font(.caption2).foregroundStyle(.secondary) }
                }
                if !status.isEmpty { Text(status).font(.caption) }
                Button("Custom rate") { enterValue(choice) }
            }
        case "Custom factor":
            Text("\(choice.labels.0) ↔ \(choice.labels.1)").font(.caption)
            Text(choice.factorRateBasis).font(.caption2)
            Button(choice.displayedRate.map { "Factor · \($0)" } ?? "Enter factor") { enterValue(choice) }
        default:
            if let from = choice.from, let to = choice.to {
                let (source, target) = choice.swapped == true ? (to.name, from.name) : (from.name, to.name)
                Text(single ? "\(source) → \(target)" : "\(target) ↔ \(source)").font(.caption)
            }
            Button("Swap", action: swapLegends)
        }
    }

    private var keypad: some View {
        VStack(spacing: 2) {
            Button { value = "" } label: {
                Text(value.isEmpty ? "–" : value)
                    .frame(maxWidth: .infinity)
            }
                .buttonStyle(.plain)
                .font(.system(.headline, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(value.isEmpty ? "No value entered" : "Value \(value)")
                .accessibilityHint("Clears the entry")
            ForEach([["7", "8", "9"], ["4", "5", "6"], ["1", "2", "3"], [".", "0", "⌫"]], id: \.self) { row in
                HStack(spacing: 3) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            if key == "⌫" {
                                if replacingValue { value = "" }
                                else if !value.isEmpty { value.removeLast() }
                            } else {
                                if replacingValue { value = "" }
                                if value.count < 20 && (key != "." || !value.contains(".")) { value.append(key) }
                            }
                            replacingValue = false
                            status = ""
                        } label: {
                            Text(key).frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(minHeight: 18, maxHeight: 26)
            }

        }
    }
}

typealias KeyAssignments = [String: Int]

struct KeypadDefinitions {
    struct Function: Decodable, Identifiable {
        let id: Int
        let legend: String
        let name: String

        init(from decoder: Decoder) throws {
            var values = try decoder.unkeyedContainer()
            id = try values.decode(Int.self)
            legend = try values.decode(String.self)
            name = try values.decode(String.self)
        }
    }

    struct Data: Decodable {
        let catalog: [String: [Function]]
        let layouts: [String: [String: KeyAssignments]]
        let financialLegends: [String: String]
        let partners: [String: Int]
        let angleConversions: [String: [String]]
        let currencySymbols: [String: String]
        let help: [String: String]
        let keyHelp: [String: String]
    }

    static let data: Data? = {
        guard let url = Bundle.main.url(forResource: "keypad-layouts", withExtension: "js"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let start = text.range(of: "const KEYPAD_DATA = ")?.upperBound,
              let end = text.lastIndex(of: ";") else { return nil }
        return try? JSONDecoder().decode(Data.self, from: Foundation.Data(text[start..<end].utf8))
    }()

    static let functions: [Int: Function] = Dictionary(
        uniqueKeysWithValues: (data?.catalog.values.flatMap { $0 } ?? []).map { ($0.id, $0) }
    )

    static func key(_ mode: KeypadMode, _ code: Int) -> String { "\(mode.rawValue).\(code)" }

    static func defaults(_ mode: KeypadMode, _ code: Int) -> KeyAssignments {
        data?.layouts[mode.rawValue]?[String(code)] ?? [:]
    }

    static func factoryLegend(_ mode: KeypadMode, _ code: Int?) -> String {
        guard let code else { return "" }
        if mode == .financial, let compact = data?.financialLegends[String(code)] { return compact }
        return legend(code)
    }

    static func holdCommand(_ code: Int, shift: String?, assignments: KeyAssignments) -> Int? {
        guard let shift else {
            if let explicit = assignments["Hold"] {
                return explicit == RPNCalculator.emptyAssignmentKey ? nil : explicit
            }
            return code == 14 ? 270 : nil
        }
        guard code == 15, shift == "G" || shift == "F" else { return nil }
        switch assignments[shift] {
        case 215: return RPNCalculator.numberedStoreKey
        case 235: return RPNCalculator.numberedRecallKey
        default: return nil
        }
    }

    private static let storedConversionBase = 10_000

    static func conversionCode(_ id: Int, reverse: Bool = false) -> Int {
        (id < 100 ? 400 : storedConversionBase) + id * 2 + (reverse ? 1 : 0)
    }

    static func editorDefaults(_ mode: KeypadMode, _ code: Int) -> KeyAssignments {
        if mode == .conversions, Keypad.conversions.contains(where: { $0.code == code }) {
            return ["G": conversionCode(code), "F": conversionCode(code, reverse: true)]
        }
        return defaults(mode, code)
    }

    private struct ConversionRoute {
        let category: String
        let from: String
        let to: String
        var fromName: String? = nil
        var toName: String? = nil

        func pairs(with other: Self) -> Bool {
            category == other.category &&
                ((from == other.to && to == other.from) || (from == other.from && to == other.to))
        }
    }

    private static func route(_ code: Int?, conversions: [Int: ConversionChoice]) -> ConversionRoute? {
        guard let code else { return nil }
        if let angle = data?.angleConversions[String(code)], angle.count == 2 {
            return .init(category: "Angles", from: angle[0], to: angle[1])
        }
        guard let reference = conversionReference(code),
              let choice = conversions[reference.key] ?? ConversionEditor.defaultChoice(for: reference.key),
              let units = choice.units(reverse: reference.reverse) else { return nil }
        return .init(category: choice.category, from: units.from.short, to: units.to.short,
                     fromName: units.from.name, toName: units.to.name)
    }

    static func pairedConversion(_ assignments: KeyAssignments, conversions: [Int: ConversionChoice]) -> Bool {
        if let g = route(assignments["G"], conversions: conversions),
           let f = route(assignments["F"], conversions: conversions), g.pairs(with: f) { return true }
        guard let left = assignments["G"].flatMap(conversionReference),
              let right = assignments["F"].flatMap(conversionReference) else { return false }
        return left.key == right.key && left.reverse != right.reverse
    }

    static func command(for slot: String, assignments: KeyAssignments, conversions: [Int: ConversionChoice]) -> Int? {
        guard let code = assignments[slot] else { return nil }
        guard slot == "G" || slot == "F", let g = assignments["G"], let f = assignments["F"],
              let left = route(g, conversions: conversions),
              let right = route(f, conversions: conversions), left.pairs(with: right) else { return code }
        if left.category == "Currency", let gRef = conversionReference(g), let fRef = conversionReference(f) {
            let useF = conversions[fRef.key]?.manual == true && conversions[gRef.key]?.manual != true
            let shared = useF ? fRef : gRef
            let opposite = (slot == "F") != (useF && left.from != right.from)
            return conversionCode(shared.key, reverse: shared.reverse != opposite)
        }
        guard slot == "F", left.from == right.from else { return code }
        if let reference = conversionReference(code) {
            return conversionCode(reference.key, reverse: !reference.reverse)
        }
        return data?.angleConversions.first { $0.value == [right.to, right.from] }.flatMap { Int($0.key) } ?? code
    }

    struct LegendContext {
        var units: Set<String> = []
        var targets: Set<String> = []
        var tipRates: Set<Double> = []

        var hasReciprocalDirections: Bool { units.count == 2 && targets.count == 2 }
    }

    static func tip(_ code: Int?, conversions: [Int: ConversionChoice]) -> (rate: Double, total: Bool)? {
        guard let code else { return nil }
        if code == 88 || code == 89 { return (15, code == 89) }
        guard let reference = conversionReference(code),
              let choice = conversions[reference.key] ?? ConversionEditor.defaultChoice(for: reference.key),
              choice.category == "Tip", let rate = choice.rate else { return nil }
        return (rate, reference.reverse)
    }

    static func tipPercentage(_ rate: Double) -> String {
        rate.formatted(.number.grouping(.never).precision(.significantDigits(1...16))) + "%"
    }

    static func keypadConversionUnits(_ page: KeypadPage, assignments: [String: KeyAssignments],
                                      conversions: [Int: ConversionChoice]) -> [String: LegendContext] {
        var contexts: [String: LegendContext] = [:]
        for code in 0..<20 where page.includes(code) {
            let assigned = assignments[key(page.mode, code)] ?? editorDefaults(page.mode, code)
            for slot in page.slots + ["Hold"] {
                let action = slot == "Hold" ? holdCommand(code, shift: nil, assignments: assigned) : assigned[slot]
                if let tip = tip(action, conversions: conversions) {
                    contexts["Tip", default: LegendContext()].tipRates.insert(tip.rate)
                }
                if let route = route(action, conversions: conversions) {
                    contexts[route.category, default: LegendContext()].units.formUnion([route.from, route.to])
                    contexts[route.category, default: LegendContext()].targets.insert(route.to)
                }
            }
        }
        return contexts
    }

    private static func routeLegend(_ route: ConversionRoute, context: LegendContext, paired: Bool) -> String {
        let units = context.units
        if route.category == "Currency", let symbols = data?.currencySymbols,
           let from = symbols[route.from], let to = symbols[route.to], from != to,
           !units.contains(where: { $0 != route.from && symbols[$0] == from }),
           !units.contains(where: { $0 != route.to && symbols[$0] == to }) {
            if paired { return to }
            return context.hasReciprocalDirections ? "→\(to)" : "\(from)→\(to)"
        }
        let angleLabels = ["°": "DEG", "rad": "RAD", "gon": "GRAD"]
        let target = route.category == "Angles" ? angleLabels[route.to] ?? route.to : route.to
        if paired { return target }
        if context.hasReciprocalDirections { return "→\(target)" }
        let source = route.category == "Angles"
            ? angleLabels[route.from].map { String($0.prefix(1)) } ?? route.from
            : route.from
        return "\(source)→\(target)"
    }

    static func legend(_ code: Int?, conversions: [Int: ConversionChoice] = [:],
                       assignments: KeyAssignments = [:], slot: String? = nil,
                       keypadUnits: [String: LegendContext] = [:], xOnTop: Bool = false, showTipRate: Bool = false) -> String {
        guard let code = (slot.flatMap { command(for: $0, assignments: assignments, conversions: conversions) } ?? code) else {
            return ""
        }
        if let tip = tip(code, conversions: conversions) {
            let label = tip.total ? "Tot" : "Tip"
            return showTipRate || (keypadUnits["Tip"]?.tipRates.count ?? 0) > 1
                ? "\(label) \(tipPercentage(tip.rate))" : label
        }
        let paired = (slot == "G" || slot == "F") && pairedConversion(assignments, conversions: conversions)
        if let route = route(code, conversions: conversions) {
            return routeLegend(route, context: keypadUnits[route.category] ?? LegendContext(), paired: paired)
        }
        if xOnTop && (code == 218 || code == 238) { return code == 218 ? "R↑" : "R↓" }
        if let reference = conversionReference(code) {
            guard let choice = conversions[reference.key] ?? ConversionEditor.defaultChoice(for: reference.key) else { return "Conv" }
            if paired { return reference.reverse ? choice.labels.1 : choice.labels.0 }
            return choice.directionalLabel(reverse: reference.reverse)
        }
        return functions[code]?.legend ?? ""
    }

    static func conversionReference(_ code: Int) -> (key: Int, reverse: Bool)? {
        if (400...437).contains(code) { return ((code - 400) / 2, code % 2 == 1) }
        if code >= storedConversionBase + 200 { return ((code - storedConversionBase) / 2, code % 2 == 1) }
        return nil
    }

    static func letter(_ index: Int) -> String {
        UnicodeScalar(97 + index).map { String($0) } ?? ""
    }

    static func nativeCommand(for key: Int) -> Int? { nativeAction[key] }

    private static let nativeAction = [
        0: 250, 1: 251, 2: 252, 3: 253, 5: 255, 6: 256, 7: 257, 8: 258,
        10: 260, 11: 261, 12: 262, 13: 263, 14: 264, 15: 265, 16: 266, 17: 267, 18: 268,
    ]

    static func helpText(_ code: Int, conversions: [Int: ConversionChoice] = [:]) -> String {
        if let written = data?.help[String(code)], !written.isEmpty { return written }
        if let reference = conversionReference(code),
           let choice = conversions[reference.key] ?? ConversionEditor.defaultChoice(for: reference.key) {
            if choice.category == "Tip" {
                return reference.reverse
                    ? "The amount in X plus the tip. The percentage is the one set for this key."
                    : "The tip on the amount in X. The bill stays in Y. The percentage is the one set for this key."
            }
            if choice.category == "Custom factor" {
                let (target, source) = choice.labels
                let (from, to) = reference.reverse ? (target, source) : (source, target)
                return "Converts X from custom unit \(from) to custom unit \(to) using the factor saved for this key."
            }
        }
        if let route = route(code, conversions: conversions) {
            let angles = ["°": "degrees", "rad": "radians", "gon": "gradians"]
            let unit = { (name: String) in route.category == "Angles" ? angles[name] ?? name : name }
            return "Converts X from \(route.fromName ?? unit(route.from)) to \(route.toName ?? unit(route.to))."
        }
        if (300..<326).contains(code) { return "Plays macro \(letter(code - 300))." }
        if (600..<626).contains(code) { return "Records macro \(letter(code - 600)). Press it again to stop." }
        if (360..<386).contains(code) {
            return "Repeats macro \(letter(code - 360)). Put the count in X first. Infinity keeps going until you press a key."
        }
        if code == 626 { return "Stops recording." }
        if let name = functions[code]?.name, code >= 500 || code == 216 || code == 236 || code == 62 {
            return "Enters \(name) as a new number in X."
        }
        return functions[code]?.name ?? ""
    }
}

struct KeyAssignmentEditor: View {
    enum PageAction {
        case add(KeypadMode?)
        case delete, toggleG, toggleF, toggleH
    }

    enum RestoreScope: String, CaseIterable, Identifiable {
        case key = "Restore Key"
        case keypad = "Restore Keypad"
        case all = "Restore All Keypads"

        var id: Self { self }

        var message: String {
            switch self {
            case .key: "Restore the original assignments for this key?"
            case .keypad: "Restore the original assignments and shift keys for this keypad?"
            case .all: "Restore every keypad to its original layout and remove custom keypads? Your stack, registers, macros, and settings stay."
            }
        }
    }

    private let macroCategories = ["Macro Playback", "Macro Recording", "Macro Iteration"]
    private let constantPrefix = "Constants / "
    private let financialPrefix = "Financial / "
    let title: String
    let slots: [String]
    let keyCode: Int
    let keypadUnits: [String: KeypadDefinitions.LegendContext]
    let xOnTop: Bool
    let initial: KeyAssignments
    let conversions: [Int: ConversionChoice]
    let page: KeypadPage
    let canDeletePage: Bool
    let existingKeypads: Set<KeypadMode>
    var opensOnHelp = false
    let onPageAction: (PageAction) -> Void
    let onRestore: (RestoreScope) -> Void
    let onSave: (KeyAssignments, [Int: ConversionChoice]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: KeyAssignments = [:]
    @State private var slot: String?
    @State private var category: String?
    @State private var choosingRestoreScope = false
    @State private var managingPage = false
    @State private var choosingKeypad = false
    @State private var showingHelp = false
    @State private var confirmsDeletion = false
    @State private var restoreScope: RestoreScope?
    @State private var pendingConversions: [Int: ConversionChoice] = [:]
    @State private var conversionSession: UUID?
    @State private var conversionSlot: String?
    @State private var conversionID: Int?

    private var choicesByID: [Int: ConversionChoice] {
        conversions.merging(pendingConversions) { _, pending in pending }
    }

    var body: some View {
        NavigationStack {
            if let conversionSession {
                conversionEditor.id(conversionSession)
            } else {
                assignmentEditor
            }
        }
        .onAppear {
            draft = initial
            if opensOnHelp { showingHelp = true }
        }
    }

    private var assignmentEditor: some View {
        ScrollView {
            VStack(spacing: 4) {
                if choosingKeypad {
                    Button("Blank") { applyPageAction(.add(nil)) }
                    ForEach(KeypadMode.builtIns, id: \.self) { mode in
                        Button(mode.title) { applyPageAction(.add(mode)) }
                            .disabled(existingKeypads.contains(mode))
                    }
                } else if managingPage {
                    Button(page.hasG ? "Remove G" : "Add G") { applyPageAction(.toggleG) }
                    Button(page.hasF ? "Remove F" : "Add F") { applyPageAction(.toggleF) }
                    Button(page.hasH ? "Remove H" : "Add H") { applyPageAction(.toggleH) }
                    Button("Add Keypad…") { choosingKeypad = true }
                    if canDeletePage {
                        Button("Delete Keypad", role: .destructive) { confirmsDeletion = true }
                    }
                } else if showingHelp {
                    ForEach(helpRows) { row in
                        VStack(alignment: .leading, spacing: 2) {
                            (Text(row.slot).foregroundStyle(row.ink) + Text(" · \(row.legend)"))
                                .font(.headline)
                            Text(row.body)
                                .font(.footnote)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else if choosingRestoreScope {
                    ForEach(RestoreScope.allCases) { scope in
                        Button(scope.rawValue) { restoreScope = scope }
                    }
                } else if let slot {
                    choices(for: slot)
                } else {
                    let hasPair = slots.contains("G") && slots.contains("F") && KeypadDefinitions.pairedConversion(draft, conversions: choicesByID)
                    if hasPair { Button("Conversion Pair…") { configureConversion() } }
                    ForEach(slots.filter { $0 != "Tap" }, id: \.self) { slot in
                        Button("\(slot) · \(assignmentLabel(for: slot))") { openSlot(slot) }
                    }
                    if draft["Macro"] == nil && slots.contains("F") && slots.contains("G") {
                        partnerSuggestion("G", "F")
                        partnerSuggestion("F", "G")
                        Button("Swap F and G") { swapSlots("F", "G") }
                    }
                    if slots.contains("H") && slots.contains("GH") {
                        Button("Swap H and GH") { swapSlots("H", "GH") }
                    }
                    if slots.contains("G") && slots.contains("F") {
                        if !hasPair { Button("Conversion Pair…") { configureConversion() } }
                        Button(draft["Macro"].map { "Macro · \(KeypadDefinitions.letter($0))" } ?? "Macro") { openSlot("Macro") }
                    }
                    if slots.contains("Tap") {
                        Button("Tap · \(assignmentLabel(for: "Tap"))") { openSlot("Tap") }
                        Button("Hold · \(assignmentLabel(for: "Hold"))") { openSlot("Hold") }
                    }
                    Button("Keypad…") { managingPage = true }
                    Button("Restore…") { choosingRestoreScope = true }
                }
            }
        }
        .id(heading)
        .modifier(KeyEditorToolbar(title: heading, back: atRoot ? nil : back,
                                   help: atRoot ? { showingHelp = true } : nil, close: { dismiss() }))
        .alert("Delete This Keypad?", isPresented: $confirmsDeletion) {
            Button("Delete", role: .destructive) { applyPageAction(.delete) }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Restore Defaults?", isPresented: Binding(
            get: { restoreScope != nil },
            set: { if !$0 { restoreScope = nil } }
        ), presenting: restoreScope) { scope in
            Button(scope.rawValue, role: .destructive) {
                onRestore(scope)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: { scope in
            Text(scope.message)
        }
    }

    private func applyPageAction(_ action: PageAction) {
        onPageAction(action)
        dismiss()
    }

    private var atRoot: Bool { slot == nil && !choosingRestoreScope && !managingPage && !showingHelp }

    private func save() { onSave(draft, pendingConversions) }

    private func back() {
        if showingHelp { showingHelp = false }
        else if choosingKeypad { choosingKeypad = false }
        else if managingPage { managingPage = false }
        else if choosingRestoreScope { choosingRestoreScope = false }
        else if category?.hasPrefix(constantPrefix) == true { category = "Constants" }
        else if category?.hasPrefix(financialPrefix) == true { category = "Financial" }
        else if let category, macroCategories.contains(category) { self.category = "Macro" }
        else if category != nil { category = nil }
        else { slot = nil }
    }

    private var heading: String {
        if showingHelp { return "Help" }
        if choosingKeypad { return "Add Keypad" }
        if managingPage { return "Keypad" }
        if choosingRestoreScope { return "Restore" }
        if let category {
            if category.hasPrefix(constantPrefix) { return String(category.dropFirst(constantPrefix.count)) }
            if category.hasPrefix(financialPrefix) { return String(category.dropFirst(financialPrefix.count)) }
            if macroCategories.contains(category) { return String(category.dropFirst("Macro ".count)) }
            return category
        }
        if let slot { return slot }
        let actions = slots.compactMap { draft[$0] } + [KeypadDefinitions.holdCommand(keyCode, shift: nil, assignments: draft)].compactMap { $0 }
        let rates = Set(actions.compactMap { KeypadDefinitions.tip($0, conversions: choicesByID)?.rate })
        if rates.count == 1, let rate = rates.first {
            return "Tip \(KeypadDefinitions.tipPercentage(rate))"
        }
        return "Edit \(title)"
    }

    @ViewBuilder private func choices(for slot: String) -> some View {
        if slot == "Macro" {
            Button("None") { choose(nil, for: slot) }
            ForEach(0..<26) { index in
                Button(KeypadDefinitions.letter(index)) {
                    choose(index, for: slot)
                }
            }
        } else if category == "Constants" {
            ForEach(categoryNames.filter { $0.hasPrefix(constantPrefix) }, id: \.self) { name in
                Button(String(name.dropFirst(constantPrefix.count))) { category = name }
            }
        } else if category == "Financial" {
            let groups = categoryNames.filter { $0.hasPrefix(financialPrefix) }.sorted()
            ForEach(groups, id: \.self) { name in
                Button(String(name.dropFirst(financialPrefix.count)) + "…") { category = name }
            }
            ForEach(KeypadDefinitions.data?.catalog["Financial"] ?? []) { function in
                Button("\(function.legend) · \(function.name)") { choose(function.id, for: slot) }
            }
        } else if category == "Macro" {
            ForEach(macroCategories, id: \.self) { name in
                Button(String(name.dropFirst("Macro ".count))) { category = name }
            }
            if let stop = KeypadDefinitions.functions[626] {
                Button("Stop Recording") { choose(stop.id, for: slot) }
            }
        } else if let category {
            ForEach((KeypadDefinitions.data?.catalog[category] ?? []).filter { $0.id != 626 }) { function in
                Button("\(function.legend) · \(function.name)") { choose(function.id, for: slot) }
            }
        } else {
            Button(slot == "Tap" ? "Original · \(title)" : "None") { choose(nil, for: slot) }
            if slot == "Hold", draft[slot] != nil {
                Button("Original Hold Action") {
                    draft.removeValue(forKey: slot)
                    save()
                    self.slot = nil
                }
            }
            Button("Conversion…") { configureConversion(for: slot) }
            let names = categoryNames.filter {
                $0 != "Conversions" && !$0.hasPrefix(constantPrefix) && !$0.hasPrefix(financialPrefix) && !macroCategories.contains($0)
            }
            ForEach((names + ["Constants", "Macro"]).sorted(), id: \.self) { name in
                Button(name) { category = name }
            }
        }
    }

    private func openSlot(_ slot: String) {
        category = nil
        self.slot = slot
    }

    private func configureConversion(for slot: String? = nil) {
        conversionSlot = slot
        conversionID = nil
        conversionSession = UUID()
    }

    private var conversionEditor: some View {
        let used = choicesByID.values.filter { $0.category == "Custom factor" }.compactMap(\.customPair)
        return ConversionEditor(nextCustomPair: (0..<13).first { !used.contains($0) } ?? 0,
                                single: conversionSlot != nil,
                                onBack: {
                                    if let conversionSlot { slot = conversionSlot }
                                    conversionSession = nil
                                }, onClose: { dismiss() }) { choice in
            let id = conversionID ?? (max(99, choicesByID.keys.max() ?? 99) + 1)
            conversionID = id
            pendingConversions = [id: choice]
            if let conversionSlot {
                setAssignment(KeypadDefinitions.conversionCode(id), for: conversionSlot)
                save()
            } else {
                draft.removeValue(forKey: "Macro")
                draft["G"] = KeypadDefinitions.conversionCode(id)
                draft["F"] = KeypadDefinitions.conversionCode(id, reverse: true)
                save()
            }
        }
    }

    private var categoryNames: [String] { KeypadDefinitions.data?.catalog.keys.sorted() ?? [] }

    private struct KeyHelpRow: Identifiable {
        let slot: String
        let legend: String
        let body: String
        var ink: Color {
            switch slot {
            case "F": Color(red: 86 / 255, green: 168 / 255, blue: 214 / 255)
            case "G", "GH", "F + G": Color(red: 221 / 255, green: 126 / 255, blue: 73 / 255)
            case "H": Color(white: 0.83)
            default: .primary
            }
        }
        var id: String { slot }
    }

    private var helpRows: [KeyHelpRow] {
        var rows: [KeyHelpRow] = []
        func add(_ slot: String, _ legend: String, _ body: String) {
            guard !body.isEmpty else { return }
            rows.append(KeyHelpRow(slot: slot, legend: legend, body: body))
        }
        if slots.isEmpty {
            add("Tap", title, KeypadDefinitions.data?.keyHelp[String(keyCode)] ?? "")
            return rows
        }
        let tap = draft["Tap"] ?? KeypadDefinitions.nativeCommand(for: keyCode)
        add("Tap", assignmentLabel(for: "Tap"), KeypadDefinitions.helpText(tap ?? -1, conversions: choicesByID))
        func bound(_ slot: String) {
            if let macro = draft["Macro"], slot == "G" || slot == "F" {
                let letter = KeypadDefinitions.letter(macro)
                add(slot, slot == "G" ? "▶\(letter)" : "●\(letter)", slot == "G"
                    ? "Plays macro \(letter)."
                    : "Records macro \(letter). Press it again to stop.")
                return
            }
            let command = slot == "Hold"
                ? KeypadDefinitions.holdCommand(keyCode, shift: nil, assignments: draft)
                : KeypadDefinitions.command(for: slot, assignments: draft, conversions: choicesByID)
            guard let command else { return }
            var body = KeypadDefinitions.helpText(command, conversions: choicesByID)
            if keyCode == 15 && slot == "G" && command == 215 {
                body += " Hold this shift, then press 0–9, to store in a numbered register."
            }
            if keyCode == 15 && slot == "F" && command == 235 {
                body += " Hold this shift, then press 0–9, to recall a numbered register."
            }
            add(slot, assignmentLabel(for: slot), body)
        }
        if slots.contains("F") { bound("F") }
        if slots.contains("G") { bound("G") }
        if let macro = draft["Macro"], slots.contains("F"), slots.contains("G") {
            let letter = KeypadDefinitions.letter(macro)
            add("F + G", "»\(letter)", "Repeats macro \(letter). Put the count in X first. Infinity keeps going until you press a key.")
        }
        if slots.contains("H") { bound("H") }
        if slots.contains("GH") { bound("GH") }
        if slots.contains("Tap") { bound("Hold") }
        return rows
    }

    private func assignmentLabel(for slot: String) -> String {
        if slot == "Hold" {
            let code = KeypadDefinitions.holdCommand(keyCode, shift: nil, assignments: draft)
            let label = KeypadDefinitions.legend(code, conversions: choicesByID, showTipRate: true)
            return label.isEmpty ? "None" : label
        }
        if let macro = draft["Macro"], slot == "G" || slot == "F" {
            return "\(slot == "G" ? "Play" : "Record") \(KeypadDefinitions.letter(macro))"
        }
        let label = KeypadDefinitions.legend(draft[slot], conversions: choicesByID, assignments: draft,
                                             slot: slot, keypadUnits: keypadUnits, xOnTop: xOnTop, showTipRate: true)
        return label.isEmpty ? (slot == "Tap" ? title : "None") : label
    }

    private func choose(_ command: Int?, for slot: String) {
        setAssignment(command, for: slot)
        save()
        self.slot = nil
        category = nil
    }

    private func setAssignment(_ command: Int?, for slot: String) {
        if slot == "G" || slot == "F" { draft.removeValue(forKey: "Macro") }
        if slot == "Macro", command != nil {
            draft.removeValue(forKey: "G")
            draft.removeValue(forKey: "F")
        }
        draft[slot] = command ?? (slot == "Hold" ? RPNCalculator.emptyAssignmentKey : nil)
    }

    @ViewBuilder private func partnerSuggestion(_ from: String, _ to: String) -> some View {
        if let code = draft[from], draft[to] == nil, let partner = KeypadDefinitions.data?.partners[String(code)] {
            Button("Add \(KeypadDefinitions.legend(partner)) to \(to)") { draft[to] = partner; save() }
        }
    }

    private func swapSlots(_ a: String, _ b: String) {
        let first = KeypadDefinitions.command(for: a, assignments: draft, conversions: choicesByID)
        let second = KeypadDefinitions.command(for: b, assignments: draft, conversions: choicesByID)
        (draft[a], draft[b]) = (second, first)
        save()
    }
}
