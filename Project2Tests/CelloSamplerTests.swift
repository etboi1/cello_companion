import Foundation
import Testing
@testable import Project2

struct CelloSamplerTests {
    static let sampleRate = 48_000.0

    static func voice(playing pitch: Pitch, reference: Double = 440) throws -> CelloSampler {
        var voice = CelloSampler(sampleRate: sampleRate)
        voice.start(try CelloSample.load(for: pitch), pitch: pitch, reference: reference)
        return voice
    }

    static func largestStep(_ samples: ArraySlice<Float>) -> Float {
        zip(samples, samples.dropFirst()).map { abs($1 - $0) }.max() ?? 0
    }

    /// Each sample's true pitch is measured when it loads, so the Drone is in
    /// tune even where the recording isn't (C4 and D#4 are ~25¢ flat).
    @Test(arguments: [
        (Pitch(.c, octave: 2), 440.0),
        (Pitch(.g, octave: 3), 440.0),     // shifted up from F#3
        (Pitch(.b, octave: 4), 440.0),     // shifted down from C5
        (Pitch(.e, octave: 3), 415.0),     // at a baroque reference
        (Pitch(.aSharp, octave: 5), 440.0),
        (Pitch(.b, octave: 5), 440.0),     // the largest shift
        (Pitch(.c, octave: 4), 440.0),     // from the flat C4 recording
        (Pitch(.e, octave: 4), 440.0),     // from the flat D#4 recording
    ])
    func theCelloSoundsAtTheDronePitch(pitch: Pitch, reference: Double) throws {
        var voice = try Self.voice(playing: pitch, reference: reference)
        _ = voice.render(frameCount: 24_000)               // past the fade-in

        let detector = PitchDetector(sampleRate: Self.sampleRate)
        let detected = try #require(detector.frequency(in: voice.render(frameCount: detector.bufferSize)))
        let expected = pitch.frequency(reference: reference)
        #expect(abs(1200 * log2(detected / expected)) < 5, "\(pitch.name): heard \(detected) Hz")
    }

    @Test func theLoopWrapsWithoutAClick() throws {
        let pitch = Pitch(.a, octave: 3)
        let sample = try CelloSample.load(for: pitch)
        var voice = try Self.voice(playing: pitch)
        // At A3 there's no shift, so output frames track the sample 1:1
        // (after converting sample rates). Render past the first wrap.
        let secondsToWrap = Double(sample.loopEnd - sample.loopStart) / sample.sampleRate
        let output = voice.render(frameCount: Int((secondsToWrap + 1.0) * Self.sampleRate))

        let wrapFrame = Int(secondsToWrap * Self.sampleRate)
        let window = Int(0.3 * Self.sampleRate)
        let aroundWrap = output[(wrapFrame - window)..<(wrapFrame + window)]
        let beforeWrap = output[(wrapFrame - 4 * window)..<(wrapFrame - window)]
        #expect(Self.largestStep(aroundWrap) <= Self.largestStep(beforeWrap) * 1.5)
    }

    @Test func changingToAnotherSampleCrossfadesWithoutAClick() throws {
        var voice = try Self.voice(playing: Pitch(.a, octave: 3))
        let steadyA3 = voice.render(frameCount: 48_000)
        let e3 = Pitch(.e, octave: 3)                        // plays from D#3
        voice.start(try CelloSample.load(for: e3), pitch: e3, reference: 440)
        let transition = voice.render(frameCount: 9_600)
        let steadyE3 = voice.render(frameCount: 48_000)

        let steady = max(Self.largestStep(steadyA3[24_000...]), Self.largestStep(steadyE3[...]))
        #expect(Self.largestStep(transition[...]) <= steady * 1.5)
    }

    @Test func changingPitchSwitchesCleanlyWithNoSlide() throws {
        // A3 to A#3 both play from the A3 sample, where a slide would be most
        // tempting; the new Pitch should simply start.
        var voice = try Self.voice(playing: Pitch(.a, octave: 3))
        _ = voice.render(frameCount: 24_000)
        let aSharp3 = Pitch(.aSharp, octave: 3)
        voice.start(try CelloSample.load(for: aSharp3), pitch: aSharp3, reference: 440)
        _ = voice.render(frameCount: 480)                               // 10 ms

        let detector = PitchDetector(sampleRate: Self.sampleRate)
        let detected = try #require(detector.frequency(in: voice.render(frameCount: detector.bufferSize)))
        #expect(abs(1200 * log2(detected / aSharp3.frequency(reference: 440))) < 5)
    }

    @Test func stoppingFadesOutToSilence() throws {
        var voice = try Self.voice(playing: Pitch(.c, octave: 3))
        _ = voice.render(frameCount: 24_000)
        voice.stop()
        _ = voice.render(frameCount: 24_000)

        #expect(voice.isSilent)
        #expect(voice.render(frameCount: 100).allSatisfy { $0 == 0 })
    }

    @Test func aMissingSampleIsAnErrorNotACrash() {
        #expect(throws: (any Error).self) {
            try CelloSample.load(from: URL(filePath: "/nonexistent/Cello_Z9.wav"))
        }
    }

    @Test func aSamplesTrueTuningIsMeasuredWhenItLoads() throws {
        // The C4 recording is about 26¢ flat of 261.63 Hz.
        let sample = try CelloSample.load(for: Pitch(.c, octave: 4))
        #expect(abs(1200 * log2(sample.recordedFrequency / 257.7)) < 3)
    }
}
