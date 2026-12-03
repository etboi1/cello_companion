import Foundation
import Testing
@testable import Project2

/// The Metronome must cut through a Drone: every beat click is clearly louder
/// than either Drone timbre, and a click on top of a Drone doesn't clip.
struct LoudnessBalanceTests {
    static let sampleRate = 48_000.0

    static func rms(_ samples: ArraySlice<Float>) -> Float {
        (samples.map { $0 * $0 }.reduce(0, +) / Float(max(samples.count, 1))).squareRoot()
    }

    static func decibels(_ ratio: Float) -> Float { 20 * log10(ratio) }

    /// A click's loudness as heard: RMS over its first 30 ms.
    static func clickLoudness(_ sound: ClickSound) -> Float {
        let click = ClickSounds.samples(for: sound, sampleRate: sampleRate)
        let window = Int(0.03 * sampleRate)
        return rms((click + [Float](repeating: 0, count: window)).prefix(window))
    }

    static func organ(at pitch: Pitch) -> [Float] {
        var organ = OrganSynth(sampleRate: sampleRate)
        organ.start(frequency: pitch.frequency(reference: 440))
        _ = organ.render(frameCount: 4_800)
        return organ.render(frameCount: 48_000)
    }

    static func cello(at pitch: Pitch) throws -> [Float] {
        var cello = CelloSampler(sampleRate: sampleRate)
        cello.start(try CelloSample.load(for: pitch), pitch: pitch, reference: 440)
        _ = cello.render(frameCount: 4_800)
        return cello.render(frameCount: 48_000)
    }

    static let dronePitches = [Pitch(.c, octave: 2), Pitch(.a, octave: 3), Pitch(.d, octave: 5)]

    @Test(arguments: [ClickSound.accent, .normal])
    func beatClicksAreAtLeastSixDecibelsLouderThanEitherDrone(click: ClickSound) throws {
        let clickLevel = Self.clickLoudness(click)
        for pitch in Self.dronePitches {
            let organ = Self.rms(Self.organ(at: pitch)[...])
            let cello = Self.rms(try Self.cello(at: pitch)[...])
            #expect(Self.decibels(clickLevel / organ) >= 6, "\(click) vs organ \(pitch.name)")
            #expect(Self.decibels(clickLevel / cello) >= 6, "\(click) vs cello \(pitch.name)")
        }
    }

    @Test func anAccentClickOnTopOfALoudDroneDoesNotClip() throws {
        let accentPeak = ClickSounds.samples(for: .accent, sampleRate: Self.sampleRate).map(abs).max() ?? 0
        for pitch in Self.dronePitches {
            let organPeak = Self.organ(at: pitch).map(abs).max() ?? 0
            let celloPeak = try Self.cello(at: pitch).map(abs).max() ?? 0
            #expect(accentPeak + max(organPeak, celloPeak) <= 1.0, "\(pitch.name)")
        }
    }
}
