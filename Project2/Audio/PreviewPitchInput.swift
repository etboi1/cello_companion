#if DEBUG
import Foundation

/// A pretend microphone for SwiftUI previews: a slightly sharp A4 that
/// wavers a little, so Detect's readout and trace have something to show.
final class PreviewPitchInput: PitchInput {
    private var timer: Timer?

    func requestPermission() async -> Bool { true }

    func start(onFrequency: @escaping @MainActor (Double?) -> Void) throws {
        var phase = 0.0
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            phase += 0.3
            let cents = 3 + 6 * sin(phase)
            let frequency = 440 * pow(2, cents / 1200)
            Task { @MainActor in onFrequency(frequency) }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}

extension AudioCoordinator {
    /// For SwiftUI previews, which have no microphone.
    static func forPreview() -> AudioCoordinator {
        AudioCoordinator(pitchInput: PreviewPitchInput())
    }
}
#endif
