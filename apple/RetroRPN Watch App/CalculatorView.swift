import CoreMotion
import ObjectiveC
import RetroRPNEngine
import SwiftUI
import UIKit
import WatchKit

struct CalculatorView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    // The LCD observes every value. The surrounding controls only observe
    // changes that affect the keypad or the expanded register view.
    @State private var calc = RPNCalculator()
    @State private var screen = CalculatorScreenState(RPNCalculator.Model())
    @StateObject private var audience = WristAudience()
    @State private var restored = false
    @State private var crownValue = 0.0
    @State private var flashedCode: Int?
    @State private var flashToken = 0
    @State private var keyFeedback = KeyFeedback()
    @State private var hArmed = false
    @State private var hWithG = false
    @StoredDefault("retrorpn.stopwatchUnlocked") private var stopwatchUnlocked = false
    @State private var stopwatchRunning = false
    @State private var stopwatchClock = StopwatchClock()
    @GestureState private var touchingStopwatchStop = false
    @State private var showsPortrait = false
    @State private var showsOutpost = false
    @State private var outpostPrepared = false
    @State private var showsSettings = false
    private enum RegisterTab: String, CaseIterable {
        case stack = "Main"
        case statistics = "Stats"
        case financial = "TVM"
        case storage = "ST*"
    }
    @State private var practiceCalculator = RPNCalculator()
    @State private var practiceModel: RPNCalculator.Model?
    private var readoutCalculator: RPNCalculator { practiceModel == nil ? calc : practiceCalculator }

    @State private var registerTab = RegisterTab.stack
    @State private var storageRow: Int?
    private struct AssignmentSlot: Identifiable {
        let page: KeypadMode
        let code: Int
        var id: String { KeypadDefinitions.key(page, code) }
    }
    @State private var editingAssignment: AssignmentSlot?
    /// Set only when launched with RETRORPN_SHOT=key-help, so the editor opens on help.
    @State private var screenshotOpensHelp = false
    @StoredDefault("retrorpn.keyAssignments") private var assignmentData = Data()
    @StoredDefault("retrorpn.multiplyG") private var oldMultiplyG = 110
    @StoredDefault("retrorpn.multiplyF") private var oldMultiplyF = 45
    @StoredDefault("retrorpn.multiplyH") private var oldMultiplyH = 72

    private var keyAssignments: [String: KeyAssignments] {
        if var saved = try? JSONDecoder().decode([String: KeyAssignments].self, from: assignmentData) {
            saved.removeValue(forKey: KeypadDefinitions.key(.advanced, Keypad.h.code))
            for key in Array(saved.keys) where key.hasPrefix(KeypadMode.advanced.rawValue + ".") {
                if let previous = saved[key]?.removeValue(forKey: "FH") {
                    saved[key]?["GH"] = previous
                }
            }
            // The old multiply-key record stored G, F, and H only. It was hiding the factory GH.
            let multiply = KeypadDefinitions.key(.advanced, 5)
            if let assigned = saved[multiply], Self.isLegacyMultiplyOverride(assigned) {
                saved.removeValue(forKey: multiply)
            }
            return saved
        }
        let previous = ["G": oldMultiplyG, "F": oldMultiplyF, "H": oldMultiplyH]
        if Self.isLegacyMultiplyOverride(previous) { return [:] }
        var migrated = previous
        if let standardDeviation = KeypadDefinitions.defaults(.advanced, 5)["GH"] {
            migrated["GH"] = standardDeviation
        }
        return [KeypadDefinitions.key(.advanced, 5): migrated]
    }

    /// G, F, and H still at the factory values, with no GH. That is the pre-GH multiply record, not a chosen layout.
    private static func isLegacyMultiplyOverride(_ assigned: KeyAssignments) -> Bool {
        let factory = KeypadDefinitions.defaults(.advanced, 5)
        return assigned["G"] == factory["G"] && assigned["F"] == factory["F"] && assigned["H"] == factory["H"]
            && assigned["GH"] == nil && assigned["Tap"] == nil && assigned["Macro"] == nil && assigned["Hold"] == nil
            && assigned.keys.allSatisfy { ["G", "F", "H"].contains($0) }
    }

    private struct CurrencyRefresh {
        let choice: ConversionChoice
        let task: Task<ConversionChoice?, Never>
    }
    @State private var pendingCurrencyRefreshes: [Int: CurrencyRefresh] = [:]
    @State private var currencyOperation = UUID()
    @State private var currencyStatus: String?
    @State private var fetchingCurrency = false
    @State private var currencyRetryAfter: [Int: Date] = [:]
    @StoredDefault("retrorpn.currencyWarmup") private var didWarmDefaultCurrencies = false
    @StoredDefault("retrorpn.conversionKeys") private var conversionData = Data()
    private var conversions: [Int: ConversionChoice] {
        (try? JSONDecoder().decode([Int: ConversionChoice].self, from: conversionData)) ?? [:]
    }
    @State private var stackXOnTop = StackOrder.xOnTop
    @State private var faceActions = FaceActions()
    @State private var fullscreenEdge = FullscreenEdge()
    @StoredDefault("retrorpn.angleUnit") private var savedAngleUnit = ""
    @StoredDefault("retrorpn.usesLed") private var usesLed = true
    @StoredDefault("retrorpn.contrast") private var savedContrast = DisplayContrast.medium.rawValue

    private var contrast: DisplayContrast { DisplayContrast(rawValue: savedContrast) ?? .medium }
    @StoredDefault("retrorpn.keypadPages") private var keypadPagesData = Data()

    private var keypadPages: [KeypadPage] {
        guard let pages = try? JSONDecoder().decode([KeypadPage].self, from: keypadPagesData), !pages.isEmpty else {
            return KeypadPage.defaults
        }
        return pages
    }

    private func updateKeypadPages(_ pages: [KeypadPage], select mode: KeypadMode) {
        if let data = try? JSONEncoder().encode(pages) { keypadPagesData = data }
        keypadMode = mode
        hArmed = false
        hWithG = false
        calc.resetKeypadShifts()
    }

    @StoredDefault("retrorpn.keypadMode") private var keypadMode: KeypadMode = .classic

    private var angleUnit: RPNCalculator.AngleUnit {
        RPNCalculator.AngleUnit(rawValue: savedAngleUnit)
            ?? (savedAngleUnit.isEmpty && UserDefaults.standard.bool(forKey: "retrorpn.usesDegrees") ? .degrees : .radians)
    }

    @StoredDefault("retrorpn.leftHanded") private var leftHanded = false
    @StoredDefault("retrorpn.shiftLabels") private var shiftLabels = false
    @FocusState private var crownFocused: Bool
    @Environment(\.displayScale) private var displayScale
    @Environment(\.scenePhase) private var scenePhase

    @State private var syncPrograms = Array(repeating: [Int](), count: 26)
    @State private var pendingSync: ConfigurationSync.Configuration = [:]

    private struct SyncPage: Codable {
        let mode: String
        let G: Bool
        let F: Bool
        let H: Bool
    }

    private struct SyncLayout: Codable {
        let pages: [SyncPage]
        let assignments: [String: KeyAssignments]
        let conversions: [Int: ConversionChoice]
    }

    private func hasConversion(_ assignments: KeyAssignments) -> Bool {
        assignments.contains { $0.key != "Macro" && KeypadDefinitions.conversionReference($0.value) != nil }
    }

    private var configuration: ConfigurationSync.Configuration {
        func json<T: Encodable>(_ value: T) -> String? {
            (try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) }
        }
        let choices = conversions.filter { code, choice in
            guard choice.category == "Currency", !choice.manual, choice.swapped != true,
                  let factory = ConversionEditor.defaultChoice(for: code) else { return true }
            return choice.from?.short != factory.from?.short || choice.to?.short != factory.to?.short
        }
        let assignments = keyAssignments
        let layout = SyncLayout(
            pages: keypadPages.map { SyncPage(mode: $0.mode.rawValue, G: $0.hasG, F: $0.hasF, H: $0.hasH) },
            assignments: assignments.filter { hasConversion($0.value) },
            conversions: choices.mapValues { choice in
                var choice = choice
                if choice.category == "Currency" && !choice.manual { choice.rate = nil }
                choice.date = nil
                choice.fetched = nil
                choice.lastUsed = nil
                if choice.swapped == false { choice.swapped = nil }
                return choice
            }
        )
        var result = [
            "layout": json(layout), "usesLed": json(usesLed), "contrast": json(contrast.rawValue),
            "angleUnit": json(angleUnit.rawValue), "stackXOnTop": json(stackXOnTop),
            "leftHanded": json(leftHanded), "shiftLabels": json(shiftLabels)
        ].compactMapValues { $0 }
        for (key, entry) in assignments where !hasConversion(entry) { result["key.\(key)"] = json(entry) }
        for (index, program) in syncPrograms.enumerated() { result["macro.\(index)"] = json(program) }
        return result
    }

    private func publishConfiguration() {
        if restored && pendingSync.isEmpty { ConfigurationSync.shared.update(configuration) }
    }

    private func applyConfiguration(_ fields: ConfigurationSync.Configuration) {
        if fields["stopwatchUnlocked"] == "true" { stopwatchUnlocked = true }
        guard editingAssignment == nil, !calc.model.recMode, !calc.isExecutingProgram, !calc.hasHoldCheckpoint else {
            pendingSync.merge(fields) { _, latest in latest }
            return
        }
        func value<T: Decodable>(_ key: String, as type: T.Type) -> T? {
            fields[key].flatMap { try? JSONDecoder().decode(type, from: Data($0.utf8)) }
        }
        var assignments = keyAssignments
        var choices = conversions
        let layout = value("layout", as: SyncLayout.self)
        if let layout, !layout.pages.isEmpty {
            let pages = layout.pages.map { KeypadPage(mode: KeypadMode(rawValue: $0.mode), hasG: $0.G, hasF: $0.F, hasH: $0.H) }
            cancelCurrencyOperation()
            for refresh in pendingCurrencyRefreshes.values { refresh.task.cancel() }
            pendingCurrencyRefreshes.removeAll()
            assignments = assignments.filter { key, entry in
                !hasConversion(entry) && pages.contains { key.hasPrefix($0.mode.rawValue + ".") }
            }
            assignments.merge(layout.assignments) { _, incoming in incoming }
            choices = layout.conversions
            for (code, existing) in conversions where existing.category == "Currency" && !existing.manual {
                guard var incoming = choices[code] ?? ConversionEditor.defaultChoice(for: code),
                      incoming.category == "Currency", !incoming.manual,
                      incoming.from?.short == existing.from?.short, incoming.to?.short == existing.to?.short else { continue }
                incoming.rate = existing.rate
                incoming.date = existing.date
                incoming.fetched = existing.fetched
                incoming.lastUsed = existing.lastUsed
                choices[code] = incoming
            }
            updateKeypadPages(pages, select: pages.contains { $0.mode == keypadMode } ? keypadMode : pages[0].mode)
        }
        for field in fields.keys where field.hasPrefix("key.") {
            let key = String(field.dropFirst(4))
            if assignments[key].map(hasConversion) == true { continue }
            if keypadPages.contains(where: { key.hasPrefix($0.mode.rawValue + ".") }) {
                assignments[key] = value(field, as: KeyAssignments.self)
            }
        }
        if layout != nil || fields.keys.contains(where: { $0.hasPrefix("key.") }) {
            saveAssignments(assignments, conversions: choices)
        }
        if let value = value("usesLed", as: Bool.self) { usesLed = value }
        if let value = value("leftHanded", as: Bool.self) { leftHanded = value }
        if let value = value("shiftLabels", as: Bool.self) { shiftLabels = value }
        if let value = value("stackXOnTop", as: Bool.self) { stackXOnTop = value; StackOrder.xOnTop = value }
        if let value = value("contrast", as: String.self) { savedContrast = value }
        if let value = value("angleUnit", as: String.self) { savedAngleUnit = value }
        var programs = syncPrograms
        for index in programs.indices {
            if let program = value("macro.\(index)", as: [Int].self) { programs[index] = program }
        }
        if programs != syncPrograms {
            syncPrograms = programs
            calc.applySyncedPrograms(programs)
            CalculatorStore.save(calc.model)
        }
    }

    var body: some View {
        let _ = bindFaceActions()
        GeometryReader { geo in
            let layout = FaceLayout.measure(geo.size)
            ZStack {
                VStack(spacing: 0) {
                    // The keypad stays built while the stack is open. Tearing it
                    // down and laying it out again was the collapse delay.
                    Host(revision: keypadRevision(layout: layout, screenSize: geo.size)) {
                            AnyView(VStack(spacing: 0) {
                                stackButton(layout)
                                    .frame(width: geo.size.width, height: layout.topPad + layout.displayHeight + layout.gap)
                                KeypadView(
                                    flashedCode: flashedCode,
                                    xOnTop: stackXOnTop,
                                    leftHanded: leftHanded,
                                    mode: Binding(get: { keypadMode }, set: { page in
                                        if page != keypadMode { ConfigurationSync.shared.noteLocalCalculationChange() }
                                        keypadMode = page
                                    }), pages: keypadPages,
                                    usesLed: usesLed,
                                    hArmed: Binding(get: { hArmed }, set: { armed in
                                        if armed != hArmed { ConfigurationSync.shared.noteLocalCalculationChange() }
                                        hArmed = armed
                                    }),
                                    hWithG: Binding(get: { hWithG }, set: { withG in
                                        if withG != hWithG { ConfigurationSync.shared.noteLocalCalculationChange() }
                                        hWithG = withG
                                    }),
                                    fShift: screen.fMode,
                                    gShift: screen.gMode,
                                    shiftLabels: shiftLabels,
                                    awaitingFixDigit: screen.awaitingFixDigit,
                                    awaitingRegisterSelection: screen.awaitingRegisterSelection,
                                    selectingTVMRegister: screen.selectingTVMRegister,
                                    recording: screen.recMode,
                                    screenSize: geo.size,
                                    keypadWidth: layout.keypadSize.width,
                                    bottomPad: layout.bottomPad,
                                    conversions: conversions,
                                    assignments: keyAssignments,
                                    displayContrast: contrast,
                                    readLiveModel: { faceActions.liveModel() },
                                    onEditAssignment: { faceActions.editAssignment($0, $1) },
                                    onApplyConversion: { faceActions.applyConversion($0, $1) },
                                    onLiveConversion: { faceActions.liveConversion($0, $1) },
                                    onLiveKey: { faceActions.liveKey($0) },
                                    onEnterDown: { faceActions.enterDown() },
                                    onBeginHoldPreview: { faceActions.beginHold() },
                                    onFinishHoldPreview: { faceActions.finishHold($0) }
                                ) { code in
                                    faceActions.pressKey(code)
                                }
                                .equatable()
                                .environment(\.keypadContrast, contrast)
                                .frame(width: geo.size.width, height: layout.keypadSize.height + layout.bottomPad)
                            })
                        }
                        .equatable()
                        .modifier(FullscreenFade(calc: calc, visibleWhenFull: false))
                        .overlay(alignment: .top) {
                            let top = showsSettings ? 0 : layout.topPad
                            let height = showsSettings ? geo.size.height : layout.stackHeight
                            // Built once and only shown. Creating these five rows
                            // on the tap was the expand delay, and destroying them
                            // was the collapse delay.
                            Host(revision: stackFaceRevision) {
                                AnyView(fullscreenFace(width: layout.keypadSize.width, height: height))
                            }
                            .equatable()
                            .frame(width: layout.keypadSize.width, height: height)
                            .background(usesLed ? Theme.led : Theme.lcd)
                            .padding(.top, top)
                            .modifier(FullscreenFade(calc: calc, visibleWhenFull: true))
                        }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .task(id: PortraitRaster.cacheKey(
                    size: CGSize(width: layout.keypadSize.width - 4, height: layout.stackHeight - 4),
                    scale: displayScale, usesLed: usesLed
                )) {
                    let size = CGSize(width: layout.keypadSize.width - 4, height: layout.stackHeight - 4)
                    let scale = displayScale
                    let led = usesLed
                    await Task.detached(priority: .utility) {
                        PortraitRaster.prepare(size: size, scale: scale, usesLed: led)
                    }.value
                }
            }
        }
        .overlay { stopwatchStopLayer }
        .coordinateSpace(name: "watchFace")
        // Draw to the screen edges. The safe area on a real watch is a small
        // rectangle, which is what left the face floating in the middle.
        .ignoresSafeArea()
        .background {
            FaceBackground(calc: calc, usesLed: usesLed)
        }
        .overlay {
            if let currencyStatus {
                HStack(spacing: 5) {
                    if fetchingCurrency { ProgressView().controlSize(.mini) }
                    Text(currencyStatus).font(.caption2)
                }
                .padding(7)
                .background(.black, in: RoundedRectangle(cornerRadius: 7))
                .foregroundStyle(.white)
                .allowsHitTesting(false)
                .accessibilityElement(children: .combine)
            }
        }
        .onChange(of: [assignmentData, conversionData, keypadPagesData]) { _, _ in publishConfiguration() }
        .onChange(of: [usesLed, leftHanded, shiftLabels, stackXOnTop]) { _, _ in publishConfiguration() }
        .onChange(of: [savedAngleUnit, savedContrast]) { _, _ in publishConfiguration() }
        .onChange(of: syncPrograms) { _, _ in publishConfiguration() }
        .onChange(of: keypadMode) { _, mode in
            cancelCurrencyOperation()
            if let page = keypadPages.first(where: { $0.mode == mode }),
               (!page.hasG && calc.model.fMode) || (!page.hasF && calc.model.gMode) {
                calc.resetKeypadShifts()
            }
            publishLiveCalculator(calc.model)
        }
        .onChange(of: [hArmed, hWithG]) { _, _ in publishLiveCalculator(calc.model) }
        .background { KeyFeedbackView(feedback: keyFeedback) }
        .onReceive(calc.$model) { model in
            publishLiveCalculator(model)
            let next = CalculatorScreenState(model)
            if screen != next { screen = next }
            guard fullscreenEdge.shown != model.fullscreen else { return }
            fullscreenEdge.shown = model.fullscreen
            let isFull = model.fullscreen
            CalculatorStore.saveStackVisibility(isFull)
            if !isFull {
                if showsPortrait { showsPortrait = false }
                if showsOutpost { showsOutpost = false }
                if outpostPrepared { outpostPrepared = false }
                if showsSettings { showsSettings = false }
                if registerTab != .stack { registerTab = .stack }
            }
        }
        // The crown turns this view. One detent is one keystroke. Up redoes.
        // Low sensitivity is the coarsest step the system offers, and the
        // click is played on that same step, so the tick and the undo stay together.
        .sheet(item: $editingAssignment) { slot in
            let defaults = KeypadDefinitions.editorDefaults(slot.page, slot.code)
            let page = keypadPages.first { $0.mode == slot.page } ?? KeypadPage(mode: slot.page)
            let slots = [4, 9, Keypad.h.code].contains(slot.code) ? [] : page.slots
            KeyAssignmentEditor(title: Keypad.title(for: slot.code), slots: slots, keyCode: slot.code,
                                keypadUnits: KeypadDefinitions.keypadConversionUnits(page, assignments: keyAssignments, conversions: conversions),
                                xOnTop: stackXOnTop, initial: keyAssignments[slot.id] ?? defaults,
                                conversions: conversions, page: page, canDeletePage: keypadPages.count > 1,
                                existingKeypads: Set(keypadPages.map(\.mode)),
                                opensOnHelp: screenshotOpensHelp,
                                onPageAction: { updateKeypadPage($0, current: page) }, onRestore: { restoreAssignments($0, for: slot) }) { draft, pending in
                var updated = keyAssignments
                updated[slot.id] = draft == defaults ? nil : draft
                saveAssignments(updated, conversions: conversions.merging(pending) { _, choice in choice })
            }
        }
        .focusable()
        .focused($crownFocused)
        .focusEffectDisabled()
        .digitalCrownRotation(
            $crownValue,
            from: -100_000,
            through: 100_000,
            by: 1,
            sensitivity: .low,
            isContinuous: true,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: crownValue) { previous, current in
            let steps = Int(current.rounded()) - Int(previous.rounded())
            // A finger still down may roll its tap back. That tap is not on the crown tape yet.
            guard !stopwatchRunning, !showsOutpost, editingAssignment == nil, steps != 0,
                  !calc.hasHoldCheckpoint else { return }
            if registerTab == .storage {
                guard !showsSettings, !showsPortrait else { return }
                let current = storageRow ?? 0
                let last = max(0, calc.model.numberedRegisters.count - LCDView.visibleStorageRows)
                // Crown up is redo, and it also moves toward the later registers.
                withAnimation(.easeOut(duration: 0.16)) { storageRow = min(last, max(0, current + steps)) }
                return
            }
            guard abs(steps) < 8 else { return }
            clearStopwatchResult()
            applyCrown(steps: steps)
        }
        .onChange(of: editingAssignment != nil) { _, isEditing in
            crownFocused = !isEditing
        }
        .onChange(of: registerTab) { _, tab in
            publishLiveCalculator(calc.model)
            if tab != .storage { storageRow = nil }
            crownFocused = editingAssignment == nil
        }
        .onChange(of: isLuminanceReduced) { _, reduced in
            if reduced { saveBeforeSleep() }
            else { ConfigurationSync.shared.beginWakeSync() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                if !isLuminanceReduced { ConfigurationSync.shared.beginWakeSync() }
                ConfigurationSync.shared.drainLiveKeys()
                if editingAssignment == nil { crownFocused = true }
                audience.start()
                refreshRecentlyUsedCurrencies()
            } else {
                if phase == .background { audience.stop() }
                saveBeforeSleep()
            }
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            if scenePhase == .active { refreshRecentlyUsedCurrencies() }
        }
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in
            ConfigurationSync.shared.drainLiveKeys()
            guard editingAssignment == nil else { return }
            if !pendingSync.isEmpty && !calc.model.recMode && !calc.isExecutingProgram && !calc.hasHoldCheckpoint {
                let fields = pendingSync
                pendingSync.removeAll()
                applyConfiguration(fields)
            }
            if registerTab != .storage { WatchInput.releaseDelays() }
            if !crownFocused { crownFocused = true }
        }
        .onChange(of: angleUnit, initial: true) { _, unit in
            calc.angleUnit = unit
        }
        .onAppear {
            crownFocused = true
            WatchInput.releaseDelays()
            guard !restored else { return }
            restored = true
            if conversions[Keypad.cupsKey] == nil, let previous = conversions[Keypad.percentKey] {
                var migrated = conversions
                migrated[Keypad.cupsKey] = previous
                migrated.removeValue(forKey: Keypad.percentKey)
                if let data = try? JSONEncoder().encode(migrated) { conversionData = data }
            }
            if let saved = CalculatorStore.load() {
                calc.restore(saved)
                syncPrograms = saved.programs
            }
            ConfigurationSync.shared.apply = { applyConfiguration($0) }
            ConfigurationSync.shared.shareStopwatchUnlock(false)
            ConfigurationSync.shared.applyCalculationCopy = { applyCalculationCopy($0, expected: $1) }
            ConfigurationSync.shared.applyLivePractice = { snapshot in
                guard let snapshot else {
                    if practiceModel != nil {
                        practiceModel = nil
                        publishLiveCalculator(calc.model)
                    }
                    return
                }
                let decoder = JSONDecoder()
                decoder.nonConformingFloatDecodingStrategy = .convertFromString(
                    positiveInfinity: "+Infinity", negativeInfinity: "-Infinity", nan: "NaN"
                )
                guard let model = try? decoder.decode(RPNCalculator.Model.self, from: Data(snapshot.utf8)) else { return }
                practiceCalculator.restore(model)
                practiceModel = model
                publishLiveCalculator(calc.model)
            }
            ConfigurationSync.shared.acceptsLiveKeys = {
                editingAssignment == nil && !showsSettings &&
                    !showsPortrait && !showsOutpost && !stopwatchRunning &&
                    !calc.hasHoldCheckpoint
            }
            ConfigurationSync.shared.applyLiveClear = {
                hArmed = false
                hWithG = false
                pressKey(RPNCalculator.advancedFunctionKeys.lowerBound + 22, preservingStackView: true)
            }
            ConfigurationSync.shared.applyLiveStopwatch = { seconds in
                practiceModel = nil
                clearStopwatchResult()
                calc.pushStopwatchResult(seconds)
                commit()
            }
            ConfigurationSync.shared.applyLiveHistory = {
                practiceModel = nil
                applyCrown(steps: $0)
            }
            ConfigurationSync.shared.liveMirrorChanged = { enabled in
                if enabled { publishLiveCalculator(calc.model) }
            }
            ConfigurationSync.shared.applySequencedKeypad = { rawMode, previousMode in
                practiceModel = nil
                guard keypadMode.rawValue == previousMode,
                      let page = keypadPages.first(where: { $0.mode.rawValue == rawMode }) else { return }
                hArmed = false
                hWithG = false
                keypadMode = page.mode
                if (!page.hasG && calc.model.fMode) || (!page.hasF && calc.model.gMode) {
                    calc.resetKeypadShifts()
                }
            }
            ConfigurationSync.shared.update(configuration)
            if scenePhase == .active { refreshRecentlyUsedCurrencies() }
            audience.start()
            if let shot = ProcessInfo.processInfo.environment["RETRORPN_SHOT"] {
                applyScreenshot(shot)
            }
        }
    }

    /// Launch-only gallery frames. Absent unless the process was given RETRORPN_SHOT.
    private func applyScreenshot(_ name: String) {
        func tap(_ code: Int) { calc.press(row: code / 5, column: code % 5) }
        func showStack(_ open: Bool) {
            if calc.model.fullscreen != open { calc.pressDisplay() }
        }
        let sample = [11, 12, 13, 6, 17, 7, 8]
        let stack = [12, 14, 13, 14, 6, 14, 7]
        shiftLabels = name == "classic-led-g-labels"
        switch name {
        case "keypad-classic-lcd", "keypad-classic-led", "keypad-advanced-lcd", "keypad-advanced-led",
             "keypad-conversions-lcd", "keypad-conversions-led", "keypad-financial-lcd", "keypad-financial-led",
             "classic-led-g-labels":
            showStack(false)
            keypadMode = name.contains("advanced") ? .advanced
                : name.contains("conversions") ? .conversions
                : name.contains("financial") ? .financial
                : .classic
            usesLed = name.hasSuffix("led") || name.hasSuffix("g-labels")
            sample.forEach(tap)
            if name == "classic-led-g-labels" { tap(4) }
        case "settings":
            usesLed = true
            showStack(true)
            showsSettings = true
        case "registers-stack", "registers-statistics", "registers-tvm", "registers-storage":
            usesLed = true
            showStack(false)
            if name == "registers-stack" { stack.forEach(tap) }
            showStack(true)
            showsSettings = false
            registerTab = switch name {
            case "registers-statistics": .statistics
            case "registers-tvm": .financial
            case "registers-storage": .storage
            default: .stack
            }
        case "edit-key", "key-help":
            showStack(false)
            keypadMode = .advanced
            usesLed = true
            screenshotOpensHelp = name == "key-help"
            editingAssignment = AssignmentSlot(page: .advanced, code: 5)
        default:
            break
        }
    }

    @ViewBuilder
    private func stackButton(_ layout: FaceLayout) -> some View {
        let display = Color.clear.overlay(alignment: .top) {
            LCDView(calc: readoutCalculator, showsStack: false, usesLed: usesLed, contrast: contrast,
                    showsH: keypadPages.first { $0.mode == keypadMode }?.hasH == true, hArmed: hArmed, hWithG: hWithG,
                    censorsAudience: audience.shows, stopwatchClock: stopwatchUnlocked ? stopwatchClock : nil)
                .frame(width: layout.keypadSize.width, height: layout.displayHeight)
                .padding(.top, layout.topPad)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        display.overlay {
            DisplayTouch(clock: stopwatchClock, canStartStopwatch: stopwatchUnlocked,
                         onTap: { faceActions.openStack() },
                         onSwipe: { faceActions.stepHistory($0) },
                         onStopwatchStart: { faceActions.startStopwatch($0) })
        }
    }

    private var stopwatchStopLayer: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($touchingStopwatchStop) { _, touching, _ in touching = true }
                    .onChanged { _ in stopStopwatch(at: StopwatchClock.now) }
            )
            // Consume the whole stop contact, including its release over a key.
            .allowsHitTesting(stopwatchRunning || touchingStopwatchStop)
            .accessibilityHidden(!stopwatchRunning)
            .accessibilityLabel("Stop stopwatch")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { stopStopwatch(at: StopwatchClock.now) }
    }

    private func openStack() {
        clearStopwatchResult()
        toggleStack()
    }

    private func clearStopwatchResult() {
        stopwatchClock.clearResult()
    }

    private func startStopwatch(at release: TimeInterval) {
        guard stopwatchUnlocked, !stopwatchRunning else { return }
        cancelCurrencyOperation()
        stopwatchClock.start(at: release)
        stopwatchRunning = true
        publishLiveCalculator(calc.model)
    }

    private func stopStopwatch(at touchTime: TimeInterval) {
        guard let elapsed = stopwatchClock.stop(at: touchTime) else { return }
        stopwatchRunning = false
        ConfigurationSync.shared.noteLocalCalculationChange()
        calc.pushStopwatchResult(elapsed)
        commit()
    }

    /// The expanded face gives the stack labels, display theme, and portrait their own controls.
    private func fullscreenFace(width: CGFloat, height: CGFloat) -> some View {
        let stackWidth = width - 2
        let creditHeight = max(26, height - 32 - LCDView.idealStackHeight(width: width - 4))
        return Group {
            if showsSettings {
                settingsPage(width: width)
            } else {
                if showsPortrait || showsOutpost {
                    ZStack {
                        if outpostPrepared || showsOutpost {
                            OutpostGameView(usesLed: usesLed, isActive: showsOutpost, hasDiscoveredPrize: stopwatchUnlocked,
                                            onFindPrize: {
                                                stopwatchUnlocked = true
                                                ConfigurationSync.shared.shareStopwatchUnlock(true)
                                            }, onExit: collapseAll)
                                .allowsHitTesting(showsOutpost)
                                .accessibilityHidden(!showsOutpost)
                        }

                        if !showsOutpost {
                            FacePortraitView(usesLed: usesLed, onHowdy: showOutpost, onClose: collapseAll)
                                .padding(.horizontal, 1)
                                .background(usesLed ? Theme.led : Theme.lcd)
                        }
                    }
                } else {
                    VStack(spacing: 0) {
                        registerTabs
                        registerDisplay
                        creditRow(width: width - 4, height: creditHeight)
                    }
                    .frame(width: stackWidth)
                    .frame(maxHeight: .infinity)
                }
            }
        }
        .padding(.horizontal, showsSettings ? 2 : 1)
        .padding(.vertical, 2)
        .task(id: showsPortrait) {
            guard showsPortrait else {
                outpostPrepared = false
                return
            }
            // Let watchOS present the portrait before drawing the game's first frame.
            try? await Task.sleep(for: .milliseconds(30))
            if !Task.isCancelled { outpostPrepared = true }
        }
    }

    private func creditRow(width: CGFloat, height: CGFloat) -> some View {
        let textSize = max(7, width * 0.048)
        return HStack(spacing: 4) {
            ImmediateButton(action: { showsSettings = true }, expands: false) {
                HStack(spacing: 4) {
                    Image(systemName: "gearshape")
                        .font(.system(size: textSize * 1.8, weight: .semibold))
                    Text("RetroRPN")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .overlay(alignment: .bottom) {
                            Text(LCDView.marketingVersion)
                                .font(.system(size: max(6, textSize * 0.68), weight: .medium))
                                .fixedSize()
                                .alignmentGuide(.bottom) { $0[.top] }
                        }
                }
                .accessibilityLabel("Settings, RetroRPN \(LCDView.marketingVersion)")
            }
            Spacer(minLength: 4)
            Text("Ashley Feniello")
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in showPortraitImmediately() })
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { showPortraitImmediately() }
        }
        .font(.system(size: textSize, weight: .medium))
        .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
        .shadow(color: usesLed ? Theme.ledCredit.opacity(contrast.glowOpacity) : .clear, radius: 1.15)
        .padding(.horizontal, max(12, width * 0.065))
        .padding(.bottom, 6)
        .frame(height: height)
    }

    private var registerTabs: some View {
        HStack(spacing: 1) {
            displayCloseButton("Close registers")
            ForEach(RegisterTab.allCases, id: \.self) { tab in
                Button { registerTab = tab } label: {
                    Text(tab.rawValue)
                        .font(.caption2.weight(registerTab == tab ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background {
                            if registerTab == tab {
                                Capsule().fill((usesLed ? Theme.ledCredit : Theme.credit).opacity(0.16))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(registerTab == tab ? .isSelected : [])
            }
        }
        .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private var registerDisplay: some View {
        let stats = ["n", "Σx", "Σx²", "Σy", "Σy²", "Σxy"]
        let tvm = ["N", "i%", "PV", "PMT", "FV"]
        let model = practiceModel ?? calc.model
        let registers: [(label: String, value: Double)]? = switch registerTab {
        case .stack:
            nil
        case .statistics:
            Array(zip(stats, model.statistics.registers))
        case .financial:
            Array(zip(tvm, model.tvmRegisters))
        case .storage:
            model.numberedRegisters.enumerated().map { (String($0.offset), $0.element) }
        }
        // The five rows stay mounted. Opening the stack only changes opacity, so
        // the rows are not built or laid out on the tap. The revision leaves the
        // fullscreen flag out; the digits themselves follow the calculator.
        let display = KeptStack(revision: stackFaceRevision) {
            LCDView(calc: readoutCalculator, showsStack: true, registers: registers,
                    storagePosition: registerTab == .storage ? $storageRow : nil,
                    onStorageTap: registerTab == .storage ? { faceActions.collapse() } : nil,
                    usesLed: usesLed, contrast: contrast, showsH: keypadPages.first { $0.mode == keypadMode }?.hasH == true, showsCredit: false,
                    drawsChrome: false, stackXOnTop: stackXOnTop,
                    onLabelTap: registerTab == .stack ? { faceActions.flip() } : nil,
                    onDigitsTap: registerTab == .stack ? { faceActions.collapseStack() } : nil,
                    censorsAudience: audience.shows)
        }
        .equatable()
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Close registers", collapseAll)
        .id(registerTab)
        if registerTab == .statistics || registerTab == .financial {
            display.contentShape(Rectangle()).onTapGesture(perform: collapseAll)
        } else {
            display
        }
    }

    private func settingsPage(width: CGFloat) -> some View {
        VStack(spacing: 4) {
            displayCloseButton("Close settings")
                .frame(maxWidth: .infinity, alignment: .leading)
                // The clock is on the right. Inset the close control from the
                // rounded top-left corner so its whole circle stays visible.
                .padding(.leading, width * 0.065)
            setting("Display", value: usesLed ? "LED" : "LCD") { usesLed.toggle() }
            setting("Contrast", value: contrast == .medium ? "Med" : contrast.rawValue, showsContrastPreview: true) { savedContrast = contrast.next.rawValue }
            setting("Angles", value: angleUnit.rawValue) {
                let units = RPNCalculator.AngleUnit.allCases
                if let current = units.firstIndex(of: angleUnit) {
                    savedAngleUnit = units[(current + 1) % units.count].rawValue
                }
            }
            setting("Stack", value: stackXOnTop ? "Top down" : "Bottom up", action: flipStack)
            setting("Keypad", value: leftHanded ? "Left-handed" : "Right-handed") { leftHanded.toggle() }
            setting("Dynamic labels", value: shiftLabels ? "On" : "Off") { shiftLabels.toggle() }
        }
        .font(.system(.footnote, design: .monospaced).weight(.semibold))
        .foregroundStyle(usesLed ? Theme.ledCredit : Theme.credit)
        .buttonStyle(SettingsButtonStyle())
        .padding(.horizontal, 12)
        .padding(.top, 5)
        .padding(.bottom, 12)
    }

    private func displayCloseButton(_ title: String) -> some View {
        Button(action: collapseAll) {
            Label(title, systemImage: "xmark.circle")
                .labelStyle(.iconOnly)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func setting(_ title: String, value: String, showsContrastPreview: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button {
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction, action)
        } label: {
            HStack(spacing: 4) {
                Text(title)
                    .shadow(color: settingsGlow, radius: 1.15)
                Spacer(minLength: 2)
                Text(value)
                    .bold()
                    .shadow(color: settingsGlow, radius: 1.15)
                if showsContrastPreview {
                    ContrastPreview(usesLed: usesLed, contrast: contrast)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .padding(.horizontal, 6)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay { settingsButtonOutline }
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    private var settingsGlow: Color {
        usesLed ? Theme.ledCredit.opacity(contrast.glowOpacity) : .clear
    }

    private var settingsButtonOutline: some View {
        RoundedRectangle(cornerRadius: 3)
            .strokeBorder(usesLed ? Theme.ledCredit : Theme.credit.opacity(0.55))
            .allowsHitTesting(false)
    }

    private func flipStack() {
        stackXOnTop.toggle()
        StackOrder.xOnTop = stackXOnTop
    }

    private func collapseStack() {
        guard calc.model.fullscreen else { return }
        toggleStack()
    }

    private func bindFaceActions() {
        faceActions.collapse = { collapseAll() }
        faceActions.collapseStack = { collapseStack() }
        faceActions.flip = { flipStack() }
        faceActions.openStack = { openStack() }
        faceActions.stepHistory = { steps in
            guard !stopwatchRunning, editingAssignment == nil, !calc.hasHoldCheckpoint else { return }
            clearStopwatchResult()
            applyCrown(steps: steps)
        }
        faceActions.pressKey = { pressKey($0) }
        faceActions.editAssignment = { page, code in
            cancelCurrencyOperation()
            editingAssignment = AssignmentSlot(page: page, code: code)
        }
        faceActions.applyConversion = { applyConversion($0, reverse: $1) }
        faceActions.liveConversion = { applyConversion($0, reverse: $1, preservingStackView: true) }
        faceActions.liveKey = { pressKey($0, preservingStackView: true) }
        faceActions.enterDown = { keyFeedback.press() }
        faceActions.liveModel = { calc.model }
        faceActions.beginHold = {
            cancelCurrencyOperation()
            calc.beginHoldCheckpoint()
        }
        faceActions.finishHold = { cancelled in
            if cancelled { cancelCurrencyOperation() }
            calc.finishHoldCheckpoint(cancelled: cancelled)
            commit()
        }
        faceActions.startStopwatch = { startStopwatch(at: $0) }
    }

    fileprivate struct KeypadRevision: Equatable {
        var flashedCode: Int?
        var xOnTop: Bool
        var leftHanded: Bool
        var mode: KeypadMode
        var pages: [KeypadPage]
        var usesLed: Bool
        var hArmed: Bool
        var hWithG: Bool
        var fShift: Bool
        var gShift: Bool
        var shiftLabels: Bool
        var awaitingFixDigit: Bool
        var awaitingRegisterSelection: Bool
        var selectingTVMRegister: Bool
        var recording: Bool
        var screenSize: CGSize
        var keypadWidth: CGFloat
        var displayHeight: CGFloat
        var keypadHeight: CGFloat
        var gap: CGFloat
        var conversions: [Int: ConversionChoice]
        var assignments: [String: KeyAssignments]
        var contrast: DisplayContrast
        var stopwatchUnlocked: Bool
        var showsPractice: Bool
        var censorsAudience: Bool
    }

    private func keypadRevision(layout: FaceLayout, screenSize: CGSize) -> KeypadRevision {
        KeypadRevision(
            flashedCode: flashedCode, xOnTop: stackXOnTop, leftHanded: leftHanded, mode: keypadMode,
            pages: keypadPages, usesLed: usesLed, hArmed: hArmed, hWithG: hWithG,
            fShift: screen.fMode, gShift: screen.gMode, shiftLabels: shiftLabels,
            awaitingFixDigit: screen.awaitingFixDigit, awaitingRegisterSelection: screen.awaitingRegisterSelection,
            selectingTVMRegister: screen.selectingTVMRegister, recording: screen.recMode,
            screenSize: screenSize, keypadWidth: layout.keypadSize.width, displayHeight: layout.displayHeight,
            keypadHeight: layout.keypadSize.height, gap: layout.gap, conversions: conversions,
            assignments: keyAssignments, contrast: contrast, stopwatchUnlocked: stopwatchUnlocked,
            showsPractice: practiceModel != nil, censorsAudience: audience.shows
        )
    }

    /// Everything that changes the expanded rows except the stack digits, which
    /// follow the calculator on their own. Fullscreen is not part of it.
    private var stackFaceRevision: String {
        let model = practiceModel ?? calc.model
        let extra: String
        switch registerTab {
        case .stack:
            extra = ""
        case .statistics:
            extra = model.statistics.registers.map(\.description).joined(separator: ",")
        case .financial:
            extra = model.tvmRegisters.map(\.description).joined(separator: ",")
        case .storage:
            extra = model.numberedRegisters.map(\.description).joined(separator: ",")
        }
        let hasH = keypadPages.first { $0.mode == keypadMode }?.hasH == true
        return [
            usesLed ? "led" : "lcd", contrast.rawValue, registerTab.rawValue,
            String(storageRow ?? -1), stackXOnTop ? "top" : "bottom",
            audience.shows ? "censor" : "open", hasH ? "h" : "",
            showsSettings ? "settings" : "", showsPortrait ? "portrait" : "",
            showsOutpost ? "outpost" : "", outpostPrepared ? "ready" : "",
            angleUnit.rawValue, leftHanded ? "left" : "right", shiftLabels ? "shift" : "",
            practiceModel == nil ? "" : "practice", extra,
        ].joined(separator: "|")
    }

    private func toggleStack() {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) { calc.pressDisplay() }
    }

    private func showPortraitImmediately() {
        guard !showsPortrait else { return }
        withTransaction(Transaction(animation: nil)) {
            showsPortrait = true
        }
    }

    private func showOutpost() {
        withTransaction(Transaction(animation: nil)) {
            showsOutpost = true
        }
    }

    private func collapseAll() {
        outpostPrepared = false
        registerTab = .stack
        showsOutpost = false
        showsSettings = false
        showsPortrait = false
        collapseStack()
    }

    private func updateKeypadPage(_ action: KeyAssignmentEditor.PageAction, current: KeypadPage) {
        var pages = keypadPages
        guard let index = pages.firstIndex(where: { $0.mode == current.mode }) else { return }
        switch action {
        case .add(let template):
            let mode = template ?? KeypadMode(rawValue: "custom-" + UUID().uuidString)
            guard !pages.contains(where: { $0.mode == mode }) else { return }
            let newPage = KeypadPage.defaults.first { $0.mode == mode } ?? KeypadPage(mode: mode)
            pages.insert(newPage, at: index + 1)
            updateKeypadPages(pages, select: mode)
        case .delete:
            guard pages.count > 1 else { return }
            pages.remove(at: index)
            saveAssignments(keyAssignments.filter { !$0.key.hasPrefix(current.mode.rawValue + ".") },
                            conversions: current.mode == .conversions ? conversions.filter { $0.key >= 100 } : conversions)
            updateKeypadPages(pages, select: pages[min(index, pages.count - 1)].mode)
        case .toggleG, .toggleF, .toggleH:
            switch action {
            case .toggleG: pages[index].hasG.toggle()
            case .toggleF: pages[index].hasF.toggle()
            case .toggleH: pages[index].hasH.toggle()
            default: break
            }
            updateKeypadPages(pages, select: current.mode)
        }
    }

    private func restoreAssignments(_ scope: KeyAssignmentEditor.RestoreScope, for slot: AssignmentSlot) {
        var updated = keyAssignments
        var choices = conversions
        switch scope {
        case .key:
            updated.removeValue(forKey: slot.id)
            if slot.page == .conversions { choices.removeValue(forKey: slot.code) }
        case .keypad:
            updated = updated.filter { !$0.key.hasPrefix(slot.page.rawValue + ".") }
            if slot.page == .conversions { choices = choices.filter { $0.key >= 100 } }
            let defaults = KeypadPage.defaults.first { $0.mode == slot.page } ?? KeypadPage(mode: slot.page)
            updateKeypadPages(keypadPages.map { $0.mode == slot.page ? defaults : $0 }, select: slot.page)
        case .all:
            cancelCurrencyOperation()
            for request in pendingCurrencyRefreshes.values { request.task.cancel() }
            pendingCurrencyRefreshes.removeAll()
            currencyRetryAfter.removeAll()
            updated = [:]
            choices = [:]
            oldMultiplyG = 110
            oldMultiplyF = 45
            oldMultiplyH = 72
            let pages = KeypadPage.defaults
            updateKeypadPages(pages, select: pages.contains(where: { $0.mode == slot.page }) ? slot.page : .classic)
        }
        saveAssignments(updated, conversions: choices)
    }

    private func saveAssignments(_ assignments: [String: KeyAssignments], conversions: [Int: ConversionChoice]) {
        let retained = Set(assignments.values.flatMap { assignments in
            assignments.filter { $0.key != "Macro" }.values.compactMap { KeypadDefinitions.conversionReference($0)?.key }
        })
        let choices = conversions.filter { $0.key < 100 || retained.contains($0.key) }
        if let data = try? JSONEncoder().encode(choices) { conversionData = data }
        if let data = try? JSONEncoder().encode(assignments) { assignmentData = data }
    }

    private func saveConversion(_ choice: ConversionChoice?, at code: Int) {
        var updated = conversions
        updated[code] = choice
        if code == Keypad.cupsKey { updated.removeValue(forKey: Keypad.percentKey) }
        if let data = try? JSONEncoder().encode(updated) { conversionData = data }
    }

    private func warmDefaultCurrencies() {
        guard !didWarmDefaultCurrencies else { return }
        didWarmDefaultCurrencies = true
        for code in [12, 13] {
            guard conversions[code] == nil, let choice = ConversionEditor.defaultChoice(for: code) else { continue }
            saveConversion(choice, at: code)
            refreshCurrency(code, choice: choice)
        }
    }

    private func refreshRecentlyUsedCurrencies() {
        warmDefaultCurrencies()
        for (code, choice) in conversions {
            guard let used = choice.lastUsed, used.timeIntervalSinceNow > -ConversionChoice.quoteLifetime else { continue }
            refreshCurrency(code, choice: choice)
        }
    }

    private func cancelCurrencyOperation() {
        guard fetchingCurrency || currencyStatus != nil else { return }
        currencyOperation = UUID()
        currencyStatus = nil
        fetchingCurrency = false
    }

    @discardableResult
    private func refreshCurrency(_ code: Int, choice: ConversionChoice, onDemand: Bool = false) -> Task<ConversionChoice?, Never>? {
        guard choice.needsQuote || (choice.category == "Currency" && !choice.manual && choice.rate == nil) else { return nil }
        var comparable = choice
        comparable.lastUsed = nil
        if let pending = pendingCurrencyRefreshes[code], pending.choice == comparable { return pending.task }
        guard onDemand || (currencyRetryAfter[code] ?? .distantPast) <= Date() else { return nil }
        let request = comparable
        let task = Task { @MainActor () -> ConversionChoice? in
            defer {
                if pendingCurrencyRefreshes[code]?.choice == request { pendingCurrencyRefreshes[code] = nil }
            }
            do {
                var updated = try await choice.refreshingQuote()
                guard !Task.isCancelled, var current = conversions[code] else { return nil }
                updated.lastUsed = current.lastUsed
                current.lastUsed = nil
                guard current == request else { return nil }
                saveConversion(updated, at: code)
                return updated
            } catch {
                guard !Task.isCancelled else { return nil }
                currencyRetryAfter[code] = Date().addingTimeInterval(15 * 60)
                return nil
            }
        }
        pendingCurrencyRefreshes[code] = CurrencyRefresh(choice: request, task: task)
        return task
    }

    private func applyConversion(_ code: Int, reverse: Bool, preservingStackView: Bool = false) -> Bool {
        practiceModel = nil
        cancelCurrencyOperation()
        guard preservingStackView || !calc.model.fullscreen,
              var choice = conversions[code] ?? ConversionEditor.defaultChoice(for: code) else { return false }
        if choice.category == "Currency" && !choice.manual {
            choice.lastUsed = Date()
            saveConversion(choice, at: code)
            if let pending = refreshCurrency(code, choice: choice, onDemand: true) {
                let operation = currencyOperation
                currencyStatus = "Fetching rate…"
                fetchingCurrency = true
                Task { @MainActor in
                    let updated = await pending.value
                    guard operation == currencyOperation else { return }
                    fetchingCurrency = false
                    if let updated {
                        currencyStatus = nil
                        runConversion(updated, reverse: reverse, preservingStackView: preservingStackView)
                    } else {
                        currencyStatus = "Rate unavailable"
                    }
                }
                return true
            }
        }
        runConversion(choice, reverse: reverse, preservingStackView: preservingStackView)
        return true
    }

    private func runConversion(_ choice: ConversionChoice, reverse: Bool, preservingStackView: Bool) {
        guard let recipe = choice.recipe(reverse: reverse) else { return }
        keyFeedback.press()
        if !preservingStackView { ConfigurationSync.shared.noteLocalCalculationChange() }
        calc.pressConversion(recipe, preservingStackView: preservingStackView)
        commit()
    }

    private func pressKey(_ code: Int, preservingStackView: Bool = false) {
        practiceModel = nil
        if !preservingStackView {
            ConfigurationSync.shared.noteLocalCalculationChange()
        }
        clearStopwatchResult()
        cancelCurrencyOperation()
        audience.noteUse()
        let draws = ConfigurationSync.shared.liveRandomDraws
        ConfigurationSync.shared.liveRandomDraws = []
        if draws.isEmpty {
            calc.press(row: code / 5, column: code % 5, preservingStackView: preservingStackView)
        } else {
            calc.supplyRandom(draws) {
                calc.press(row: code / 5, column: code % 5, preservingStackView: preservingStackView)
            }
        }
        if code != 14 && code != RPNCalculator.exponentKey { keyFeedback.press() }
        commit()
    }

    /// Crown-up increases the detent and redoes one keystroke per click.
    private func applyCrown(steps: Int) {
        guard steps != 0 else { return }
        cancelCurrencyOperation()
        var changed = false
        var replayed: Int?
        if steps > 0 {
            for _ in 0..<steps where calc.redo() {
                changed = true
                replayed = calc.replayedKey
            }
        } else {
            for _ in 0..<(-steps) where calc.undo() {
                changed = true
                replayed = calc.replayedKey
            }
        }
        if let replayed { pulse(replayed) }
        if changed {
            practiceModel = nil
            ConfigurationSync.shared.noteLocalCalculationChange()
            publishLiveCalculator(calc.model)
            commit()
        }
    }

    /// Undo and redo have no finger on the key. Hold the same pressed look long
    /// enough to read in a recording, then let it up.
    private func pulse(_ code: Int) {
        flashToken += 1
        let token = flashToken
        if RPNCalculator.advancedFunctionKeys.contains(code) {
            flashedCode = Keypad.advancedFunctions[code - RPNCalculator.advancedFunctionKeys.lowerBound]
        } else {
            flashedCode = code == RPNCalculator.exponentKey ? 14 : code
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            if flashToken == token { flashedCode = nil }
        }
    }

    private struct LiveCalculatorFrame: Codable {
        let model: RPNCalculator.Model
        let keypad: String
        let hArmed: Bool
        let hWithG: Bool
        let undo: RPNCalculator.Model?
        let redo: RPNCalculator.Model?
        var watchRevision: Int? = nil
        var rejectedInput: Int? = nil
        var watchReadout: String? = nil
        var watchPresentation: String? = nil
        var wakeSyncToken: String? = nil
    }

    private func applyCalculationCopy(_ snapshot: String, expected: String) -> Bool {
        guard !calc.isExecutingProgram, !calc.hasHoldCheckpoint else { return false }
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "+Infinity", negativeInfinity: "-Infinity", nan: "NaN"
        )
        guard let proposed = try? decoder.decode(LiveCalculatorFrame.self, from: Data(snapshot.utf8)),
              let baseline = try? decoder.decode(LiveCalculatorFrame.self, from: Data(expected.utf8)),
              baseline.keypad == keypadMode.rawValue, baseline.hArmed == hArmed, baseline.hWithG == hWithG,
              CalculationCopyRule.accepts(expectedRevision: baseline.watchRevision,
                                           currentRevision: ConfigurationSync.shared.localCalculationRevision),
              keypadPages.contains(where: { $0.mode.rawValue == proposed.keypad }) else { return false }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "+Infinity", negativeInfinity: "-Infinity", nan: "NaN"
        )
        var current = calc.model
        var compared = baseline.model
        current.programs = []
        compared.programs = []
        current.fullscreen = false
        compared.fullscreen = false
        guard let currentData = try? encoder.encode(current),
              currentData == (try? encoder.encode(compared)) else { return false }
        practiceModel = nil
        calc.applySyncedCalculation(proposed.model)
        keypadMode = KeypadMode(rawValue: proposed.keypad)
        hArmed = proposed.hArmed
        hWithG = proposed.hWithG
        commit()
        return true
    }

    private func publishLiveCalculator(_ model: RPNCalculator.Model) {
        guard restored else { return }
        let undo = calc.undoPreview
        let redo = calc.redoPreview
        let keypad = keypadMode.rawValue
        let armed = hArmed
        let withG = hWithG
        let revision = ConfigurationSync.shared.localCalculationRevision
        let rejected = ConfigurationSync.shared.rejectedLiveInput
        let wakeToken = ConfigurationSync.shared.wakeSyncToken
        let presentation: String?
        if showsSettings || showsPortrait || showsOutpost || (model.fullscreen && registerTab != .stack) {
            presentation = "view"
        } else if !model.fullscreen && (stopwatchClock.ready || stopwatchClock.running ||
                                      stopwatchClock.elapsed(now: StopwatchClock.now) != nil) {
            presentation = "stopwatch"
        } else if practiceModel != nil {
            presentation = "practice"
        } else {
            presentation = nil
        }
        let displayModel = practiceModel ?? model
        ConfigurationSync.shared.sendLiveCalculator {
            let readout = calc.readout(for: 0, model: displayModel).debugText
            func compact(_ model: RPNCalculator.Model) -> RPNCalculator.Model {
                var state = model
                state.fullscreen = false
                // Finished programs already travel through configuration sync.
                guard state.programs.indices.contains(state.progNum) else { return state }
                let activeProgram = Array(state.programs[state.progNum].suffix(3_000))
                state.programs = Array(repeating: [], count: state.programs.count)
                state.programs[state.progNum] = activeProgram
                return state
            }
            let encoder = JSONEncoder()
            encoder.nonConformingFloatEncodingStrategy = .convertToString(
                positiveInfinity: "+Infinity", negativeInfinity: "-Infinity", nan: "NaN"
            )
            let frame = LiveCalculatorFrame(model: compact(model), keypad: keypad,
                                            hArmed: armed, hWithG: withG,
                                            undo: undo.map(compact), redo: redo.map(compact),
                                            watchRevision: revision, rejectedInput: rejected,
                                            watchReadout: readout, watchPresentation: presentation,
                                            wakeSyncToken: wakeToken)
            return (try? encoder.encode(frame)).map { String(decoding: $0, as: UTF8.self) }
        }
    }

    private func saveBeforeSleep() {
        commit()
        CalculatorStore.flush()
    }

    private func commit() {
        guard !calc.hasHoldCheckpoint else { return }
        CalculatorStore.save(calc.model)
        if !calc.model.recMode && syncPrograms != calc.model.programs { syncPrograms = calc.model.programs }
    }
}

private struct CalculatorScreenState: Equatable {
    let fMode: Bool
    let gMode: Bool
    let recMode: Bool
    let awaitingFixDigit: Bool
    let awaitingRegisterSelection: Bool
    let selectingTVMRegister: Bool

    init(_ model: RPNCalculator.Model) {
        fMode = model.fMode
        gMode = model.gMode
        recMode = model.recMode
        awaitingFixDigit = model.awaitingFixDigit
        awaitingRegisterSelection = model.awaitingRegisterSelection
        selectingTVMRegister = model.selectingTVMRegister
    }
}

/// Remembers the stack visibility without invalidating the calculator view.
private final class FullscreenEdge {
    var shown = false
}

/// Fades the keypad or the stack. Observes the calculator directly, so opening
/// the stack does not rebuild the rest of the face.
private struct FullscreenFade: ViewModifier {
    @ObservedObject var calc: RPNCalculator
    var visibleWhenFull: Bool

    func body(content: Content) -> some View {
        let shown = calc.model.fullscreen == visibleWhenFull
        content
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
    }
}

private struct FaceBackground: View {
    @ObservedObject var calc: RPNCalculator
    var usesLed: Bool

    var body: some View {
        (calc.model.fullscreen ? (usesLed ? Theme.led : Theme.lcd) : Theme.background)
            .ignoresSafeArea()
    }
}

private final class KeyFeedback: ObservableObject {
    @Published private(set) var count = 0

    func press() { count &+= 1 }
}

private struct KeyFeedbackView: View {
    @ObservedObject var feedback: KeyFeedback

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .sensoryFeedback(.impact(weight: .heavy), trigger: feedback.count)
    }
}

/// Show the press immediately without watchOS's default button fade.
private struct SettingsButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .transaction {
                $0.animation = nil
                $0.disablesAnimations = true
            }
    }
}

/// Keys fill the face. The LCD is only as tall as the digits, and starts just under the clock.
private struct FaceLayout {
    var topPad: CGFloat
    var bottomPad: CGFloat
    var gap: CGFloat
    var displayHeight: CGFloat
    var stackHeight: CGFloat
    var keypadSize: CGSize

    static func measure(_ size: CGSize) -> FaceLayout {
        // Clear of the clock. Three more points is about half a millimeter.
        let topPad = max(22, size.height * 0.112) + 6
        // The full-screen face extends beyond the safe area on rounded displays.
        // Leave room for the bottom corner legends while keeping the LCD under the clock.
        let bottomPad = max(8, size.height * 0.036)
        let side = max(4, size.width * 0.018)
        let width = max(1, size.width - side * 2)
        let height = max(1, size.height - topPad - bottomPad)
        // Close to the keys, with a visible gap so the LCD is not sitting on them.
        let gap = max(1.5, width * 0.008) + 1
        let keypadWidth = width
        let displayHeight = LCDView.compactDisplayHeight(width: keypadWidth - 6)
        let keypadHeight = max(1, height - displayHeight - gap)
        return FaceLayout(
            topPad: topPad,
            bottomPad: bottomPad,
            gap: gap,
            displayHeight: displayHeight,
            stackHeight: height,
            keypadSize: CGSize(width: keypadWidth, height: keypadHeight)
        )
    }
}

/// The window's flick gesture holds every touch for about a third of a second
/// while it decides the touch is not a scroll. There is no scroll view on this
/// screen, so that wait is the whole delay.
private enum WatchInput {
    private static var lastFullWalk = Date.distantPast

    static func releaseDelays() {
        let now = Date()
        guard now.timeIntervalSince(lastFullWalk) >= 0.25 else { return }
        lastFullWalk = now
        guard let appType = NSClassFromString("UIApplication") as? NSObject.Type,
              let app = appType.perform(NSSelectorFromString("sharedApplication"))?.takeUnretainedValue() as? NSObject else {
            return
        }
        var windows: [NSObject] = []
        if let window = object(app, "keyWindow") { windows.append(window) }
        if let list = object(app, "windows") as? NSArray {
            windows.append(contentsOf: list.compactMap { $0 as? NSObject })
        }
        for window in windows { walk(window) }
    }

    private static func walk(_ view: NSObject) {
        if let scroll = NSClassFromString("UIScrollView"), view.isKind(of: scroll) {
            // The crown is this scroll view's pan. Leave the pan enabled.
            setFalse(view, "delaysContentTouches")
            setFalse(view, "canCancelContentTouches")
        }
        if let gestures = object(view, "gestureRecognizers") as? NSArray {
            for case let gesture as NSObject in gestures {
                setFalse(gesture, "delaysTouchesBegan")
                setFalse(gesture, "delaysTouchesEnded")
                let name = NSStringFromClass(type(of: gesture)).lowercased()
                if name.contains("crown") || name.contains("pan") || name.contains("scroll") { continue }
                if name.contains("flick") || name.contains("longpress") {
                    setFalse(gesture, "enabled")
                }
            }
        }
        if let subs = object(view, "subviews") as? NSArray {
            for case let sub as NSObject in subs { walk(sub) }
        }
    }

    private static func object(_ object: NSObject, _ key: String) -> NSObject? {
        let sel = NSSelectorFromString(key)
        guard object.responds(to: sel) else { return nil }
        return object.perform(sel)?.takeUnretainedValue() as? NSObject
    }

    private static func setFalse(_ object: NSObject, _ key: String) {
        let setter = "set" + key.prefix(1).uppercased() + key.dropFirst() + ":"
        guard object.responds(to: NSSelectorFromString(setter)) else { return }
        object.setValue(false, forKey: key)
    }
}

/// Owns the display contact independently of the changing readout.
private struct DisplayTouch: View {
    let clock: StopwatchClock
    let canStartStopwatch: Bool
    var onTap: () -> Void
    var onSwipe: (Int) -> Void
    var onStopwatchStart: (TimeInterval) -> Void

    @State private var contact = Contact()
    @GestureState private var touching = false

    private final class Contact {
        var hold: Task<Void, Never>?
        var moved = false
    }

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($touching) { _, active, _ in active = true }
                    .onChanged { value in
                        guard !clock.running, !contact.moved else { return }
                        if hypot(value.translation.width, value.translation.height) > 9 {
                            reset()
                            contact.moved = true
                            return
                        }
                        guard canStartStopwatch, contact.hold == nil else { return }
                        contact.hold = Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(450))
                            if !Task.isCancelled { clock.showReady() }
                        }
                    }
                    .onEnded { value in
                        let dx = value.translation.width
                        let dy = value.translation.height
                        let tap = !contact.moved && hypot(dx, dy) <= 9
                        let start = canStartStopwatch && tap && clock.ready
                        reset(dismissReady: !start)
                        guard !clock.running else { return }
                        if abs(dx) >= 22, abs(dx) > abs(dy) {
                            onSwipe(dx < 0 ? -1 : 1)
                        } else if start {
                            onStopwatchStart(StopwatchClock.now)
                        } else if tap {
                            onTap()
                        }
                    }
            )
            .onChange(of: touching) { _, active in
                guard !active else { return }
                // A cancelled contact has no onEnded.
                Task { @MainActor in
                    await Task.yield()
                    if !touching { reset() }
                }
            }
            .onDisappear { reset() }
            .accessibilityLabel("Display, show the stack")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap() }
            .accessibilityActions {
                Button("Undo") { onSwipe(-1) }
                Button("Redo") { onSwipe(1) }
                if canStartStopwatch {
                    Button("Start stopwatch") { onStopwatchStart(StopwatchClock.now) }
                }
            }
    }

    private func reset(dismissReady: Bool = true) {
        contact.hold?.cancel()
        contact.hold = nil
        contact.moved = false
        if dismissReady { clock.dismissReady() }
    }
}

