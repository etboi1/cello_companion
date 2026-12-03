import Foundation
import Testing
@testable import Project2

struct OrganSynthTests {
    static let sampleRate = 48_000.0

    /// The biggest jump between neighbouring samples: a click shows up as a
    /// jump bigger than the waveform itself ever makes.
    static func largestStep(_ samples: [Float]) -> Float {
        zip(samples, samples.dropFirst()).map { abs($1 - $0) }.max() ?? 0
    }

    static func steadyLargestStep(at frequency: Double) -> Float {
        var voice = OrganSynth(sampleRate: sampleRate)
        voice.start(frequency: frequency)
        _ = voice.render(frameCount: 9_600)          // settle
        return largestStep(voice.render(frameCount: 4_800))
    }

    @Test(arguments: [
        Pitch(.c, octave: 2), Pitch(.g, octave: 2), Pitch(.a, octave: 3),
        Pitch(.a, octave: 4), Pitch(.e, octave: 5), Pitch(.c, octave: 7),
    ])
    func theOrganSoundsAtTheDronePitch(pitch: Pitch) throws {
        let frequency = pitch.frequency(reference: 440)
        var voice = OrganSynth(sampleRate: Self.sampleRate)
        voice.start(frequency: frequency)
        _ = voice.render(frameCount: 9_600)          // past the fade-in

        let detector = PitchDetector(sampleRate: Self.sampleRate)
        let detected = try #require(detector.frequency(in: voice.render(frameCount: detector.bufferSize)))
        #expect(abs(1200 * log2(detected / frequency)) < 2)
    }

    /// Like an organist playing a new key: the new Pitch sounds within 20 ms,
    /// with no slide through the Pitches in between, and no click.
    @Test func changingPitchSwitchesCleanlyWithNoSlide() throws {
        let a3 = 220.0, e4 = 329.628
        var voice = OrganSynth(sampleRate: Self.sampleRate)
        voice.start(frequency: a3)
        _ = voice.render(frameCount: 9_600)

        voice.start(frequency: e4)
        let switchover = voice.render(frameCount: 960)                 // 20 ms
        let detector = PitchDetector(sampleRate: Self.sampleRate)
        let after = voice.render(frameCount: detector.bufferSize)

        let detected = try #require(detector.frequency(in: after))
        #expect(abs(1200 * log2(detected / e4)) < 2)
        #expect(Self.largestStep(switchover + after) <= Self.steadyLargestStep(at: e4) * 1.1)
    }

    @Test func startingFadesInWithoutAClick() {
        var voice = OrganSynth(sampleRate: Self.sampleRate)
        voice.start(frequency: 220)
        let opening = voice.render(frameCount: 4_800)

        #expect(abs(opening[0]) < 0.001)
        #expect(Self.largestStep(opening) <= Self.steadyLargestStep(at: 220) * 1.05)
    }

    @Test func stoppingFadesOutToSilence() {
        var voice = OrganSynth(sampleRate: Self.sampleRate)
        voice.start(frequency: 220)
        _ = voice.render(frameCount: 9_600)
        #expect(!voice.isSilent)

        voice.stop()
        let ending = voice.render(frameCount: 9_600)

        #expect(Self.largestStep(ending) <= Self.steadyLargestStep(at: 220) * 1.05)
        #expect(voice.isSilent)
        #expect(voice.render(frameCount: 100).allSatisfy { $0 == 0 })
    }
}
