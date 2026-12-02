import AVFoundation
import os

/// Plays the Drone through the output engine using `OrganVoice`.
/// (The cello timbre's samples come in ticket 04; until then both timbres
/// play the organ.)
final class OrganDronePlayer: DroneOutput {
    private let output: AudioOutputEngine
    private var renderer: OrganRenderer?
    /// Identifies the latest stop; a newer play or stop cancels the pending
    /// engine release from an older one.
    private var releaseToken = 0

    init(output: AudioOutputEngine) {
        self.output = output
    }

    func play(frequency: Double, timbre: DroneTimbre) throws {
        let renderer = try self.renderer ?? makeRenderer()
        renderer.voice.withLock { $0.start(frequency: frequency) }
        releaseToken += 1
        try output.acquire(self)
    }

    func stop() {
        renderer?.voice.withLock { $0.stop() }
        // Let the fade-out finish before the engine may stop.
        releaseToken += 1
        let token = releaseToken
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard let self, self.releaseToken == token else { return }
            self.output.release(self)
        }
    }

    private func makeRenderer() throws -> OrganRenderer {
        let sampleRate = try output.activate()
        let renderer = OrganRenderer(sampleRate: sampleRate)
        output.addSource(renderer, sampleRate: sampleRate)
        self.renderer = renderer
        return renderer
    }
}

/// Owns the organ voice the audio thread renders from.
private nonisolated final class OrganRenderer: SourceRenderer {
    let voice: OSAllocatedUnfairLock<OrganVoice>

    init(sampleRate: Double) {
        voice = OSAllocatedUnfairLock(initialState: OrganVoice(sampleRate: sampleRate))
    }

    func render(into buffer: UnsafeMutableBufferPointer<Float>) {
        voice.withLock { $0.render(into: buffer) }
    }
}
