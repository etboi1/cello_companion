import Foundation
import Testing
@testable import Project2

struct PitchDetectorTests {
    /// Detect's range, from the open C string to C7, at A4 = 440.
    static let frequencies: [Double] = [65.406, 73.416, 98.0, 146.832, 220.0, 440.0, 987.767, 1567.982, 2093.005]

    @Test(arguments: frequencies, [44_100.0, 48_000.0])
    func pureTonesAreDetectedWithinTwoCents(frequency: Double, sampleRate: Double) throws {
        let detector = PitchDetector(sampleRate: sampleRate)
        let samples = Signal.tone(frequency, partials: [1], sampleRate: sampleRate, count: detector.bufferSize)

        let detected = try #require(detector.frequency(in: samples))
        #expect(abs(Signal.cents(detected, from: frequency)) < 2)
    }

    /// A bowed string has strong overtones; the detector must not jump an
    /// octave up to the second harmonic.
    @Test(arguments: frequencies)
    func harmonicRichTonesAreDetectedAtTheirFundamental(frequency: Double) throws {
        let detector = PitchDetector(sampleRate: 48_000)
        let samples = Signal.tone(frequency, partials: [1, 0.9, 0.7, 0.55, 0.4, 0.3], sampleRate: 48_000, count: detector.bufferSize)

        let detected = try #require(detector.frequency(in: samples))
        #expect(abs(Signal.cents(detected, from: frequency)) < 2)
    }

    /// A cello's low open strings can have a fundamental far weaker than
    /// their second harmonic; Detect must still read C2, not C3.
    @Test(arguments: [65.406, 73.416, 82.407])
    func aWeakFundamentalIsStillDetectedAsTheFundamental(frequency: Double) throws {
        let detector = PitchDetector(sampleRate: 48_000)
        let samples = Signal.tone(frequency, partials: [0.02, 1.0, 0.12, 0.15], sampleRate: 48_000, count: detector.bufferSize)

        let detected = try #require(detector.frequency(in: samples))
        #expect(abs(Signal.cents(detected, from: frequency)) < 2)
    }

    /// Real playing: every recorded cello sample, checked at several points
    /// in its steady stretch, is named as its own Pitch (some recordings are
    /// up to ~26¢ flat, so this checks the Pitch Detect shows, not the cents).
    @Test(arguments: CelloSamples.pitches)
    func eachRecordedCelloSampleReadsAsItsPitch(pitch: Pitch) throws {
        let sample = try CelloSample.load(for: pitch)
        let detector = PitchDetector(sampleRate: sample.sampleRate)
        for start in stride(from: sample.loopStart, to: sample.loopEnd - detector.bufferSize, by: Int(sample.sampleRate / 2)) {
            let block = Array(sample.samples[start..<(start + detector.bufferSize)])
            let detected = try #require(detector.frequency(in: block), "\(pitch.name) at frame \(start)")
            let reading = TuningReading(frequency: detected, reference: 440)
            #expect(reading?.pitch == pitch, "\(pitch.name) at frame \(start): heard \(detected) Hz")
        }
    }

    /// The low-string octave check must not pull ordinary mid-range playing
    /// down an octave (or a twelfth): noisy, harmonic-rich tones C3–G4 at the
    /// app's 48 kHz, with several noise patterns.
    @Test(arguments: [130.813, 146.832, 164.814, 196.0, 220.0, 261.626, 329.628, 391.995])
    func noisyMidRangeTonesAreNotReadAnOctaveLow(frequency: Double) throws {
        let detector = PitchDetector(sampleRate: 48_000)
        for (partials, seed) in [([1, 0.9, 0.7, 0.55, 0.4, 0.3], UInt64(1)),
                                 ([0.5, 1, 0.6, 0.3], UInt64(2)),
                                 ([1, 0.4, 0.8, 0.2, 0.3], UInt64(3))] {
            let tone = Signal.tone(frequency, partials: partials, sampleRate: 48_000, count: detector.bufferSize)
            let noise = Signal.noise(count: detector.bufferSize, seed: seed)
            let noisy = zip(tone, noise).map { $0 + 0.1 * $1 }      // about 20 dB below the tone

            let detected = try #require(detector.frequency(in: noisy), "\(frequency) Hz, seed \(seed)")
            #expect(abs(Signal.cents(detected, from: frequency)) < 10, "\(frequency) Hz, seed \(seed): heard \(detected)")
        }
    }

    @Test func silenceHasNoPitch() {
        let detector = PitchDetector(sampleRate: 48_000)
        #expect(detector.frequency(in: [Float](repeating: 0, count: detector.bufferSize)) == nil)
    }

    @Test func noiseHasNoPitch() {
        let detector = PitchDetector(sampleRate: 48_000)
        #expect(detector.frequency(in: Signal.noise(count: detector.bufferSize)) == nil)
    }
}

enum Signal {
    static func tone(_ frequency: Double, partials: [Double], sampleRate: Double, count: Int) -> [Float] {
        let total = partials.reduce(0, +)
        return (0..<count).map { i in
            let t = Double(i) / sampleRate
            let value = partials.enumerated().reduce(0.0) { sum, partial in
                sum + partial.element * sin(2 * .pi * frequency * Double(partial.offset + 1) * t)
            }
            return Float(0.5 * value / total)
        }
    }

    /// Deterministic white noise.
    static func noise(count: Int, seed: UInt64 = 0) -> [Float] {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15 &+ seed &* 0x2545_F491_4F6C_DD1D
        return (0..<count).map { _ in
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let unit = Float(state >> 40) / Float(1 << 24)   // 0..<1
            return (unit - 0.5) * 0.5
        }
    }

    static func cents(_ frequency: Double, from reference: Double) -> Double {
        1200 * log2(frequency / reference)
    }
}
