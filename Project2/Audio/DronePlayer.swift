import AVFoundation
import os

/// Plays the Drone through the output engine: the organ (`OrganSynth`) or the
/// cello (`CelloSampler`), crossfading when the timbre changes.
final class DronePlayer: DroneOutput {
    private let output: AudioOutputEngine
    private var renderer: DroneRenderer?
    /// Loaded in the background from launch; never read on the audio thread.
    private let celloSamples = CelloSampleLibrary()
    /// Identifies the latest stop; a newer play or stop cancels the pending
    /// engine release from an older one.
    private var releaseToken = 0

    init(output: AudioOutputEngine) {
        self.output = output
        celloSamples.preloadAll()
    }

    /// Throws if the cello sample can't be loaded; the Drone then stays as it was.
    func play(_ pitch: Pitch, reference: Double, timbre: DroneTimbre) throws {
        let renderer = try self.renderer ?? makeRenderer()
        switch timbre {
        case .organ:
            renderer.sounds.withLock {
                $0.cello.stop()
                $0.organ.start(frequency: pitch.frequency(reference: reference))
            }
        case .cello:
            let sample = try celloSamples.sample(for: pitch)
            renderer.sounds.withLock {
                $0.organ.stop()
                $0.cello.start(sample, pitch: pitch, reference: reference)
            }
        }
        releaseToken += 1
        try output.acquire(self)
    }

    func stop() {
        renderer?.sounds.withLock {
            $0.organ.stop()
            $0.cello.stop()
        }
        // Let the fade-out finish before the engine may stop.
        releaseToken += 1
        let token = releaseToken
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard let self, self.releaseToken == token else { return }
            self.output.release(self)
        }
    }

    private func makeRenderer() throws -> DroneRenderer {
        let sampleRate = try output.activate()
        let renderer = DroneRenderer(sampleRate: sampleRate)
        output.addSource(renderer, sampleRate: sampleRate)
        self.renderer = renderer
        return renderer
    }
}

private nonisolated struct DroneSounds: Sendable {
    var organ: OrganSynth
    var cello: CelloSampler
}

/// Owns the organ synth and cello sampler the audio thread renders from.
private nonisolated final class DroneRenderer: SourceRenderer {
    let sounds: OSAllocatedUnfairLock<DroneSounds>

    init(sampleRate: Double) {
        sounds = OSAllocatedUnfairLock(initialState: DroneSounds(
            organ: OrganSynth(sampleRate: sampleRate),
            cello: CelloSampler(sampleRate: sampleRate)))
    }

    func render(into buffer: UnsafeMutableBufferPointer<Float>) {
        // Unchecked: the buffer is only used inside this synchronous call.
        sounds.withLockUnchecked {
            $0.organ.render(into: buffer)
            $0.cello.add(into: buffer)
        }
    }
}
