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

/// Silent stand-ins for previews.
final class PreviewDroneOutput: DroneOutput {
    func play(_ pitch: Pitch, reference: Double, timbre: DroneTimbre) throws {}
    func stop() {}
}

final class PreviewMetronomeOutput: MetronomeOutput {
    private var ticker: Task<Void, Never>?

    func start(_ settings: MetronomeSettings, onBeat: @escaping @MainActor (Int) -> Void) throws {
        ticker = Task {
            var beat = 0
            while !Task.isCancelled {
                onBeat(beat)
                beat = (beat + 1) % settings.beatSounds.count
                try? await Task.sleep(for: .seconds(settings.secondsPerClick * Double(settings.subdivision.clicksPerBeat)))
            }
        }
    }

    func update(_ settings: MetronomeSettings) {}
    func stop() { ticker?.cancel() }
}

final class PreviewRecorder: RecordingInput {
    func requestPermission() async -> Bool { true }
    func start() throws -> URL { URL(filePath: "/dev/null") }
    func pause() {}
    func resume() {}
    func stop() -> TimeInterval { 12 }
    var level: Float { Float.random(in: 0.2...0.8) }
    var currentTime: TimeInterval { 0 }
    func delete(_ file: URL) {}
}

extension AudioCoordinator {
    /// For SwiftUI previews, which have no audio hardware.
    static func forPreview() -> AudioCoordinator {
        AudioCoordinator(pitchInput: PreviewPitchInput(), droneOutput: PreviewDroneOutput(),
                         metronomeOutput: PreviewMetronomeOutput(), recorder: PreviewRecorder(),
                         settings: UserDefaults(suiteName: "preview")!)
    }
}
#endif
