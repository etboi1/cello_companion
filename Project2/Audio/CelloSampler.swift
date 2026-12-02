import Foundation

/// The cello Drone: plays a `CelloSample` shifted to the Drone's Pitch,
/// looping its steady stretch. Changing to a Pitch on the same sample glides;
/// changing to another sample crossfades. Pure; the audio engine calls
/// `render`.
nonisolated struct CelloSampler: Sendable {
    let sampleRate: Double

    private static let outputLevel: Float = 0.8
    private static let fadeSeconds = 0.03
    private static let glideSeconds = 0.02

    private struct Player: Sendable {
        let sample: CelloSample
        var position: Double
        var rate: Double
        var targetRate: Double
        var gain = 0.0
        var targetGain = 1.0
    }

    private var players: [Player] = []
    private let fadeStep: Double
    private let glideStep: Double

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        fadeStep = 1 - exp(-1 / (Self.fadeSeconds * sampleRate))
        glideStep = 1 - exp(-1 / (Self.glideSeconds * sampleRate))
    }

    var isSilent: Bool { players.isEmpty }

    /// Plays `pitch` (at `reference`) from `sample`, which should be the one
    /// `CelloSamples.nearest(to:)` picks, tuned from its measured frequency.
    mutating func start(_ sample: CelloSample, pitch: Pitch, reference: Double) {
        let rate = sample.sampleRate / sampleRate * pitch.frequency(reference: reference) / sample.recordedFrequency

        if let index = players.firstIndex(where: { $0.sample.pitch == sample.pitch && $0.targetGain > 0 }) {
            players[index].targetRate = rate
            return
        }
        for index in players.indices { players[index].targetGain = 0 }
        players.append(Player(sample: sample, position: Double(sample.loopStart), rate: rate, targetRate: rate))
    }

    mutating func stop() {
        for index in players.indices { players[index].targetGain = 0 }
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
        // Below −60 dB counts as faded out.
        players.removeAll { $0.targetGain == 0 && $0.gain < 1e-3 }
    }

    private func render(_ player: inout Player, into buffer: UnsafeMutableBufferPointer<Float>) {
        let sample = player.sample
        let loopLength = Double(sample.loopEnd - sample.loopStart)
        for index in buffer.indices {
            player.gain += (player.targetGain - player.gain) * fadeStep
            player.rate += (player.targetRate - player.rate) * glideStep
            buffer[index] += Float(player.gain) * Self.outputLevel * Self.loopedValue(sample, at: player.position)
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
