import CoreMotion
import OSLog
import SwiftUI
import UIKit
import WebKit

@main
struct CompanionApp: App {
    var body: some Scene {
        WindowGroup {
            CompanionView()
                .preferredColorScheme(.dark)
        }
    }
}

private struct CompanionView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var session = CompanionSession()
    @ObservedObject private var sync = ConfigurationSync.shared
    @State private var showsWatchWelcome = false
    @State private var setupCopy: ConfigurationSync.SetupCopy?
    @AppStorage("hasSeenWatchWelcome") private var hasSeenWatchWelcome = false

    var body: some View {
        @Bindable var session = session

        TabView(selection: $session.selection) {
            page(.calculator)
                .tabItem { Label("Calculator", systemImage: "plus.forwardslash.minus") }
                .tag(CompanionSession.Page.calculator)

            VStack(spacing: 0) {
                HStack(spacing: 1) {
                    Button { session.manual.goBack() } label: {
                        Image(systemName: "chevron.backward")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Back")
                    .disabled(!session.manualCanGoBack)
                    Button { session.manual.goForward() } label: {
                        Image(systemName: "chevron.forward")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Forward")
                    .disabled(!session.manualCanGoForward)
                    Spacer()
                }
                .buttonStyle(.borderless)
                Divider()
                page(.manual)
            }
            .tabItem { Label("Manual", systemImage: "book") }
            .tag(CompanionSession.Page.manual)
            watchSync
            .tabItem {
                Label { Text("Watch Sync") } icon: {
                    if showsSyncActivity { Image(uiImage: Self.watchActivityIcon) }
                    else { Image(systemName: "applewatch") }
                }
            }
            .badge(showsSyncWarning ? "!" : nil)
            .tag(CompanionSession.Page.sync)
        }
        .tint(Color(red: 0.93, green: 0.62, blue: 0.40))
        .background(Color.black.ignoresSafeArea())
        .onChange(of: scenePhase, initial: true) { _, phase in
            session.setForeground(phase == .active)
            if phase == .active && session.selection == .sync { sync.checkSetup() }
        }
        .onChange(of: shouldMirror, initial: true) { _, enabled in
            session.setLiveMirror(enabled, preserveCalculation: true)
        }
        .onChange(of: session.selection) { _, _ in
            session.resumeSelectedPageIfNeeded()
            if session.selection == .sync { sync.checkSetup() }
        }
        .onAppear {
            showsWatchWelcome = ProcessInfo.processInfo.environment["RETRORPN_SHOT"] == nil && !hasSeenWatchWelcome
        }
        .alert(item: $setupCopy) { copy in
            Alert(
                title: Text(copy.usePhone ? "Keep iPhone Changes" : "Keep Watch Changes"),
                message: Text(copy.usePhone
                    ? "Use the iPhone’s version of the conflicting setup and continue syncing?"
                    : "Use the Watch’s version of the conflicting setup and continue syncing?"),
                primaryButton: .destructive(Text("Copy and Sync")) { sync.copySetup(copy) },
                secondaryButton: .cancel()
            )
        }
        .alert("RetroRPN on Apple Watch", isPresented: $showsWatchWelcome) {
            Button("Got it") { hasSeenWatchWelcome = true }
        } message: {
            Text("Look for RetroRPN in your Apple Watch apps. If it isn’t installed yet, open the Watch app on your iPhone and look under Available Apps.")
        }
    }

    private var showsSyncWarning: Bool {
        sync.syncWithWatch && (sync.calculationConflict || sync.canCopySetup || sync.copyFailed ||
                               sync.setupCheckFailed || sync.calculationSyncStatus == .different)
    }

    private var showsSyncActivity: Bool {
        guard sync.syncWithWatch, !showsSyncWarning else { return false }
        if sync.watchConnection == .checking || sync.watchConnection == .unreachable { return true }
        guard sync.watchConnection == .reachable else { return false }
        return sync.checkingSetup || sync.copyingSetup || [.waiting, .pending, .stalled].contains(sync.calculationSyncStatus)
    }

    private static let watchActivityIcon: UIImage = {
        let size = CGSize(width: 34, height: 24)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIImage(systemName: "applewatch", withConfiguration: UIImage.SymbolConfiguration(pointSize: 19))?
                .withTintColor(.white, renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: 4, y: 2, width: 14, height: 20))
            UIImage(systemName: "arrow.triangle.2.circlepath", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11))?
                .withTintColor(.white, renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: 21, y: 8, width: 11, height: 9))
        }.withRenderingMode(.alwaysOriginal)
    }()

    private func retrySync() {
        sync.retrySetup()
    }

    private func setupFieldValue(_ value: String) -> String {
        value.count <= 120 ? value : String(value.prefix(117)) + "…"
    }

    private var shouldMirror: Bool {
        sync.syncWithWatch && sync.watchReachable && sync.isEnabled && !sync.configurationPaused
    }

    private var watchSync: some View {
        Form {
            Section {
                Toggle("Sync with Apple Watch", isOn: Binding(
                    get: { sync.syncWithWatch },
                    set: { sync.setSyncWithWatch($0) }
                ))
                .disabled(sync.copyingSetup)
                LabeledContent("Status", value: syncStatus)
                if sync.syncWithWatch && sync.watchReachable &&
                    (sync.copyFailed || sync.setupCheckFailed || [.stalled, .different].contains(sync.calculationSyncStatus)) {
                    Button("Retry Sync", action: retrySync)
                }
            } footer: {
                Text("Share the live calculator, keypads, settings, and macros with your Watch. Open RetroRPN on your Watch to connect.")
            }
            if sync.calculationConflict && sync.syncWithWatch && sync.watchReachable {
                Section("Choose a calculator state") {
                    Button("Keep Phone State") { session.resolveCalculationConflict(keepPhone: true) }
                    Button("Keep Watch State") { session.resolveCalculationConflict(keepPhone: false) }
                }
                Section("What differs") {
                    Text("The stack, registers, and active keypad are synced together. Your choice applies that device’s state to both devices.")
                        .foregroundStyle(.secondary)
                    if sync.calculationDifferences.isEmpty {
                        Text("The displayed values match. The devices may differ in how the current entry or operation is being tracked.")
                    }
                    ForEach(sync.calculationDifferences, id: \.label) { difference in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(difference.label).font(.headline)
                            LabeledContent("Phone", value: difference.phone)
                            LabeledContent("Watch", value: difference.watch)
                        }
                        .font(.subheadline)
                        .monospacedDigit()
                    }
                }
            }
            if sync.canCopySetup, let comparison = sync.setupComparison {
                Section("Choose which changes to keep") {
                    ForEach(comparison.fields) { field in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(field.field).font(.headline)
                            LabeledContent("Phone", value: setupFieldValue(field.phone))
                            LabeledContent("Watch", value: setupFieldValue(field.watch))
                        }
                        .font(.subheadline)
                    }
                    Button("Keep Watch Changes") { setupCopy = sync.prepareSetupCopy(usePhone: false) }
                    Button("Keep iPhone Changes") { setupCopy = sync.prepareSetupCopy(usePhone: true) }
                }
            }
        }
        .refreshable { retrySync() }
    }

    private var syncStatus: String {
        if !sync.syncWithWatch { return "Off" }
        switch sync.watchConnection {
        case .checking: return "Connecting…"
        case .unpaired: return "No paired Watch"
        case .appMissing: return "Install on Watch"
        case .unreachable: return "Waiting for Watch"
        case .reachable: break
        }
        if sync.copyingSetup || sync.checkingSetup { return "Syncing…" }
        if sync.setupCheckFailed { return "Couldn’t read Watch setup" }
        if sync.copyFailed {
            switch sync.setupCopyIssue {
            case "busy": return "Return to the Watch calculator"
            case "changed": return "Watch setup changed. Retry sync"
            case "notReady": return "Open RetroRPN on your Watch"
            default: return "Couldn’t apply setup changes"
            }
        }
        if sync.canCopySetup || sync.calculationConflict { return "Needs your choice" }
        switch sync.calculationSyncStatus {
        case .stalled: return "Waiting for Watch confirmation"
        case .different: return sync.calculationSyncDetail.isEmpty ? "Displays differ" : sync.calculationSyncDetail
        case .practice: return "Practice preview"
        case .otherView: return "Different views"
        case .confirmed where sync.setupComparison?.differences.isEmpty == true: return "In sync"
        default: return "Syncing…"
        }
    }

    private func page(_ page: CompanionSession.Page) -> some View {
        CompanionWebView(webView: session.webView(for: page))
            .overlay {
                if session.failedPages.contains(page) {
                    ContentUnavailableView {
                        Label("Couldn’t load \(page.title)", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text("This page is included in RetroRPN and can open offline.")
                    } actions: {
                        Button("Try again") { session.load(page) }
                            .buttonStyle(.bordered)
                    }
                    .background(.black)
                } else if !session.readyPages.contains(page) {
                    ProgressView("Opening \(page.title)…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black)
                }
            }
            .overlay(alignment: .topTrailing) {
                if page == .calculator {
                    Button { session.load(page) } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Reload calculator")
                }
            }
            .onAppear { session.loadIfNeeded(page) }
    }
}

@MainActor
@Observable
private final class CompanionSession: NSObject, WKNavigationDelegate {
    enum Page: CaseIterable {
        case calculator
        case manual
        case sync

        var title: String { self == .calculator ? "Calculator" : "Manual" }
        var filename: String { self == .calculator ? "index.html" : "manual.html" }
    }

    var selection = Page.calculator
    private(set) var failedPages: Set<Page> = []
    private(set) var readyPages: Set<Page> = []
    private var pendingPages: [Page: WKNavigation] = [:]
    private var deadlines: [Page: Task<Void, Never>] = [:]
    private var isForeground = false
    private let motion = CMMotionManager()
    private var showingAudience = false
    private var pendingMirrorFrame: (json: String, acknowledgedInput: Int)?
    private var presentingMirrorFrame = false
    private var pagesNeedingRecovery: Set<Page> = []
    private var pagesRetried: Set<Page> = []
    private var pagesAwaitingVerification: Set<Page> = []
    private let calculator = WKWebView()
    let manual = WKWebView()
    private(set) var manualCanGoBack = false
    private(set) var manualCanGoForward = false
    private var manualHistory: [NSKeyValueObservation] = []
    private let content = Bundle.main.resourceURL!
        .appendingPathComponent("docs", isDirectory: true)
        .resolvingSymlinksInPath()
    private let logger = Logger(subsystem: "com.tmf.retrorpn", category: "Companion pages")

    override init() {
        super.init()

        calculator.configuration.userContentController.addScriptMessageHandler(ConfigurationMessageHandler(), contentWorld: .page, name: "retrorpnConfiguration")
        let calculatorView: WKWebView = calculator
        let companion: CompanionSession = self
        ConfigurationSync.shared.applyLiveCalculator = { [weak companion] frame, acknowledgedInput in
            companion?.presentLiveFrame(frame, acknowledgedInput: acknowledgedInput)
        }
        ConfigurationSync.shared.completeCalculationCopy = { [weak companion] accepted in
            companion?.calculator.evaluateJavaScript("window.finishRetroRPNCalculationCopy(\(accepted));")
        }
        ConfigurationSync.shared.rejectLiveInput = { [weak companion] input in
            companion?.calculator.evaluateJavaScript("window.rejectRetroRPNLiveInput(\(input));")
        }
        ConfigurationSync.shared.apply = { [weak calculatorView] fields in
            Task { @MainActor in
                guard let calculatorView else { return }
                _ = try? await calculatorView.callAsyncJavaScript(
                    "window.applyRetroRPNConfiguration(fields);", arguments: ["fields": fields],
                    in: nil, contentWorld: WKContentWorld.page
                )
            }
        }
        if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           let encoded = try? JSONEncoder().encode(version) {
            calculator.configuration.userContentController.addUserScript(WKUserScript(
                source: "window.retroRPNBundleVersion = \(String(decoding: encoded, as: UTF8.self));",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        for page in [Page.calculator, .manual] {
            let webView = webView(for: page)
            let classes = page == .calculator ? "'companion', 'companion-calculator'" : "'companion'"
            let openPractice = page == .calculator
                ? "document.querySelector('.mobile-panels [data-panel=practice]')?.click();"
                : ""
            webView.configuration.userContentController.addUserScript(WKUserScript(
                source: "document.documentElement.classList.add(\(classes)); \(openPractice)",
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
            webView.navigationDelegate = self
            webView.isOpaque = false
            webView.backgroundColor = .clear
            webView.scrollView.backgroundColor = .clear
            webView.scrollView.bounces = page != .calculator
        }
        if ProcessInfo.processInfo.environment["RETRORPN_SHOT"] == "manual" {
            selection = .manual
        }
        manualHistory = [
            manual.observe(\.canGoBack, options: [.initial, .new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.updateManualHistory() }
            },
            manual.observe(\.canGoForward, options: [.initial, .new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in self?.updateManualHistory() }
            },
        ]
    }

    private func updateManualHistory() {
        manualCanGoBack = manual.canGoBack
        manualCanGoForward = manual.canGoForward
    }

    func webView(for page: Page) -> WKWebView {
        page == .calculator ? calculator : manual
    }

    private var mirrorDeliveryGeneration = 0

    private func presentLiveFrame(_ frame: String, acknowledgedInput: Int) {
        pendingMirrorFrame = (frame, acknowledgedInput)
        guard readyPages.contains(.calculator), !presentingMirrorFrame else { return }
        presentingMirrorFrame = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            var retry = true
            while let frame = pendingMirrorFrame, ConfigurationSync.shared.mirrorRequested,
                  readyPages.contains(.calculator) {
                pendingMirrorFrame = nil
                let generation = mirrorDeliveryGeneration
                do {
                    _ = try await calculator.callAsyncJavaScript(
                        "window.setRetroRPNLiveMirror(true); window.applyRetroRPNLiveCalculator(frame, acknowledgedInput);",
                        arguments: ["frame": frame.json, "acknowledgedInput": frame.acknowledgedInput],
                        in: nil, contentWorld: WKContentWorld.page
                    )
                    retry = true
                } catch {
                    logger.error("Could not deliver Watch update to calculator: \(error.localizedDescription, privacy: .public)")
                    if retry && generation == mirrorDeliveryGeneration &&
                        ConfigurationSync.shared.mirrorRequested && pendingMirrorFrame == nil {
                        retry = false
                        pendingMirrorFrame = frame
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                }
            }
            presentingMirrorFrame = false
        }
    }

    func resolveCalculationConflict(keepPhone: Bool) {
        calculator.evaluateJavaScript("window.resolveRetroRPNCalculationConflict(\(keepPhone));")
    }

    func setLiveMirror(_ enabled: Bool, preserveCalculation: Bool = false) {
        mirrorDeliveryGeneration += 1
        if !enabled {
            let hadLiveSession = ConfigurationSync.shared.mirrorRequested
            pendingMirrorFrame = nil
            if hadLiveSession {
                calculator.evaluateJavaScript("window.setRetroRPNLiveMirror(false, \(preserveCalculation));")
            }
        }
        ConfigurationSync.shared.requestLiveMirror(enabled)
    }

    func loadIfNeeded(_ page: Page) {
        if pagesNeedingRecovery.contains(page) {
            resumeSelectedPageIfNeeded()
            return
        }
        if pendingPages[page] == nil, !readyPages.contains(page), !failedPages.contains(page) {
            load(page)
        }
    }

    private func startAudienceDetection() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let gravity = data?.gravity.y else { return }
            Task { @MainActor in
                guard let self, self.isForeground else { return }
                let showing = gravity > (self.showingAudience ? 0.55 : 0.75)
                guard showing != self.showingAudience else { return }
                self.showingAudience = showing
                self.calculator.evaluateJavaScript("window.setRetroRPNAudience?.(\(showing));")
            }
        }
    }

    func setForeground(_ foreground: Bool) {
        isForeground = foreground
        if foreground {
            ConfigurationSync.shared.refreshLiveCalculation()
            startAudienceDetection()
            resumeSelectedPageIfNeeded()
            for (page, navigation) in pendingPages where deadlines[page] == nil {
                startDeadline(page, navigation: navigation)
                if pagesAwaitingVerification.contains(page) {
                    verifyPage(page, navigation: navigation)
                }
            }
        } else {
            motion.stopDeviceMotionUpdates()
            for deadline in deadlines.values { deadline.cancel() }
            deadlines.removeAll()
        }
    }

    func resumeSelectedPageIfNeeded() {
        guard isForeground, pagesNeedingRecovery.remove(selection) != nil else { return }
        pagesRetried.insert(selection)
        beginLoad(selection, reloadCurrentPage: selection == .manual)
    }

    func load(_ page: Page) {
        pagesNeedingRecovery.remove(page)
        pagesRetried.remove(page)
        beginLoad(page)
    }

    private func beginLoad(_ page: Page, reloadCurrentPage: Bool = false) {
        clearPendingLoad(page)
        failedPages.remove(page)
        readyPages.remove(page)
        let webView = webView(for: page)
        let file = content.appendingPathComponent(page.filename)
        guard FileManager.default.isReadableFile(atPath: file.path) else {
            showFailure(in: webView, reason: "Bundled document could not be opened", retry: false)
            return
        }
        let reload = reloadCurrentPage && webView.url?.isFileURL == true ? webView.reload() : nil
        guard let navigation = reload ?? webView.loadFileURL(file, allowingReadAccessTo: content) else {
            showFailure(in: webView, reason: "WebKit could not start the navigation")
            return
        }
        pendingPages[page] = navigation
        if isForeground { startDeadline(page, navigation: navigation) }
    }

    private func startDeadline(_ page: Page, navigation: WKNavigation) {
        deadlines[page] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self, isForeground, pendingPages[page] === navigation else { return }
            let webView = webView(for: page)
            clearPendingLoad(page)
            webView.stopLoading()
            showFailure(in: webView, reason: "Timed out waiting for the bundled page")
        }
    }

    private func clearPendingLoad(_ page: Page) {
        pendingPages.removeValue(forKey: page)
        pagesAwaitingVerification.remove(page)
        deadlines.removeValue(forKey: page)?.cancel()
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }

        if url.isFileURL {
            // The app bundle can be addressed with either /var or /private/var on device.
            let directory = content.pathComponents
            let destination = url.resolvingSymlinksInPath().standardizedFileURL.pathComponents
            guard destination.count > directory.count, destination.starts(with: directory) else {
                if action.navigationType != .linkActivated {
                    showFailure(in: webView, reason: "WebKit resolved a bundled page outside the content directory", retry: false)
                }
                return .cancel
            }
            if action.navigationType == .linkActivated, webView === manual, url.lastPathComponent == "index.html" {
                selection = .calculator
                return .cancel
            }
            return .allow
        }

        if action.navigationType == .linkActivated, url.scheme == "https" || url.scheme == "mailto" {
            await UIApplication.shared.open(url)
        }
        return .cancel
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let page: Page = webView === calculator ? .calculator : .manual
        guard pendingPages[page] === navigation else { return }
        pagesAwaitingVerification.insert(page)
        if isForeground { verifyPage(page, navigation: navigation) }
    }

    private func verifyPage(_ page: Page, navigation: WKNavigation) {
        let webView = webView(for: page)
        let check = page == .calculator
            ? "document.documentElement.dataset.calculatorReady === 'true'"
            : "document.querySelector('main.manual') !== null"
        webView.evaluateJavaScript(check) { [weak self] result, error in
            guard let self, self.pendingPages[page] === navigation else { return }
            if result as? Bool == true {
                self.clearPendingLoad(page)
                self.readyPages.insert(page)
                if page == .calculator {
                    self.calculator.evaluateJavaScript("window.setRetroRPNAudience?.(\(self.showingAudience));")
                }
                if page == .calculator, ConfigurationSync.shared.mirrorRequested {
                    self.pendingMirrorFrame = nil
                    self.setLiveMirror(true)
                }
                self.pagesRetried.remove(page)
            } else if self.isForeground {
                self.showFailure(in: webView, reason: error == nil
                    ? "Bundled page did not finish initializing"
                    : "Could not verify the bundled page")
            }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        reportNavigationError(error, navigation: navigation, in: webView)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        reportNavigationError(error, navigation: navigation, in: webView)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        showFailure(in: webView, reason: "WebKit content process stopped")
    }

    private func reportNavigationError(_ error: Error, navigation: WKNavigation?, in webView: WKWebView) {
        let page: Page = webView === calculator ? .calculator : .manual
        if page == .calculator || pendingPages[page] != nil {
            guard let pending = pendingPages[page], pending === navigation else { return }
        }
        let error = error as NSError
        guard !(error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled) else { return }
        showFailure(in: webView, reason: "\(error.domain) (\(error.code))")
    }

    private func showFailure(in webView: WKWebView, reason: String, retry: Bool = true) {
        let page: Page = webView === calculator ? .calculator : .manual
        clearPendingLoad(page)
        readyPages.remove(page)
        logger.error("Could not load \(page.filename, privacy: .public): \(reason, privacy: .public)")
        if retry, !pagesRetried.contains(page) {
            pagesNeedingRecovery.insert(page)
            // Start a fresh load after WebKit returns from the delegate callback.
            Task { [weak self] in self?.resumeSelectedPageIfNeeded() }
        } else {
            pagesNeedingRecovery.remove(page)
            failedPages.insert(page)
        }
    }
}

private struct CompanionWebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

@MainActor
private final class ConfigurationMessageHandler: NSObject, WKScriptMessageHandlerWithReply {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        if message.frameInfo.isMainFrame, message.frameInfo.request.url?.isFileURL == true,
           var fields = message.body as? ConfigurationSync.Configuration {
            if let code = fields["_liveKey"].flatMap(Int.init) {
                ConfigurationSync.shared.sendLiveKey(code, held: fields["_held"] == "true",
                                                     input: fields["_inputSequence"].flatMap(Int.init) ?? 0,
                                                     pending: fields["_pendingKeys"])
            } else if let snapshot = fields["_copyCalculation"], let expected = fields["_expectedCalculation"] {
                ConfigurationSync.shared.copyLiveCalculation(snapshot, expected: expected)
            } else if let token = fields["_watchWakeReady"] {
                ConfigurationSync.shared.acknowledgeWatchWake(token)
            } else if fields["_refreshLiveCalculation"] != nil {
                ConfigurationSync.shared.refreshLiveCalculation()
            } else if let status = fields["_calculationSyncStatus"],
                      let value = ConfigurationSync.CalculationSyncStatus(rawValue: status) {
                ConfigurationSync.shared.calculationSyncStatus = value
                ConfigurationSync.shared.calculationSyncDetail = fields["_calculationSyncDetail"] ?? ""
            } else if fields["_restartLiveSession"] != nil {
                ConfigurationSync.shared.requestLiveMirror(true)
            } else if let conflict = fields["_calculationConflict"] {
                ConfigurationSync.shared.calculationDifferences = fields["_calculationDifferences"]
                    .flatMap { try? JSONDecoder().decode([ConfigurationSync.CalculationDifference].self, from: Data($0.utf8)) } ?? []
                ConfigurationSync.shared.calculationConflict = conflict == "true"
            } else if let snapshot = fields["_practiceSnapshot"],
                      let sequence = fields["_practiceSequence"].flatMap(Int.init) {
                ConfigurationSync.shared.sendLivePractice(snapshot, sequence: sequence,
                    watchRevision: fields["_practiceWatchRevision"].flatMap(Int.init) ?? -1)

            } else if fields.count == 1, fields["_stopwatchUnlocked"] == "true" {
                ConfigurationSync.shared.shareStopwatchUnlock(true)
            } else {
                let initial = fields.removeValue(forKey: "_initial") != nil
                let unlocked = fields.removeValue(forKey: "_stopwatchUnlocked") == "true"
                ConfigurationSync.shared.update(fields, hydrating: initial)
                if initial { ConfigurationSync.shared.shareStopwatchUnlock(unlocked) }
            }
        }
        replyHandler(nil, nil)
    }
}
