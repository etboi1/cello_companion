import AVFoundation
import os

/// Plays the Drone through the output engine: the organ (`OrganVoice`) or the
/// cello (`CelloVoice`), crossfading when the timbre changes.
final class DronePlayer: DroneOutput {
    private let output: AudioOutputEngine
    private var renderer: DroneRenderer?
    /// Cello samples loaded so far, by recorded Pitch (loaded on first use,
    /// never on the audio thread).
    private var celloSamples: [Pitch: CelloSample] = [:]
    /// Identifies the latest stop; a newer play or stop cancels the pending
    /// engine release from an older one.
    private var releaseToken = 0

    init(output: AudioOutputEngine) {
        self.output = output
    }

    /// Throws if the cello sample can't be loaded; the Drone then stays as it was.
    func play(_ pitch: Pitch, reference: Double, timbre: DroneTimbre) throws {
        let renderer = try self.renderer ?? makeRenderer()
        switch timbre {
        case .organ:
            renderer.voices.withLock {
                $0.cello.stop()
                $0.organ.start(frequency: pitch.frequency(reference: reference))
            }
        case .cello:
            let sample = try celloSample(for: pitch)
            renderer.voices.withLock {
                $0.organ.stop()
                $0.cello.start(sample, pitch: pitch, reference: reference)
            }
        }
        releaseToken += 1
        try output.acquire(self)
    }

    func stop() {
        renderer?.voices.withLock {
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

    private func celloSample(for pitch: Pitch) throws -> CelloSample {
        let recorded = CelloSamples.nearest(to: pitch).sample
        if let cached = celloSamples[recorded] { return cached }
        let sample = try CelloSample.load(for: pitch)
        celloSamples[recorded] = sample
        return sample
    }

    private func makeRenderer() throws -> DroneRenderer {
        let sampleRate = try output.activate()
        let renderer = DroneRenderer(sampleRate: sampleRate)
        output.addSource(renderer, sampleRate: sampleRate)
        self.renderer = renderer
        return renderer
    }
}

private nonisolated struct DroneVoices: Sendable {
    var organ: OrganVoice
    var cello: CelloVoice
}

/// Owns the voices the audio thread renders from.
private nonisolated final class DroneRenderer: SourceRenderer {
    let voices: OSAllocatedUnfairLock<DroneVoices>

    init(sampleRate: Double) {
        voices = OSAllocatedUnfairLock(initialState: DroneVoices(
            organ: OrganVoice(sampleRate: sampleRate),
            cello: CelloVoice(sampleRate: sampleRate)))
    }

    func render(into buffer: UnsafeMutableBufferPointer<Float>) {
        voices.withLock {
            $0.organ.render(into: buffer)
            $0.cello.add(into: buffer)
        }
    }
}