final class StopwatchClock: ObservableObject {
    private enum Phase {
        case idle
        case ready(previous: TimeInterval?)
        case running(TimeInterval)
        case stopped(TimeInterval)
    }

    @Published private var phase = Phase.idle

    var ready: Bool { if case .ready = phase { true } else { false } }
    var running: Bool { if case .running = phase { true } else { false } }

    static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    func elapsed(now: TimeInterval) -> TimeInterval? {
        switch phase {
        case .idle, .ready: nil
        case .running(let start): max(0, now - start)
        case .stopped(let seconds): seconds
        }
    }

    func showReady() {
        switch phase {
        case .idle: phase = .ready(previous: nil)
        case .stopped(let previous): phase = .ready(previous: previous)
        case .ready, .running: break
        }
    }

    func dismissReady() {
        if case .ready(let previous) = phase {
            phase = previous.map(Phase.stopped) ?? .idle
        }
    }

    func start(at release: TimeInterval) {
        phase = .running(release)
    }

    func stop(at touchTime: TimeInterval) -> TimeInterval? {
        guard case .running(let start) = phase, touchTime > start else { return nil }
        let elapsed = max(0, touchTime - start)
        phase = .stopped(elapsed)
        return floor(elapsed * 1000) / 1000
    }

    func clearResult() {
        if case .stopped = phase { phase = .idle }
    }
}

