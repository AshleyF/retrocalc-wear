import Foundation

/// Uses a pose captured during calculator interaction as the viewer reference.
public struct WristAudienceDetector {
    public struct Orientation {
        let x: Double
        let y: Double
        let z: Double
        let w: Double

        public init(x: Double, y: Double, z: Double, w: Double) {
            self.x = x
            self.y = y
            self.z = z
            self.w = w
        }

        /// q and -q describe the same pose. Compare the shorter rotation.
        fileprivate func radians(from reference: Self) -> Double {
            let dot = x * reference.x + y * reference.y + z * reference.z + w * reference.w
            return 2 * acos(min(1, abs(dot)))
        }
    }

    public private(set) var presenting = false
    private var reference: Orientation?
    private var candidateSince: TimeInterval?
    private var lastSample: TimeInterval?

    public init() {}

    public mutating func recenter(on orientation: Orientation) {
        reference = orientation
        presenting = false
        candidateSince = nil
        lastSample = nil
    }

    public mutating func observe(_ orientation: Orientation, faceDown: Bool, at time: TimeInterval) {
        if let lastSample, time <= lastSample || time - lastSample > 0.25 {
            candidateSince = nil
        }
        lastSample = time
        // Putting the display face down provides no viewing evidence.
        guard !faceDown else {
            candidateSince = nil
            return
        }
        guard let reference else {
            self.reference = orientation
            return
        }

        let angle = orientation.radians(from: reference)
        let crossed = presenting ? angle < 75 * .pi / 180 : angle > 100 * .pi / 180
        guard crossed else {
            candidateSince = nil
            return
        }
        let since = candidateSince ?? time
        candidateSince = since
        if time - since >= (presenting ? 0.15 : 0.20) {
            presenting.toggle()
            candidateSince = nil
        }
    }
}
