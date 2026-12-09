import Combine
import Foundation
import OSLog
import RetroRPNEngine
import WatchConnectivity

/// JSON fragments keep the native preferences and bundled web calculator on the same wire format.
@MainActor
final class ConfigurationSync: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = ConfigurationSync()
    typealias Configuration = [String: String]

    private struct Field: Codable, Equatable {
        let value: String
        let clock: UInt64
        let author: String
        let base: UInt64?
    }

    private struct Packet: Codable {
        var version = 1
        var initialized: Bool
        var fields: [String: Field]
    }

    @Published private(set) var isEnabled = false
    @Published private(set) var configurationPaused = false
    @Published private(set) var copyingSetup = false
    @Published private(set) var watchReachable = false
    @Published private(set) var copyFailed = false
    @Published private(set) var setupCopyIssue: String?
    private let pauseStorageKey = "configurationSync.paused"
    private var local: Configuration?
    private var remote: Packet?
    private var saved: Packet?
    private var clock: UInt64 = 0
    private let storageKey = "configurationSync.v1"
    #if os(watchOS)
    private let author = "watch-" + UUID().uuidString
    #else
    private let author = "phone-" + UUID().uuidString
    #endif
    var apply: ((Configuration) -> Void)?
    private let stopwatchUnlockKey = "retrorpn.stopwatchUnlocked"

    func shareStopwatchUnlock(_ unlocked: Bool) {
        let defaults = UserDefaults.standard
        if unlocked { defaults.set(true, forKey: stopwatchUnlockKey) }
        if defaults.bool(forKey: stopwatchUnlockKey) {
            apply?(["stopwatchUnlocked": "true"])
        }
        if unlocked { publish() }
    }

    private func receiveStopwatchUnlock(_ unlocked: Bool) {
        guard unlocked, !configurationPaused else { return }
        if !UserDefaults.standard.bool(forKey: stopwatchUnlockKey) {
            shareStopwatchUnlock(true)
        }
    }

    struct CalculationDifference: Decodable {
        let label: String
        let phone: String
        let watch: String
    }

    @Published var calculationConflict = false
    @Published var calculationDifferences: [CalculationDifference] = []
    var completeCalculationCopy: ((Bool) -> Void)?
    var applyCalculationCopy: ((String, String) -> Bool)?
    var applyLivePractice: ((String?) -> Void)?
    var applySequencedKeypad: ((String, String) -> Void)?
    var liveMirrorChanged: ((Bool) -> Void)?
    var applyLiveCalculator: ((String, Int) -> Void)?
    var rejectLiveInput: ((Int) -> Void)?
    @Published private(set) var mirrorRequested = false
    @Published private(set) var mirrorReceiving = false
    enum CalculationSyncStatus: String { case waiting, pending, confirmed, stalled, different, practice, otherView }
    @Published var calculationSyncStatus: CalculationSyncStatus = .waiting
    @Published var calculationSyncDetail = ""
    #if os(iOS)
    enum WatchConnection: Equatable {
        case checking, unpaired, appMissing, unreachable, reachable
    }

    struct SetupFieldDifference: Equatable, Identifiable {
        let field: String
        let phone: String
        let watch: String
        var id: String { field }
    }

    struct SetupComparison: Equatable {
        /// Group names for every field that differs. An empty list means the setups match.
        let differences: [String]
        /// Fields the merge refused. The choice shows these, not every one-sided edit.
        let fields: [SetupFieldDifference]
    }

    struct SetupCopy: Identifiable {
        let usePhone: Bool
        fileprivate let phone: Configuration
        fileprivate let watch: Configuration
        let id = UUID()
    }

    @Published private(set) var syncWithWatch = true
    @Published private(set) var watchConnection: WatchConnection = .checking
    @Published private(set) var setupComparison: SetupComparison?
    @Published private(set) var checkingSetup = false
    @Published private(set) var setupCheckFailed = false
    private var setupGate = SetupRequestGate()
    private var verifiedWatchSetup: Configuration?
    private var lastMatchingSetup: Configuration?
    private let enabledStorageKey = "configurationSync.enabled"
    private let baselineStorageKey = "configurationSync.baseline"

    var canCopySetup: Bool {
        syncWithWatch && configurationPaused && watchReachable && isEnabled && !copyingSetup && !checkingSetup && !copyFailed &&
            setupComparison?.fields.isEmpty == false
    }
    #endif
    private var incomingFrames = LiveMessageOrder()
    private var incomingKeys = LiveMessageOrder()
    #if os(watchOS)
    private var subscribedBeforeSleep = false
    private(set) var wakeSyncToken: String?
    private var wakeInputs: [() -> Void] = []

    func beginWakeSync() {
        guard subscribedBeforeSleep, wakeSyncToken == nil else { return }
        let token = UUID().uuidString
        wakeSyncToken = token
        liveMirrorChanged?(true)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            self?.finishWakeSync(token)
        }
    }

    func performWatchInput(_ action: @escaping () -> Void) {
        if wakeSyncToken == nil { action() }
        else { wakeInputs.append(action) }
    }

    private func finishWakeSync(_ token: String) {
        guard wakeSyncToken == token else { return }
        wakeSyncToken = nil
        let inputs = wakeInputs
        wakeInputs.removeAll()
        inputs.forEach { $0() }
    }

    private var incomingPractice = LiveMessageOrder()
    private var pendingLiveKeys: [(sequence: Int, key: LiveKey)] = []
    #endif
    private var applyingLiveInput = false
    private(set) var localCalculationRevision = 0
    private(set) var rejectedLiveInput: Int?
    func noteLocalCalculationChange() {
        if !applyingLiveInput { localCalculationRevision += 1 }
    }
    private var liveSequence = 0
    private var liveFrame: (encode: () -> String?, acknowledgedInput: Int)?
    private var sentLiveFrame: (encode: () -> String?, acknowledgedInput: Int)?
    private var frameFlight = LiveFrameFlight()
    private var inFlightSequence: Int?
    private let liveFrameTimeout: UInt64 = 3_000_000_000
    private let liveLogger = Logger(subsystem: "com.tmf.retrorpn", category: "Live Watch")
    private struct SequencedLiveKey: Decodable {
        let sequence: Int
        let code: Int
        let held: Bool
        let keypad: String?
        let previousKeypad: String?
        let watchRevision: Int?
        let randomValues: [Double]?
        let stopwatchSeconds: Double?
    }
    struct LiveKey {
        let code: Int
        let held: Bool
        var keypad: String? = nil
        var previousKeypad: String? = nil
        var watchRevision: Int? = nil
        var randomValues: [Double] = []
        var stopwatchSeconds: Double? = nil
    }
    /// Draws for the phone key currently being executed. Empty for a watch key.
    var liveRandomDraws: [Double] = []
    let liveKeys = PassthroughSubject<LiveKey, Never>()
    var applyLiveHistory: ((Int) -> Void)?
    var applyLiveStopwatch: ((Double) -> Void)?
    var applyLiveClear: (() -> Void)?
    var acceptsLiveKeys: (() -> Bool)?

    func requestLiveMirror(_ enabled: Bool) {
        mirrorRequested = enabled
        mirrorReceiving = false
        calculationSyncStatus = .waiting
        incomingFrames.begin(enabled ? UUID().uuidString : "")
        rejectLiveInput?(0)
        sendMirrorRequest()
    }

    func acknowledgeWatchWake(_ token: String) {
        guard mirrorRequested, canSendLive else { return }
        WCSession.default.sendMessage(["wakeReady": token, "subscription": incomingFrames.subscription],
                                      replyHandler: nil, errorHandler: nil)
    }

    func refreshLiveCalculation() {
        if mirrorRequested { sendMirrorRequest() }
    }

    private func sendMirrorRequest() {
        guard canSendLive else { return }
        WCSession.default.sendMessage(["mirrorSubscription": incomingFrames.subscription], replyHandler: nil, errorHandler: nil)
    }

    private var canSendLive: Bool {
        isEnabled && WCSession.isSupported() && WCSession.default.activationState == .activated && WCSession.default.isReachable
    }

    /// Send immediately when idle and keep only the latest frame during bursts.
    func sendLiveCalculator(_ frame: @escaping () -> String?) {
        guard canSendLive, !incomingKeys.subscription.isEmpty else { return }
        liveFrame = (frame, incomingKeys.latest)
        guard inFlightSequence == nil, !applyingLiveInput else { return }
        flushLiveCalculator()
    }

    private func flushLiveCalculator(retry: Bool = true) {
        guard canSendLive, !incomingKeys.subscription.isEmpty, let frame = liveFrame else {
            liveFrame = nil
            return
        }
        liveFrame = nil
        guard let json = frame.encode() else {
            liveFrame = frame
            return
        }
        sentLiveFrame = frame
        liveSequence += 1
        let sequence = liveSequence
        inFlightSequence = sequence
        let sentAt = DispatchTime.now().uptimeNanoseconds
        frameFlight.start(sequence, at: sentAt)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(3))
            self?.expireLiveFrame(sequence)
        }
        WCSession.default.sendMessage(
            ["mirrorFrame": json, "subscription": incomingKeys.subscription, "sequence": sequence, "acknowledgedInput": frame.acknowledgedInput],
            replyHandler: { [weak self] _ in
                let milliseconds = Double(DispatchTime.now().uptimeNanoseconds - sentAt) / 1_000_000
                Task { @MainActor in
                    self?.liveLogger.debug("Live frame acknowledgment: \(milliseconds, privacy: .public) ms")
                    self?.finishLiveFrame(sequence)
                }
            },
            errorHandler: { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.inFlightSequence == sequence else { return }
                    self.inFlightSequence = nil
                    self.frameFlight.finish(sequence)
                    if self.liveFrame != nil {
                        self.flushLiveCalculator()
                    } else if retry {
                        self.liveFrame = frame
                        self.flushLiveCalculator(retry: false)
                    }
                }
            }
        )
    }

    private func finishLiveFrame(_ sequence: Int) {
        guard inFlightSequence == sequence else { return }
        inFlightSequence = nil
        frameFlight.finish(sequence)
        sentLiveFrame = nil
        flushLiveCalculator()
    }

    private func expireLiveFrame(_ sequence: Int) {
        guard inFlightSequence == sequence,
              frameFlight.expire(at: DispatchTime.now().uptimeNanoseconds, after: liveFrameTimeout) else { return }
        inFlightSequence = nil
        if liveFrame == nil { liveFrame = sentLiveFrame }
        flushLiveCalculator(retry: false)
    }

    #if os(watchOS)
    func drainLiveKeys() {
        guard !pendingLiveKeys.isEmpty, canSendLive, acceptsLiveKeys?() == true else { return }
        let keys = pendingLiveKeys
        pendingLiveKeys.removeAll(keepingCapacity: true)
        applyingLiveInput = true
        for (sequence, key) in keys {
            guard rejectedLiveInput == nil else { break }
            guard incomingKeys.accept(sequence, subscription: incomingKeys.subscription) else { continue }
            if let revision = key.watchRevision, revision != localCalculationRevision {
                rejectedLiveInput = rejectedLiveInput ?? sequence
                continue
            }
            if key.code == -3, let keypad = key.keypad, let previous = key.previousKeypad {
                applySequencedKeypad?(keypad, previous)
            } else if key.code == -1 || key.code == -2 {
                applyLiveHistory?(key.code == -1 ? -1 : 1)
            } else if key.code == -5 {
                applyLiveClear?()
            } else if key.code == -4, let seconds = key.stopwatchSeconds, seconds.isFinite, seconds >= 0 {
                applyLiveStopwatch?(seconds)
            } else {
                liveKeys.send(key)
            }
        }
        applyingLiveInput = false
        liveMirrorChanged?(true)
    }
    #endif

    func sendLiveKey(_ code: Int, held: Bool, input: Int, pending: String?, retries: Int = 2) {
        guard mirrorRequested, canSendLive else { return }
        let subscription = incomingFrames.subscription
        var message: [String: Any] = ["mirrorKey": code, "held": held, "input": input, "subscription": subscription]
        if let pending { message["pendingKeys"] = pending }
        WCSession.default.sendMessage(message, replyHandler: nil, errorHandler: { [weak self] _ in
            Task { @MainActor in
                guard retries > 0 else { return }
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, self.incomingFrames.subscription == subscription else { return }
                self.sendLiveKey(code, held: held, input: input, pending: pending, retries: retries - 1)
            }
        })
    }

    func copyLiveCalculation(_ snapshot: String, expected: String) {
        guard mirrorRequested, canSendLive else {
            completeCalculationCopy?(false)
            return
        }
        let subscription = incomingFrames.subscription
        WCSession.default.sendMessage(
            ["copyCalculation": snapshot, "expectedCalculation": expected, "subscription": subscription],
            replyHandler: { [weak self] reply in
                let accepted = reply["accepted"] as? Bool ?? false
                let sequence = reply["sequence"] as? Int ?? 0
                Task { @MainActor in
                    guard let self, self.incomingFrames.subscription == subscription else { return }
                    if accepted { _ = self.incomingFrames.accept(sequence, subscription: subscription) }
                    self.completeCalculationCopy?(accepted)
                }
            },
            errorHandler: { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.incomingFrames.subscription == subscription else { return }
                    self.completeCalculationCopy?(false)
                }
            }
        )
    }

    func sendLivePractice(_ snapshot: String, sequence: Int, watchRevision: Int) {
        guard mirrorRequested, canSendLive else { return }
        WCSession.default.sendMessage(
            ["practiceSnapshot": snapshot, "subscription": incomingFrames.subscription,
             "sequence": sequence, "watchRevision": watchRevision],
            replyHandler: nil, errorHandler: nil
        )
    }

    private override init() {
        super.init()
        #if os(iOS)
        let preferences = UserDefaults.standard
        syncWithWatch = preferences.object(forKey: enabledStorageKey) as? Bool ??
            !preferences.bool(forKey: pauseStorageKey)
        lastMatchingSetup = preferences.dictionary(forKey: baselineStorageKey) as? Configuration
        configurationPaused = !syncWithWatch || preferences.bool(forKey: pauseStorageKey)
        #endif
        if let data = UserDefaults.standard.data(forKey: storageKey) {
            saved = try? JSONDecoder().decode(Packet.self, from: data)
            clock = saved?.fields.values.map(\.clock).max() ?? 0
            isEnabled = saved?.initialized == true
        }
    }

    func update(_ configuration: Configuration, hydrating: Bool = false) {
        var normalized = configuration.compactMapValues { value -> String? in
            guard let object = try? JSONSerialization.jsonObject(with: Data(value.utf8), options: .fragmentsAllowed),
                  let data = try? JSONSerialization.data(withJSONObject: object, options: [.fragmentsAllowed, .sortedKeys])
            else { return nil }
            return String(decoding: data, as: UTF8.self)
        }
        guard !normalized.isEmpty else { return }
        for key in (local?.keys.sorted() ?? saved?.fields.keys.sorted() ?? [])
            where key.hasPrefix("key.") && normalized[key] == nil { normalized[key] = "null" }
        guard normalized != local else { return }
        if hydrating, let local {
            let changed = local.filter { normalized[$0.key] != $0.value }
            if !changed.isEmpty { apply?(changed) }
            return
        }
        let previous = local
        local = normalized
        #if os(iOS)
        updateSetupComparison()
        #endif
        if isEnabled && !configurationPaused {
            if let previous {
                for (key, value) in normalized where previous[key] != value {
                    let current = saved?.fields[key]
                    let base = current?.author.hasPrefix("phone-") == true ? current?.base : current?.clock
                    saved?.fields[key] = stamp(value, base: base)
                }
                persist()
            } else if let saved {
                deliver(saved.fields.mapValues(\.value))
            }
        }
        if WCSession.isSupported(), WCSession.default.delegate == nil {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
        reconcile()
        publish()
    }

    #if os(iOS)
    private func updateWatchConnection() {
        guard WCSession.isSupported() else {
            watchConnection = .unpaired
            return
        }
        let session = WCSession.default
        if session.activationState != .activated { watchConnection = .checking }
        else if !session.isPaired { watchConnection = .unpaired }
        else if !session.isWatchAppInstalled { watchConnection = .appMissing }
        else { watchConnection = watchReachable ? .reachable : .unreachable }
        if watchConnection != .reachable {
            setupGate.cancel()
            checkingSetup = false
            verifiedWatchSetup = nil
            updateSetupComparison()
        }
    }

    private func updateSetupComparison() {
        guard watchReachable, let local, let watch = verifiedWatchSetup else {
            setupComparison = nil
            return
        }
        let keys = Set(local.keys).union(watch.keys)
        let differing = keys.filter { (local[$0] ?? "null") != (watch[$0] ?? "null") }.sorted()
        if differing.isEmpty, lastMatchingSetup != local {
            lastMatchingSetup = local
            UserDefaults.standard.set(local, forKey: baselineStorageKey)
        }
        let conflicts = differing.filter { key in
            guard let baseline = lastMatchingSetup else { return true }
            let prior = baseline[key] ?? "null"
            let phone = local[key] ?? "null"
            let remote = watch[key] ?? "null"
            return phone != prior && remote != prior
        }
        let groups = [
            ("Keypads and conversions", differing.contains { $0 == "layout" || $0.hasPrefix("key.") }),
            ("Settings", differing.contains { $0 != "layout" && !$0.hasPrefix("key.") && !$0.hasPrefix("macro.") }),
            ("Macros", differing.contains { $0.hasPrefix("macro.") })
        ]
        let fields = conflicts.map {
            SetupFieldDifference(field: $0, phone: local[$0] ?? "null", watch: watch[$0] ?? "null")
        }
        setupComparison = SetupComparison(differences: groups.filter { $0.1 }.map { $0.0 }, fields: fields)
    }

    func setSyncWithWatch(_ enabled: Bool) {
        guard syncWithWatch != enabled, !copyingSetup else { return }
        syncWithWatch = enabled
        UserDefaults.standard.set(enabled, forKey: enabledStorageKey)
        pauseConfiguration()
        if enabled {
            if !isEnabled {
                configurationPaused = false
                UserDefaults.standard.set(false, forKey: pauseStorageKey)
                reconcile()
                publish()
            }
            checkSetup()
        } else {
            setupGate.cancel()
            checkingSetup = false
            verifiedWatchSetup = nil
            updateSetupComparison()
        }
    }

    func retrySetup() {
        guard !copyingSetup else { return }
        setupGate.cancel()
        checkingSetup = false
        watchReachable = WCSession.default.isReachable
        checkSetup()
        refreshLiveCalculation()
    }

    func checkSetup() {
        updateWatchConnection()
        guard syncWithWatch, watchConnection == .reachable, !checkingSetup, !copyingSetup else { return }
        let request = setupGate.start()
        checkingSetup = true
        setupCheckFailed = false
        copyFailed = false
        WCSession.default.sendMessage(["readSetup": true], replyHandler: { [weak self] reply in
            let data = reply["configuration"] as? Data
            let current = reply["currentSetup"] as? Configuration
            Task { @MainActor in self?.finishSetupCheck(request, data: data, current: current) }
        }, errorHandler: { [weak self] error in
            Task { @MainActor in
                self?.liveLogger.error("Watch setup request failed: \(error.localizedDescription, privacy: .public)")
                self?.finishSetupCheck(request, data: nil)
            }
        })
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(8))
            self?.finishSetupCheck(request, data: nil)
        }
    }

    private func finishSetupCheck(_ request: UUID, data: Data?, current: Configuration? = nil) {
        guard setupGate.acceptsReply(request, hasData: data != nil) else { return }
        guard let data else {
            guard setupGate.timeOut(request) else { return }
            checkingSetup = false
            verifiedWatchSetup = nil
            setupCheckFailed = true
            updateSetupComparison()
            return
        }
        setupGate.complete(request)
        checkingSetup = false
        setupCheckFailed = false
        guard let packet = try? JSONDecoder().decode(Packet.self, from: data),
              packet.version == 1 else {
            verifiedWatchSetup = nil
            setupCheckFailed = true
            updateSetupComparison()
            return
        }
        receive(data)
        verifiedWatchSetup = current ?? packet.fields.mapValues(\.value)
        updateSetupComparison()
        if configurationPaused { resumeMatchingSetup() }
    }

    private func mergedSetup(preferPhone: Bool?) -> Configuration? {
        guard let local, let watch = verifiedWatchSetup else { return nil }
        return SetupReconciliation.merge(phone: local, watch: watch, baseline: lastMatchingSetup,
                                         preferPhone: preferPhone)
    }

    private func resumeMatchingSetup() {
        guard syncWithWatch, watchReachable, !checkingSetup else { return }
        if setupComparison?.differences.isEmpty != true {
            guard let merged = mergedSetup(preferPhone: nil),
                  let copy = prepareSetupCopy(usePhone: false) else { return }
            sendSetupCopy(copy, selected: merged)
            return
        }
        configurationPaused = false
        UserDefaults.standard.set(false, forKey: pauseStorageKey)
        reconcile()
        receiveStopwatchUnlock(WCSession.default.receivedApplicationContext["stopwatchUnlocked"] as? Bool == true)
        publish()
    }

    func pauseConfiguration() {
        configurationPaused = true
        UserDefaults.standard.set(true, forKey: pauseStorageKey)
    }

    func prepareSetupCopy(usePhone: Bool) -> SetupCopy? {
        guard canCopySetup, let local, let verifiedWatchSetup else { return nil }
        return SetupCopy(usePhone: usePhone, phone: local, watch: verifiedWatchSetup)
    }

    func copySetup(_ copy: SetupCopy) {
        guard canSendLive, canCopySetup, local == copy.phone, verifiedWatchSetup == copy.watch else {
            copyFailed = true
            checkSetup()
            return
        }
        guard let merged = mergedSetup(preferPhone: copy.usePhone) else { return }
        sendSetupCopy(copy, selected: merged)
    }

    private func sendSetupCopy(_ copy: SetupCopy, selected: Configuration) {
        pauseConfiguration()
        copyingSetup = true
        copyFailed = false
        setupCopyIssue = nil
        let request: [String: Any] = [
            "copySetup": true, "phoneSetup": selected, "expectedWatchSetup": copy.watch, "clock": String(clock)
        ]
        WCSession.default.sendMessage(request, replyHandler: { [weak self] response in
            let data = response["configuration"] as? Data
            let issue = response["setupIssue"] as? String
            Task { @MainActor in
                guard let self else { return }
                self.copyingSetup = false
                guard let data, let packet = try? JSONDecoder().decode(Packet.self, from: data),
                      packet.version == 1, packet.initialized else {
                    self.setupCopyIssue = issue
                    self.copyFailed = true
                    return
                }
                // Keep any newer iPhone edits separate if they were made while the copy was in flight.
                if self.syncWithWatch && self.local == copy.phone {
                    self.configurationPaused = false
                    UserDefaults.standard.set(false, forKey: self.pauseStorageKey)
                }
                self.verifiedWatchSetup = packet.fields.mapValues(\.value)
                self.receive(data, checkingForConflicts: false)
                self.updateSetupComparison()
                self.receiveStopwatchUnlock(WCSession.default.receivedApplicationContext["stopwatchUnlocked"] as? Bool == true)
            }
        }, errorHandler: { [weak self] _ in
            Task { @MainActor in
                self?.copyingSetup = false
                self?.copyFailed = true
            }
        })
    }
    #endif

    private func stamp(_ value: String, base: UInt64? = nil) -> Field {
        clock += 1
        return Field(value: value, clock: clock, author: author, base: base)
    }

    private func receive(_ data: Data, checkingForConflicts: Bool = true) {
        guard let packet = try? JSONDecoder().decode(Packet.self, from: data), packet.version == 1 else { return }
        if let remote, remote.initialized && !packet.initialized { return }
        clock = max(clock, packet.fields.values.map(\.clock).max() ?? 0)
        remote = packet
        #if os(iOS)
        if watchReachable, verifiedWatchSetup != nil {
            verifiedWatchSetup = packet.fields.mapValues(\.value)
            if checkingForConflicts, !configurationPaused, local != nil, lastMatchingSetup != nil,
               mergedSetup(preferPhone: nil) == nil {
                pauseConfiguration()
            }
        }
        #endif
        reconcile()
        #if os(iOS)
        updateSetupComparison()
        #endif
    }

    private func reconcile() {
        guard !configurationPaused, let local, let remote else { return }
        var merged = saved?.fields ?? [:]
        #if os(watchOS)
        if !isEnabled {
            // A new pairing starts from the Watch, including explicit removal of phone-only overrides.
            merged = local.mapValues { stamp($0) }
            for key in remote.fields.keys where key.hasPrefix("key.") && merged[key] == nil {
                merged[key] = stamp("null")
            }
        }
        #else
        guard remote.initialized else { return }
        if !isEnabled {
            for key in local.keys where key.hasPrefix("key.") && remote.fields[key] == nil {
                merged[key] = Field(value: "null", clock: 0, author: "", base: nil)
            }
        }
        #endif
        for (key, incoming) in remote.fields where remote.initialized && (local[key] != nil || key.hasPrefix("key.")) {
            if let current = merged[key] {
                guard SetupClock.incomingReplaces(currentClock: current.clock, incomingClock: incoming.clock) else { continue }
                #if os(watchOS)
                // A phone edit based on an older value cannot overwrite a newer Watch edit.
                if current.author.hasPrefix("watch-"), incoming.author.hasPrefix("phone-"),
                   (incoming.base ?? 0) < current.clock, current.value != incoming.value {
                    continue
                }
                #endif
            }
            merged[key] = incoming
        }
        for (key, value) in local where merged[key] == nil { merged[key] = stamp(value) }
        guard !isEnabled || merged != saved?.fields else { return }
        isEnabled = true
        saved = Packet(initialized: true, fields: merged)
        deliver(merged.mapValues(\.value))
        persist()
        publish()
        if mirrorRequested { sendMirrorRequest() }
    }

    private func deliver(_ values: Configuration) {
        let changed = values.filter { local?[$0.key] != $0.value }
        local?.merge(changed) { _, incoming in incoming }
        if !changed.isEmpty { apply?(changed) }
    }

    private func persist() {
        if let saved, let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func publish() {
        guard !configurationPaused, WCSession.isSupported(), WCSession.default.activationState == .activated, let local else { return }
        let packet = saved ?? Packet(initialized: false, fields: local.mapValues { Field(value: $0, clock: 0, author: "", base: nil) })
        guard let data = try? JSONEncoder().encode(packet) else { return }
        let session = WCSession.default
        var message: [String: Any] = ["configuration": data]
        if UserDefaults.standard.bool(forKey: stopwatchUnlockKey) { message["stopwatchUnlocked"] = true }
        try? session.updateApplicationContext(message)
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        let data = session.receivedApplicationContext["configuration"] as? Data
        let unlocked = session.receivedApplicationContext["stopwatchUnlocked"] as? Bool == true
        let reachable = state == .activated && session.isReachable
        Task { @MainActor in
            watchReachable = reachable
            #if os(iOS)
            if !reachable && syncWithWatch && isEnabled { pauseConfiguration() }
            #endif
            if let data { receive(data) }
            receiveStopwatchUnlock(unlocked)
            #if os(iOS)
            if reachable { checkSetup() } else { updateWatchConnection() }
            #endif
            publish()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        guard let data = context["configuration"] as? Data else { return }
        let unlocked = context["stopwatchUnlocked"] as? Bool == true
        Task { @MainActor in
            receive(data)
            receiveStopwatchUnlock(unlocked)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        #if os(watchOS)
        if let snapshot = message["copyCalculation"] as? String,
           let expected = message["expectedCalculation"] as? String,
           let subscription = message["subscription"] as? String {
            DispatchQueue.main.async { [self] in
                guard !subscription.isEmpty, incomingKeys.subscription == subscription,
                      acceptsLiveKeys?() == true else {
                    replyHandler(["accepted": false])
                    return
                }
                applyingLiveInput = true
                let accepted = applyCalculationCopy?(snapshot, expected) ?? false
                if accepted { rejectedLiveInput = nil }
                applyingLiveInput = false
                replyHandler(["accepted": accepted, "sequence": liveSequence])
                liveMirrorChanged?(true)
            }
            return
        }
        if message["readSetup"] as? Bool == true {
            Task { @MainActor in
                let packet = saved ?? local.map {
                    Packet(initialized: false, fields: $0.mapValues { Field(value: $0, clock: 0, author: "", base: nil) })
                }
                let data = packet.flatMap { try? JSONEncoder().encode($0) }
                var response: [String: Any] = [:]
                if let data { response["configuration"] = data }
                if let local { response["currentSetup"] = local }
                replyHandler(response)
            }
            return
        }
        if message["copySetup"] is Bool, let phone = message["phoneSetup"] as? Configuration,
           let phoneClock = (message["clock"] as? String).flatMap(UInt64.init) {
            let expectedWatchSetup = message["expectedWatchSetup"] as? Configuration
            Task { @MainActor in
                guard isEnabled, let local else {
                    replyHandler(["setupIssue": "notReady"])
                    return
                }
                guard acceptsLiveKeys?() == true else {
                    replyHandler(["setupIssue": "busy"])
                    return
                }
                guard expectedWatchSetup == nil || expectedWatchSetup == local else {
                    replyHandler(["setupIssue": "changed"])
                    return
                }
                clock = max(clock, phoneClock)
                // The phone already merged. Apply that dictionary, including fields this watch has not stamped.
                var selected = phone
                for key in Set(local.keys).union(phone.keys) where key.hasPrefix("key.") && selected[key] == nil {
                    selected[key] = "null"
                }
                let packet = Packet(initialized: true, fields: selected.mapValues { stamp($0) })
                saved = packet
                deliver(selected)
                persist()
                replyHandler(["configuration": (try? JSONEncoder().encode(packet)) ?? Data()])
                publish()
            }
            return
        }
        #endif
        replyHandler([:])
        self.session(session, didReceiveMessage: message)
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        #if os(watchOS)
        if let subscription = message["mirrorSubscription"] as? String {
            DispatchQueue.main.async { [self] in
                guard isEnabled else { return }
                subscribedBeforeSleep = !subscription.isEmpty
                if incomingKeys.begin(subscription) {
                    incomingPractice.begin(subscription)
                    rejectedLiveInput = nil
                    applyLivePractice?(nil)
                    pendingLiveKeys.removeAll()
                    inFlightSequence = nil
                    frameFlight = LiveFrameFlight()
                    liveFrame = nil
                    sentLiveFrame = nil
                } else if frameFlight.expire(at: DispatchTime.now().uptimeNanoseconds, after: liveFrameTimeout) {
                    inFlightSequence = nil
                    if liveFrame == nil { liveFrame = sentLiveFrame }
                }
                if subscription.isEmpty, let token = wakeSyncToken { finishWakeSync(token) }
                liveMirrorChanged?(!subscription.isEmpty)
            }
            return
        }
        if let token = message["wakeReady"] as? String,
           let subscription = message["subscription"] as? String {
            DispatchQueue.main.async { [self] in
                guard !subscription.isEmpty, subscription == incomingKeys.subscription else { return }
                finishWakeSync(token)
            }
            return
        }
        if let snapshot = message["practiceSnapshot"] as? String,
           let subscription = message["subscription"] as? String,
           let sequence = message["sequence"] as? Int {
            let watchRevision = message["watchRevision"] as? Int
            DispatchQueue.main.async { [self] in
                guard incomingPractice.accept(sequence, subscription: subscription) else { return }
                // A late practice frame must not cover a newer Watch calculation.
                guard snapshot.isEmpty || watchRevision == localCalculationRevision else {
                    liveMirrorChanged?(true)
                    return
                }
                applyLivePractice?(snapshot.isEmpty ? nil : snapshot)
            }
            return
        }
        if let code = message["mirrorKey"] as? Int, let subscription = message["subscription"] as? String {
            let newest = SequencedLiveKey(sequence: message["input"] as? Int ?? 0, code: code,
                                          held: message["held"] as? Bool ?? false, keypad: nil, previousKeypad: nil,
                                          watchRevision: nil, randomValues: nil, stopwatchSeconds: nil)
            let batch = (message["pendingKeys"] as? String).flatMap {
                try? JSONDecoder().decode([SequencedLiveKey].self, from: Data($0.utf8))
            } ?? []
            DispatchQueue.main.async { [self] in
                guard !subscription.isEmpty, subscription == incomingKeys.subscription else { return }
                // A newer packet also carries older unconfirmed keys, so it can recover
                // a dropped delivery before confirming later input.
                for input in batch.isEmpty ? [newest] : batch {
                    let lastQueued = pendingLiveKeys.last?.sequence ?? 0
                    guard input.sequence > max(incomingKeys.latest, lastQueued) else { continue }
                    pendingLiveKeys.append((input.sequence, LiveKey(code: input.code, held: input.held,
                                                          keypad: input.keypad, previousKeypad: input.previousKeypad,
                                                          watchRevision: input.watchRevision,
                                                          randomValues: input.randomValues ?? [], stopwatchSeconds: input.stopwatchSeconds)))
                }
                if pendingLiveKeys.isEmpty {
                    liveMirrorChanged?(true)
                } else {
                    drainLiveKeys()
                }
            }
            return
        }
        #else
        if let json = message["mirrorFrame"] as? String,
           let subscription = message["subscription"] as? String, let sequence = message["sequence"] as? Int {
            let acknowledgedInput = message["acknowledgedInput"] as? Int ?? -1
            Task { @MainActor in
                guard mirrorRequested, incomingFrames.accept(sequence, subscription: subscription) else { return }
                if !mirrorReceiving { mirrorReceiving = true }
                applyLiveCalculator?(json, acknowledgedInput)
            }
            return
        }
        #endif
        self.session(session, didReceiveApplicationContext: message)
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            let reachable = session.isReachable
            watchReachable = reachable
            #if os(iOS)
            if reachable {
                checkSetup()
            } else {
                if syncWithWatch && isEnabled { pauseConfiguration() }
                updateWatchConnection()
            }
            #else
            if !reachable {
                incomingKeys.begin("")
                incomingPractice.begin("")
                applyLivePractice?(nil)
                pendingLiveKeys.removeAll()
            }
            #endif
            if reachable { publish() }
        }
    }

    #if os(iOS)
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            watchReachable = session.isReachable
            checkSetup()
            publish()
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        Task { @MainActor in
            watchReachable = false
            updateWatchConnection()
        }
    }
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #endif
}
