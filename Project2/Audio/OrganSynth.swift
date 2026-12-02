import Foundation

/// A synthesized organ sound for the Drone: a handful of harmonics, like an
/// organ's drawbars, with smooth fades and glides so starting, stopping, and
/// changing Pitch never click. Pure; the audio engine calls `render`.
nonisolated struct OrganSynth: Sendable {
    let sampleRate: Double

    /// Relative strength of harmonics 1, 2, 3…
    private static let harmonics: [Double] = [1.0, 0.6, 0.4, 0.25, 0.15, 0.1]
    private static let outputLevel = 0.3
    /// How quickly the Pitch glides and the volume fades (time constants).
    private static let glideSeconds = 0.02
    private static let fadeSeconds = 0.015

    /// The Pitch being sounded, in Hz. Setting it glides there.
    var frequency: Double = 220
    private var currentFrequency: Double = 220
    private var gain = 0.0
    private var targetGain = 0.0
    /// Position in the fundamental's cycle, 0..<1.
    private var phase = 0.0

    private let glideStep: Double
    private let fadeStep: Double
    private let amplitudeScale: Double

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        glideStep = 1 - exp(-1 / (Self.glideSeconds * sampleRate))
        fadeStep = 1 - exp(-1 / (Self.fadeSeconds * sampleRate))
        amplitudeScale = Self.outputLevel / Self.harmonics.reduce(0, +)
    }

    /// Fully faded out after `stop()`.
    var isSilent: Bool { targetGain == 0 && gain < 1e-4 }

    /// Fades in at `frequency` (no glide from the previous Pitch).
    mutating func start(frequency: Double) {
        if isSilent {
            currentFrequency = frequency
            phase = 0
        }
        self.frequency = frequency
        targetGain = 1
    }

    /// Fades out.
    mutating func stop() {
        targetGain = 0
    }

    mutating func render(frameCount: Int) -> [Float] {
        var output = [Float](repeating: 0, count: frameCount)
        output.withUnsafeMutableBufferPointer { render(into: $0) }
        return output
    }

    mutating func render(into buffer: UnsafeMutableBufferPointer<Float>) {
        if isSilent {
            gain = 0
            for index in buffer.indices { buffer[index] = 0 }
            return
        }
        let nyquist = sampleRate / 2
        for index in buffer.indices {
            currentFrequency += (frequency - currentFrequency) * glideStep
            gain += (targetGain - gain) * fadeStep

            var sample = 0.0
            for (offset, strength) in Self.harmonics.enumerated() {
                let multiple = Double(offset + 1)
                // Leave out harmonics too high to play back cleanly.
                guard currentFrequency * multiple < nyquist * 0.9 else { break }
                sample += strength * sin(2 * .pi * multiple * phase)
            }
            buffer[index] = Float(sample * amplitudeScale * gain)

            phase += currentFrequency / sampleRate
            phase -= phase.rounded(.down)
        }
    }
}
