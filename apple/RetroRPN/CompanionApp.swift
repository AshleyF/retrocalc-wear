import OSLog
import SwiftUI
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
    @State private var showsWatchWelcome = false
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
        }
        .tint(Color(red: 0.93, green: 0.62, blue: 0.40))
        .background(Color.black.ignoresSafeArea())
        .onChange(of: scenePhase, initial: true) { _, phase in
            session.setForeground(phase == .active)
        }
        .onChange(of: session.selection) { _, _ in
            session.resumeManualIfNeeded()
        }
        .onAppear {
            showsWatchWelcome = ProcessInfo.processInfo.environment["RETRORPN_SHOT"] == nil && !hasSeenWatchWelcome
        }
        .alert("RetroRPN on Apple Watch", isPresented: $showsWatchWelcome) {
            Button("Got it") { hasSeenWatchWelcome = true }
        } message: {
            Text("Look for RetroRPN in your Apple Watch apps. If it isn’t installed yet, open the Watch app on your iPhone and look under Available Apps.")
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

        var title: String { self == .calculator ? "Calculator" : "Manual" }
        var filename: String { self == .calculator ? "index.html" : "manual.html" }
    }

    var selection = Page.calculator
    private(set) var failedPages: Set<Page> = []
    private(set) var readyPages: Set<Page> = []
    private var pendingPages: [Page: WKNavigation] = [:]
    private var deadlines: [Page: Task<Void, Never>] = [:]
    private var isForeground = false
    private var manualNeedsRecovery = false
    private var manualRetryUsed = false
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

        for page in Page.allCases {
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

    func loadIfNeeded(_ page: Page) {
        if page == .manual, manualNeedsRecovery {
            resumeManualIfNeeded()
            return
        }
        if pendingPages[page] == nil, !readyPages.contains(page), !failedPages.contains(page) {
            load(page)
        }
    }

    func setForeground(_ foreground: Bool) {
        isForeground = foreground
        if foreground {
            resumeManualIfNeeded()
            if let navigation = pendingPages[.manual], deadlines[.manual] == nil {
                startDeadline(.manual, navigation: navigation)
            }
        } else {
            deadlines.removeValue(forKey: .manual)?.cancel()
        }
    }

    func resumeManualIfNeeded() {
        guard isForeground, selection == .manual, manualNeedsRecovery else { return }
        manualNeedsRecovery = false
        manualRetryUsed = true
        beginLoad(.manual, reloadCurrentPage: true)
    }

    func load(_ page: Page) {
        if page == .manual {
            manualNeedsRecovery = false
            manualRetryUsed = false
        }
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
        if page != .manual || isForeground { startDeadline(page, navigation: navigation) }
    }

    private func startDeadline(_ page: Page, navigation: WKNavigation) {
        deadlines[page] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self, pendingPages[page] === navigation else { return }
            let webView = webView(for: page)
            webView.stopLoading()
            showFailure(in: webView, reason: "Timed out waiting for the bundled page")
        }
    }

    private func clearPendingLoad(_ page: Page) {
        pendingPages.removeValue(forKey: page)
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
        let check = page == .calculator
            ? "document.documentElement.dataset.calculatorReady === 'true'"
            : "document.querySelector('main.manual') !== null"
        webView.evaluateJavaScript(check) { [weak self] result, error in
            guard let self, self.pendingPages[page] === navigation else { return }
            if result as? Bool == true {
                self.clearPendingLoad(page)
                self.readyPages.insert(page)
                if page == .manual { self.manualRetryUsed = false }
            } else {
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
        if let pending = pendingPages[page], pending !== navigation { return }
        let error = error as NSError
        guard !(error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled) else { return }
        showFailure(in: webView, reason: "\(error.domain) (\(error.code))")
    }

    private func showFailure(in webView: WKWebView, reason: String, retry: Bool = true) {
        let page: Page = webView === calculator ? .calculator : .manual
        clearPendingLoad(page)
        readyPages.remove(page)
        logger.error("Could not load \(page.filename, privacy: .public): \(reason, privacy: .public)")
        if page == .manual, retry, !manualRetryUsed {
            manualNeedsRecovery = true
            // Unwind the delegate callback before asking WebKit to navigate again.
            Task { [weak self] in self?.resumeManualIfNeeded() }
        } else {
            if page == .manual { manualNeedsRecovery = false }
            failedPages.insert(page)
        }
    }
}

private struct CompanionWebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
