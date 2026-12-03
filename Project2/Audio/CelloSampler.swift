import Foundation

/// The cello Drone: plays a `CelloSample` shifted to the Drone's Pitch,
/// looping its steady stretch. Changing Pitch starts the new one cleanly and
/// fades the old one out over a few milliseconds, with no slide in between.
/// Pure; the audio engine calls `render`.
nonisolated struct CelloSampler: Sendable {
    let sampleRate: Double

    /// Every sample is scaled to this steady loudness (RMS), matching the
    /// organ and leaving room for the Metronome's clicks on top.
    static let targetLoudness: Float = 0.045
    /// How long a Pitch takes to start or stop.
    private static let fadeSeconds = 0.01

    private struct Player: Sendable {
        let sample: CelloSample
        let rate: Double
        var position: Double
        var gain = 0.0
        var isStopping = false
    }

    private var players: [Player] = []
    private let fadeStep: Double

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        fadeStep = 1 / (Self.fadeSeconds * sampleRate)
    }

    var isSilent: Bool { players.isEmpty }

    /// Plays `pitch` (at `reference`) from `sample`, which should be the one
    /// `CelloSamples.nearest(to:)` picks, tuned from its measured frequency.
    mutating func start(_ sample: CelloSample, pitch: Pitch, reference: Double) {
        let rate = sample.sampleRate / sampleRate * pitch.frequency(reference: reference) / sample.recordedFrequency

        if let current = players.last, !current.isStopping,
           current.sample.pitch == sample.pitch, current.rate == rate { return }
        for index in players.indices { players[index].isStopping = true }
        players.append(Player(sample: sample, rate: rate, position: Double(sample.loopStart)))
    }

    mutating func stop() {
        for index in players.indices { players[index].isStopping = true }
    }

    mutating func render(frameCount: Int) -> [Float] {
        var output = [Float](repeating: 0, count: frameCount)
        output.withUnsafeMutableBufferPointer { render(into: $0) }
        return output
    }

    mutating func render(into buffer: UnsafeMutableBufferPointer<Float>) {
        for index in buffer.indices { buffer[index] = 0 }
        add(into: buffer)
    }

    /// Mixes the cello into what's already in `buffer`.
    mutating func add(into buffer: UnsafeMutableBufferPointer<Float>) {
        for index in players.indices {
            render(&players[index], into: buffer)
        }
        players.removeAll { $0.isStopping && $0.gain <= 0 }
    }

    private func render(_ player: inout Player, into buffer: UnsafeMutableBufferPointer<Float>) {
        let sample = player.sample
        let loopLength = Double(sample.loopEnd - sample.loopStart)
        let level = sample.loopLoudness > 0 ? Self.targetLoudness / sample.loopLoudness : 0
        for index in buffer.indices {
            player.gain = player.isStopping ? max(player.gain - fadeStep, 0) : min(player.gain + fadeStep, 1)
            buffer[index] += Float(player.gain) * level * Self.loopedValue(sample, at: player.position)
            player.position += player.rate
            if player.position >= Double(sample.loopEnd) { player.position -= loopLength }
        }
    }

    /// The sample at a fractional position; near the loop's end it blends
    /// (equal power) into the matching stretch before the loop's start, so
    /// jumping back to `loopStart` is seamless.
    private static func loopedValue(_ sample: CelloSample, at position: Double) -> Float {
        let fadeStart = Double(sample.loopEnd - sample.crossfade)
        let current = value(sample.samples, at: position)
        guard position >= fadeStart, sample.crossfade > 0 else { return current }
        let t = (position - fadeStart) / Double(sample.crossfade)
        let earlier = value(sample.samples, at: position - Double(sample.loopEnd - sample.loopStart))
        return Float(cos(t * .pi / 2)) * current + Float(sin(t * .pi / 2)) * earlier
    }

    private static func value(_ samples: [Float], at position: Double) -> Float {
        let index = Int(position)
        guard index >= 0, index + 1 < samples.count else { return samples.last ?? 0 }
        let fraction = Float(position - Double(index))
        return samples[index] + (samples[index + 1] - samples[index]) * fraction
    }
}
