import Foundation

/// Rejects messages from expired subscriptions and duplicate or older messages within a subscription.
public struct LiveMessageOrder {
    public private(set) var subscription = ""
    public private(set) var latest = 0

    public init() {}

    @discardableResult
    public mutating func begin(_ subscription: String) -> Bool {
        guard self.subscription != subscription else { return false }
        self.subscription = subscription
        latest = 0
        return true
    }

    public mutating func accept(_ sequence: Int, subscription: String) -> Bool {
        guard !subscription.isEmpty, subscription == self.subscription else { return false }
        // Sequence 0 is not a live input. Accepting it would let one unnumbered key through forever.
        guard sequence > 0, sequence > latest else { return false }
        latest = sequence
        return true
    }
}

/// One calculator frame on the wire. A missing reply must not leave it there.
public struct LiveFrameFlight: Equatable {
    public private(set) var sequence: Int?
    public private(set) var startedAt: UInt64?
    public init() {}

    public mutating func start(_ sequence: Int, at now: UInt64) {
        self.sequence = sequence
        startedAt = now
    }

    @discardableResult
    public mutating func finish(_ sequence: Int) -> Bool {
        guard self.sequence == sequence else { return false }
        self.sequence = nil
        startedAt = nil
        return true
    }

    /// Drops the frame once it has waited `limit` nanoseconds without a reply.
    public mutating func expire(at now: UInt64, after limit: UInt64) -> Bool {
        guard let startedAt, sequence != nil, now >= startedAt, now - startedAt >= limit else { return false }
        sequence = nil
        self.startedAt = nil
        return true
    }
}

/// A phone copy may replace the watch only while the watch is still the revision the phone named.
public enum CalculationCopyRule {
    public static func accepts(expectedRevision: Int?, currentRevision: Int) -> Bool {
        expectedRevision == currentRevision
    }
}

/// The setup read that just timed out can still arrive. A newer read supersedes it.
public struct SetupRequestGate: Equatable {
    public private(set) var active: UUID?
    public private(set) var expired: UUID?
    public init() {}

    public mutating func start() -> UUID {
        let id = UUID()
        active = id
        expired = nil
        return id
    }

    public mutating func cancel() {
        active = nil
        expired = nil
    }

    @discardableResult
    public mutating func timeOut(_ id: UUID) -> Bool {
        guard active == id else { return false }
        expired = id
        active = nil
        return true
    }

    public func acceptsReply(_ id: UUID, hasData: Bool) -> Bool {
        if active == id { return true }
        return hasData && expired == id && active == nil
    }

    public mutating func complete(_ id: UUID) {
        if active == id || expired == id {
            active = nil
            expired = nil
        }
    }
}
