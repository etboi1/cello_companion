/// The instrument sound a drone is played with.
nonisolated enum DroneTimbre: String, CaseIterable, Identifiable, Sendable {
    case cello
    case organ

    var id: Self { self }

    var label: String {
        switch self {
        case .cello: "Cello"
        case .organ: "Organ"
        }
    }

    /// The pitches this timbre can play. The cello range ends at B5 because
    /// the recorded cello samples stop at A5.
    var range: PitchRange {
        switch self {
        case .organ: PitchRange(lowest: Pitch(.c, octave: 2), highest: Pitch(.c, octave: 7))
        case .cello: PitchRange(lowest: Pitch(.c, octave: 2), highest: Pitch(.b, octave: 5))
        }
    }
}
