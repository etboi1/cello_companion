import AVFoundation
import os

/// Plays the Drone through the output engine using `OrganVoice`.
/// (The cello timbre's samples come in ticket 04; until then both timbres
/// play the organ.)
final class OrganDronePlayer: DroneOutput {
    private let output: AudioOutputEngine
    private var renderer: VoiceRenderer?
    private var stopGeneration = 0

    init(output: AudioOutputEngine) {
        self.output = output
    }

    func play(frequency: Double, timbre: DroneTimbre) throws {
        let renderer = try self.renderer ?? makeRenderer()
        renderer.voice.withLock { $0.start(frequency: frequency) }
        stopGeneration += 1
        try output.acquire(self)
    }

    func stop() {
        renderer?.voice.withLock { $0.stop() }
        // Let the fade-out finish before the engine may stop.
        stopGeneration += 1
        let generation = stopGeneration
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard let self, self.stopGeneration == generation else { return }
            self.output.release(self)
        }
    }

    private func makeRenderer() throws -> VoiceRenderer {
        try output.prepareSession()
        let renderer = VoiceRenderer(sampleRate: output.sampleRate)
        output.attach(renderer.node, sampleRate: renderer.sampleRate)
        self.renderer = renderer
        return renderer
    }
}

/// Owns the voice the audio thread renders from.
private nonisolated final class VoiceRenderer: @unchecked Sendable {
    let sampleRate: Double
    let voice: OSAllocatedUnfairLock<OrganVoice>
    private(set) var node: AVAudioSourceNode!

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        let voice = OSAllocatedUnfairLock(initialState: OrganVoice(sampleRate: sampleRate))
        self.voice = voice
        node = AVAudioSourceNode { _, _, frameCount, bufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            guard let data = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let samples = UnsafeMutableBufferPointer(start: data, count: Int(frameCount))
            voice.withLock { $0.render(into: samples) }
            return noErr
        }
    }
}
