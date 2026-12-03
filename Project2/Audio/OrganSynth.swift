import Foundation

/// A synthesized organ sound for the Drone: a handful of harmonics, like an
/// organ's drawbars. Changing Pitch is like playing a new key: the old Pitch
/// stops and the new one starts, crossfaded over a few milliseconds so it
/// doesn't click, with no slide in between. Pure; the audio engine calls
/// `render`.
nonisolated struct OrganSynth: Sendable {
    let sampleRate: Double

    /// Relative strength of harmonics 1, 2, 3…
    private static let harmonics: [Double] = [1.0, 0.6, 0.4, 0.25, 0.15, 0.1]
    /// Gives a steady loudness (RMS) of about 0.045, matching the cello Drone
    /// and leaving room for the Metronome's clicks on top.
    static let outputLevel = 0.126
    /// How long a Pitch takes to start or stop.
    private static let fadeSeconds = 0.01

    /// One sounding Pitch: like an organ pipe, it starts, sounds, and stops.
    private struct Pipe: Sendable {
        let frequency: Double
        var phase = 0.0
        var gain = 0.0
        var isStopping = false
    }

    private var pipes: [Pipe] = []
    private let fadeStep: Double
    private let amplitudeScale: Double

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        fadeStep = 1 / (Self.fadeSeconds * sampleRate)
        amplitudeScale = Self.outputLevel / Self.harmonics.reduce(0, +)
    }

    /// Fully faded out after `stop()`.
    var isSilent: Bool { pipes.isEmpty }

    /// Sounds `frequency`; if another Pitch is sounding it stops as this
    /// one starts.
    mutating func start(frequency: Double) {
        if let current = pipes.last, !current.isStopping, current.frequency == frequency { return }
        for index in pipes.indices { pipes[index].isStopping = true }
        pipes.append(Pipe(frequency: frequency))
    }

    /// Fades out.
    mutating func stop() {
        for index in pipes.indices { pipes[index].isStopping = true }
    }

    mutating func render(frameCount: Int) -> [Float] {
        var output = [Float](repeating: 0, count: frameCount)
        output.withUnsafeMutableBufferPointer { render(into: $0) }
        return output
    }

    mutating func render(into buffer: UnsafeMutableBufferPointer<Float>) {
        for index in buffer.indices { buffer[index] = 0 }
        for index in pipes.indices {
            render(&pipes[index], into: buffer)
        }
        pipes.removeAll { $0.isStopping && $0.gain <= 0 }
    }

    private func render(_ pipe: inout Pipe, into buffer: UnsafeMutableBufferPointer<Float>) {
        let nyquist = sampleRate / 2
        for index in buffer.indices {
            pipe.gain = pipe.isStopping ? max(pipe.gain - fadeStep, 0) : min(pipe.gain + fadeStep, 1)
            guard pipe.gain > 0 else { continue }

            var sample = 0.0
            for (offset, strength) in Self.harmonics.enumerated() {
                let multiple = Double(offset + 1)
                // Leave out harmonics too high to play back cleanly.
                guard pipe.frequency * multiple < nyquist * 0.9 else { break }
                sample += strength * sin(2 * .pi * multiple * pipe.phase)
            }
            buffer[index] += Float(sample * amplitudeScale * pipe.gain)

            pipe.phase += pipe.frequency / sampleRate
            pipe.phase -= pipe.phase.rounded(.down)
        }
    }
}
