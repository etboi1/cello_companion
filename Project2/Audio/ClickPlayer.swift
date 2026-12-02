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
            try output.prepareSession()
            let renderer = ClickRenderer(sampleRate: output.sampleRate)
            output.attach(renderer.node, sampleRate: renderer.sampleRate)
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

private nonisolated final class ClickRenderer: @unchecked Sendable {
    let sampleRate: Double
    let state = OSAllocatedUnfairLock(initialState: ClickState())
    private(set) var node: AVAudioSourceNode!
    private let sounds: [ClickSound: [Float]]

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        sounds = [
            .accent: Self.click(hz: 1_760, level: 0.9, sampleRate: sampleRate),
            .normal: Self.click(hz: 1_320, level: 0.6, sampleRate: sampleRate),
            .subdivision: Self.click(hz: 990, level: 0.3, sampleRate: sampleRate),
        ]
        let state = self.state
        let sounds = self.sounds
        node = AVAudioSourceNode { _, _, frameCount, bufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            guard let data = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let frames = Int(frameCount)
            let output = UnsafeMutableBufferPointer(start: data, count: frames)
            for index in output.indices { output[index] = 0 }

            state.withLock { state in
                guard state.schedule != nil else { state.ringing = []; return }
                // Finish clicks still ringing from the last block.
                state.ringing = state.ringing.compactMap { voice in
                    Self.mix(sounds[voice.sound]!, from: voice.position, into: output, at: 0)
                        .map { (voice.sound, $0) }
                }
                for event in state.schedule!.clicks(inNext: frames) {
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
            return noErr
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

    /// A short, bright tick: a sine burst with a fast decay.
    private static func click(hz: Double, level: Float, sampleRate: Double) -> [Float] {
        let length = Int(sampleRate * 0.012)
        return (0..<length).map { index in
            let t = Double(index) / sampleRate
            return level * Float(sin(2 * .pi * hz * t) * exp(-t / 0.003))
        }
    }
}