/// Uses Core Motion's fused attitude, with the last keypress as the viewing reference.
private final class WristAudience: ObservableObject {
    @Published private(set) var presenting = false
    var shows: Bool { presenting }
    private let motion = CMMotionManager()
    private var detector = WristAudienceDetector()
    private var upsideDown = false

    func start() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 0.05
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data, self.motion.isDeviceMotionActive else { return }
            self.upsideDown = data.gravity.y > (self.upsideDown ? 0.55 : 0.75)
            self.detector.observe(self.orientation(data), faceDown: data.gravity.z > 0.85, at: data.timestamp)
            self.publishPose()
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
        detector = WristAudienceDetector()
        upsideDown = false
        publishPose()
    }

    func noteUse() {
        guard let data = motion.deviceMotion, data.gravity.z <= 0.85 else { return }
        detector.recenter(on: orientation(data))
        publishPose()
    }

    private func orientation(_ data: CMDeviceMotion) -> WristAudienceDetector.Orientation {
        let attitude = data.attitude.quaternion
        return .init(x: attitude.x, y: attitude.y, z: attitude.z, w: attitude.w)
    }

    private func publishPose() {
        let shows = detector.presenting || upsideDown
        if presenting != shows { presenting = shows }
    }
}

/// Buttons inside the kept stack call through here, so the rows can stay mounted
/// while the actions still see the latest view state.
private final class FaceActions {
    var liveModel: () -> RPNCalculator.Model = { .init() }
    var collapse: () -> Void = {}
    var collapseStack: () -> Void = {}
    var flip: () -> Void = {}
    var openStack: () -> Void = {}
    var stepHistory: (Int) -> Void = { _ in }
    var pressKey: (Int) -> Void = { _ in }
    var editAssignment: (KeypadMode, Int) -> Void = { _, _ in }
    var applyConversion: (Int, Bool) -> Bool = { _, _ in false }
    var liveConversion: (Int, Bool) -> Bool = { _, _ in false }
    var liveKey: (Int) -> Void = { _ in }
    var enterDown: () -> Void = {}
    var beginHold: () -> Void = {}
    var finishHold: (Bool) -> Void = { _ in }
    var startStopwatch: (TimeInterval) -> Void = { _ in }
}

