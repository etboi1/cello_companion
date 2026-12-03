import AVFoundation
import os

/// Plays the Metronome sample-accurately: the audio thread asks
/// `ClickSchedule` which frames get a click in each render block.
final class ClickPlayer: MetronomeOutput {
    private let output: AudioOutputEngine
    private var renderer: ClickRenderer?

    init(output: AudioOutputEngine) {
        self.output = output
    }

    func start(_ settings: MetronomeSettings, onBeat: @escaping @MainActor (Int) -> Void) throws {
        if renderer == nil {
            let sampleRate = try output.activate()
            let renderer = ClickRenderer(sampleRate: sampleRate)
            output.addSource(renderer, sampleRate: sampleRate)
            self.renderer = renderer
        }
        renderer?.begin(settings, onBeat: onBeat)
        try output.acquire(self)
    }

    func update(_ settings: MetronomeSettings) {
        renderer?.state.withLock { $0.schedule?.update(settings) }
    }

    func stop() {
        renderer?.end()
        output.release(self)
    }
}

private nonisolated struct ClickState: Sendable {
    var schedule: ClickSchedule?
    /// Clicks still ringing: which sound, and how far into it.
    var ringing: [(sound: ClickSound, position: Int)] = []
    var lastBeat: Int?
    var onBeat: (@MainActor @Sendable (Int) -> Void)?
}

private nonisolated final class ClickRenderer: SourceRenderer {
    let sampleRate: Double
    let state = OSAllocatedUnfairLock(initialState: ClickState())
    private let sounds: [ClickSound: [Float]]

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        sounds = [
            .accent: ClickSounds.samples(for: .accent, sampleRate: sampleRate),
            .normal: ClickSounds.samples(for: .normal, sampleRate: sampleRate),
            .subdivision: ClickSounds.samples(for: .subdivision, sampleRate: sampleRate),
        ]
    }

    func render(into output: UnsafeMutableBufferPointer<Float>) {
        for index in output.indices { output[index] = 0 }
        let sounds = self.sounds
        // Unchecked: the buffer is only used inside this synchronous call.
        state.withLockUnchecked { state in
            guard state.schedule != nil else { state.ringing = []; return }
            // Finish clicks still ringing from the last block.
            state.ringing = state.ringing.compactMap { ringing in
                Self.mix(sounds[ringing.sound]!, from: ringing.position, into: output, at: 0)
                    .map { (ringing.sound, $0) }
            }
            for event in state.schedule!.clicks(inNext: output.count) {
                if event.click.beat != state.lastBeat, let onBeat = state.onBeat {
                    let beat = event.click.beat
                    DispatchQueue.main.async { onBeat(beat) }
                }
                state.lastBeat = event.click.beat
                guard let sound = event.click.sound else { continue }
                if let position = Self.mix(sounds[sound]!, from: 0, into: output, at: event.offset) {
                    state.ringing.append((sound, position))
                }
            }
        }
    }

    func begin(_ settings: MetronomeSettings, onBeat: @escaping @MainActor (Int) -> Void) {
        let sampleRate = self.sampleRate
        state.withLock {
            $0 = ClickState(schedule: ClickSchedule(settings: settings, sampleRate: sampleRate),
                            onBeat: { beat in onBeat(beat) })
        }
    }

    func end() {
        state.withLock { $0 = ClickState() }
    }

    /// Adds `sound` (from `position`) into `output` starting at `offset`;
    /// returns where to continue next block, or nil once finished.
    private static func mix(_ sound: [Float], from position: Int, into output: UnsafeMutableBufferPointer<Float>, at offset: Int) -> Int? {
        let count = min(sound.count - position, output.count - offset)
        for index in 0..<max(count, 0) {
            output[offset + index] += sound[position + index]
        }
        let next = position + max(count, 0)
        return next < sound.count ? next : nil
    }
}

/// The Metronome's click sounds. Pure, so their loudness can be checked
/// against the Drone's.
nonisolated enum ClickSounds {
    /// Levels are set so a beat click is clearly louder than the Drone
    /// (about 10 dB for an accent, 8 dB for a normal beat) without clipping
    /// on top of it.
    static func samples(for sound: ClickSound, sampleRate: Double) -> [Float] {
        switch sound {
        case .accent: click(hz: 1_760, level: 0.85, sampleRate: sampleRate)
        case .normal: click(hz: 1_320, level: 0.7, sampleRate: sampleRate)
        case .subdivision: click(hz: 990, level: 0.35, sampleRate: sampleRate)
        }
    }

    /// A woodblock-like tick: a tone and its octave, decaying over ~40 ms so
    /// it carries over a Drone.
    private static func click(hz: Double, level: Float, sampleRate: Double) -> [Float] {
        let length = Int(sampleRate * 0.04)
        return (0..<length).map { index in
            let t = Double(index) / sampleRate
            let tone = 0.8 * sin(2 * .pi * hz * t) + 0.2 * sin(4 * .pi * hz * t)
            return level * Float(tone * exp(-t / 0.008))
        }
    }
}
