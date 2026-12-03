import Foundation
import RetroRPNEngine

enum StackOrder {
    private static let key = "retrorpn.stackXOnTop"

    /// False draws the manual's stack, with X at the bottom. True puts X on top.
    static var xOnTop: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

enum CalculatorStore {
    private static let key = "retrorpn.state"
    private static let stackVisibilityKey = "retrorpn.stackVisible"
    private static let writer = DispatchQueue(label: "retrorpn.persistence", qos: .utility)
    // Accessed only on writer.
    private static var pendingModel: RPNCalculator.Model?

    static func load() -> RPNCalculator.Model? {
        let defaults = UserDefaults.standard
        let savedModel = defaults.data(forKey: key).flatMap { try? decoder.decode(RPNCalculator.Model.self, from: $0) }
        let savedVisibility = defaults.object(forKey: stackVisibilityKey) as? Bool
        guard savedModel != nil || savedVisibility != nil else { return nil }
        var model = savedModel ?? RPNCalculator.Model()
        model.fullscreen = savedVisibility ?? model.fullscreen
        return model
    }

    static func saveStackVisibility(_ isVisible: Bool) {
        // Off the main thread. Writing UserDefaults there posts a change
        // notification that refreshes every AppStorage view, which was the
        // hitch when the stack opened.
        writer.async {
            UserDefaults.standard.set(isVisible, forKey: stackVisibilityKey)
        }
    }

    static func save(_ model: RPNCalculator.Model) {
        writer.async {
            let scheduled = pendingModel != nil
            pendingModel = model
            if !scheduled {
                writer.asyncAfter(deadline: .now() + .milliseconds(120)) { writePending() }
            }
        }
    }

    static func flush() {
        writer.sync { writePending() }
    }

    private static func writePending() {
        guard let model = pendingModel else { return }
        pendingModel = nil
        guard let data = try? encoder.encode(model) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    static func clearFactoryData() {
        writer.sync {
            pendingModel = nil
            let defaults = UserDefaults.standard
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("retrorpn.") {
                defaults.removeObject(forKey: key)
            }
        }
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "inf",
            negativeInfinity: "-inf",
            nan: "nan"
        )
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "inf",
            negativeInfinity: "-inf",
            nan: "nan"
        )
        return decoder
    }
}