/// Holds the expanded readout still when nothing about it changed. Opening and
/// closing the stack is an opacity change on top of this, not a new layout.
private struct KeptStack<Revision: Equatable, Content: View>: View, Equatable {
    var revision: Revision
    @ViewBuilder var content: () -> Content

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.revision == rhs.revision }

    var body: some View { content() }
}

/// A concrete view, so an unchanged keypad or stack is not part of the parent's
/// generic type. SwiftUI was rebuilding the layout metadata for that whole tree
/// on every open and close.
private struct Host<Revision: Equatable>: View, Equatable {
    var revision: Revision
    var make: () -> AnyView

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.revision == rhs.revision }

    var body: some View { make() }
}

/// A user default that does not listen for changes. AppStorage does, so saving
/// the calculator was rebuilding the whole face.
@propertyWrapper
struct StoredDefault<Value>: DynamicProperty {
    @State private var stored: Value
    private let key: String
    private let save: (String, Value) -> Void

    var wrappedValue: Value {
        get { stored }
        nonmutating set {
            stored = newValue
            save(key, newValue)
        }
    }

    var projectedValue: Binding<Value> {
        Binding(get: { stored }, set: { newValue in
            stored = newValue
            save(key, newValue)
        })
    }

    private init(initial: Value, key: String, save: @escaping (String, Value) -> Void) {
        _stored = State(initialValue: initial)
        self.key = key
        self.save = save
    }
}

