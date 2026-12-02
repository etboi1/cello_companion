import Foundation

/// The recorded cello samples behind the cello Drone timbre: C, D#, F#, and A
/// in octaves 2–5, each tuned to A4 = 440 Hz.
nonisolated enum CelloSamples {
    static let pitches: [Pitch] = (2...5).flatMap { octave in
        [PitchClass.c, .dSharp, .fSharp, .a].map { Pitch($0, octave: octave) }
    }

    /// The sample to play `pitch` from, and how many semitones to shift it.
    /// Every Pitch is within a semitone of a sample, except A#5 and B5, which
    /// are shifted up from A5 (there's no C6 sample).
    static func nearest(to pitch: Pitch) -> (sample: Pitch, semitones: Int) {
        let target = pitch.semitonesFromA4
        let sample = pitches.min { abs($0.semitonesFromA4 - target) < abs($1.semitonesFromA4 - target) }!
        return (sample, target - sample.semitonesFromA4)
    }

    /// The bundled file for a sample Pitch (e.g. `Cello_D#2.wav`).
    static func url(for sample: Pitch, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "Cello_\(sample.name)", withExtension: "wav")
    }
}
