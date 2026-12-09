/// Three-way reconciliation of the calculator's serialized setup fields.
/// A later clock wins. An equal clock does not, even when one author string sorts later.
public enum SetupClock {
    public static func incomingReplaces(currentClock: UInt64, incomingClock: UInt64) -> Bool {
        incomingClock > currentClock
    }
}

public enum SetupReconciliation {
    public static func merge(phone: [String: String], watch: [String: String], baseline: [String: String]?,
                             preferPhone: Bool? = nil) -> [String: String]? {
        guard let baseline else { return preferPhone.map { $0 ? phone : watch } }
        var merged = watch
        for key in Set(phone.keys).union(watch.keys).union(baseline.keys) {
            let phoneValue = phone[key] ?? "null"
            let watchValue = watch[key] ?? "null"
            let prior = baseline[key] ?? "null"
            guard phoneValue != watchValue, phoneValue != prior else { continue }
            if watchValue != prior {
                guard let preferPhone else { return nil }
                if !preferPhone { continue }
            }
            merged[key] = phoneValue
        }
        return merged
    }
}