extension StoredDefault where Value == Bool {
    init(wrappedValue: Bool, _ key: String) {
        let initial = UserDefaults.standard.object(forKey: key) as? Bool ?? wrappedValue
        self.init(initial: initial, key: key) { UserDefaults.standard.set($1, forKey: $0) }
    }
}

extension StoredDefault where Value == Int {
    init(wrappedValue: Int, _ key: String) {
        let initial = UserDefaults.standard.object(forKey: key) as? Int ?? wrappedValue
        self.init(initial: initial, key: key) { UserDefaults.standard.set($1, forKey: $0) }
    }
}

extension StoredDefault where Value == String {
    init(wrappedValue: String, _ key: String) {
        let initial = UserDefaults.standard.string(forKey: key) ?? wrappedValue
        self.init(initial: initial, key: key) { UserDefaults.standard.set($1, forKey: $0) }
    }
}

extension StoredDefault where Value == Data {
    init(wrappedValue: Data, _ key: String) {
        let initial = UserDefaults.standard.data(forKey: key) ?? wrappedValue
        self.init(initial: initial, key: key) { UserDefaults.standard.set($1, forKey: $0) }
    }
}

extension StoredDefault where Value == KeypadMode {
    init(wrappedValue: KeypadMode, _ key: String) {
        let initial = UserDefaults.standard.string(forKey: key).flatMap(KeypadMode.init(rawValue:)) ?? wrappedValue
        self.init(initial: initial, key: key) { UserDefaults.standard.set($1.rawValue, forKey: $0) }
    }
}
