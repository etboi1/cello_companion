import Foundation

/// The letter name of a pitch without its octave. Always named with sharps.
nonisolated enum PitchClass: Int, CaseIterable, Identifiable, Sendable {
    case c, cSharp, d, dSharp, e, f, fSharp, g, gSharp, a, aSharp, b

    var id: Self { self }

    var name: String {
        switch self {
        case .c: "C"
        case .cSharp: "C#"
        case .d: "D"
        case .dSharp: "D#"
        case .e: "E"
        case .f: "F"
        case .fSharp: "F#"
        case .g: "G"
        case .gSharp: "G#"
        case .a: "A"
        case .aSharp: "A#"
        case .b: "B"
        }
    }

    /// How VoiceOver should say it, e.g. "C sharp".
    var spokenName: String {
        name.hasSuffix("#") ? "\(name.dropLast()) sharp" : name
    }
}

/// A specific musical tone, named by pitch class and octave (e.g. C2, A4).
nonisolated struct Pitch: Hashable, Sendable {
    let pitchClass: PitchClass
    let octave: Int

    init(_ pitchClass: PitchClass, octave: Int) {
        self.pitchClass = pitchClass
        self.octave = octave
    }

    var name: String { "\(pitchClass.name)\(octave)" }

    /// How VoiceOver should say it, e.g. "C sharp 3".
    var spokenName: String { "\(pitchClass.spokenName) \(octave)" }

    /// Semitones above (positive) or below (negative) A4.
    var semitonesFromA4: Int {
        (octave - 4) * 12 + pitchClass.rawValue - PitchClass.a.rawValue
    }

    /// The pitch a whole number of semitones away from A4.
    init(semitonesFromA4 semitones: Int) {
        let fromC0 = semitones + 4 * 12 + PitchClass.a.rawValue
        let octave = Int((Double(fromC0) / 12).rounded(.down))
        self.init(PitchClass(rawValue: fromC0 - octave * 12)!, octave: octave)
    }

    /// Equal-tempered frequency in Hz when A4 is tuned to `reference` Hz.
    func frequency(reference: Double) -> Double {
        reference * pow(2, Double(semitonesFromA4) / 12)
    }
}
