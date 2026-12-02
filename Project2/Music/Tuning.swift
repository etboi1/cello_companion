import Foundation

/// The lowest and highest pitch a feature supports (inclusive).
nonisolated struct PitchRange: Sendable {
    let lowest: Pitch
    let highest: Pitch

    func contains(_ pitch: Pitch) -> Bool {
        (lowest.semitonesFromA4...highest.semitonesFromA4).contains(pitch.semitonesFromA4)
    }

    /// The octaves in which `pitchClass` falls inside this range, for the
    /// Drone octave stepper. Every range used by the app includes each pitch
    /// class in its lowest octave.
    func octaves(for pitchClass: PitchClass) -> ClosedRange<Int> {
        let low = contains(Pitch(pitchClass, octave: lowest.octave)) ? lowest.octave : lowest.octave + 1
        let high = contains(Pitch(pitchClass, octave: highest.octave)) ? highest.octave : highest.octave - 1
        return low...max(low, high)
    }

    /// The nearest pitch in this range: out-of-range pitches move to the
    /// nearest octave that fits, keeping their pitch class where possible.
    func clamped(_ pitch: Pitch) -> Pitch {
        if contains(pitch) { return pitch }
        let octaves = octaves(for: pitch.pitchClass)
        let octave = min(max(pitch.octave, octaves.lowerBound), octaves.upperBound)
        return Pitch(pitch.pitchClass, octave: octave)
    }

    /// e.g. "C2–B5".
    var description: String { "\(lowest.name)–\(highest.name)" }

    /// Detect covers the cello's range from its open C string to high
    /// thumb position: C2–C7.
    static let detect = PitchRange(lowest: Pitch(.c, octave: 2), highest: Pitch(.c, octave: 7))
}

/// What Detect shows for one detected frequency: the nearest pitch and how
/// far the frequency is from it.
nonisolated struct TuningReading: Equatable, Sendable {
    /// Within this many cents either side counts as in tune.
    static let inTuneCents = 5.0

    let frequency: Double
    let pitch: Pitch
    /// Cents sharp (positive) or flat (negative) of `pitch`, within ±50.
    let cents: Double

    /// Inclusive of ±5¢; the tiny tolerance absorbs floating-point error from
    /// converting between Hz and cents.
    var isInTune: Bool { abs(cents) <= Self.inTuneCents + 1e-9 }

    /// Returns nil when the frequency's nearest pitch is outside Detect's range.
    init?(frequency: Double, reference: Double) {
        guard frequency > 0, reference > 0 else { return nil }
        let semitonesFromA4 = 12 * log2(frequency / reference)
        let nearest = Int(semitonesFromA4.rounded())
        let pitch = Pitch(semitonesFromA4: nearest)
        guard PitchRange.detect.contains(pitch) else { return nil }

        self.frequency = frequency
        self.pitch = pitch
        self.cents = (semitonesFromA4 - Double(nearest)) * 100
    }
}

/// The frequency the user tunes A4 to. Every other pitch's target frequency is
/// derived from it.
nonisolated enum ReferencePitch {
    static let `default` = 440.0
    static let range = 415.0...445.0

    static func clamped(_ hz: Double) -> Double {
        min(max(hz, range.lowerBound), range.upperBound)
    }
}
