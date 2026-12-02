/// How a single beat in the bar is played.
nonisolated enum BeatSound: Equatable, Sendable {
    case accent, normal, silent

    /// Tapping a beat block cycles accent → normal → silent.
    var next: BeatSound {
        switch self {
        case .accent: .normal
        case .normal: .silent
        case .silent: .accent
        }
    }

    var label: String {
        switch self {
        case .accent: "Accent"
        case .normal: "Normal"
        case .silent: "Silent"
        }
    }
}

nonisolated enum TimeSignature: String, CaseIterable, Identifiable, Sendable {
    case twoFour, threeFour, fourFour, fiveFour, threeEight, sixEight, nineEight, twelveEight

    var id: Self { self }

    var label: String {
        switch self {
        case .twoFour: "2/4"
        case .threeFour: "3/4"
        case .fourFour: "4/4"
        case .fiveFour: "5/4"
        case .threeEight: "3/8"
        case .sixEight: "6/8"
        case .nineEight: "9/8"
        case .twelveEight: "12/8"
        }
    }

    /// x/8 meters: every eighth gets a beat block, and the tempo counts
    /// dotted quarters (three eighths).
    var isEighthBased: Bool {
        [.threeEight, .sixEight, .nineEight, .twelveEight].contains(self)
    }

    /// Number of beat blocks in a bar.
    var beatCount: Int {
        switch self {
        case .twoFour: 2
        case .threeFour, .threeEight: 3
        case .fourFour: 4
        case .fiveFour: 5
        case .sixEight: 6
        case .nineEight: 9
        case .twelveEight: 12
        }
    }

    /// Beat 1 is always accented; x/8 meters also accent the start of each
    /// dotted-quarter pulse (beats 1 and 4 in 6/8).
    var defaultBeatSounds: [BeatSound] {
        (0..<beatCount).map { index in
            index == 0 || (isEighthBased && index % 3 == 0) ? .accent : .normal
        }
    }
}

/// The extra clicks played evenly between beats.
nonisolated enum Subdivision: Int, CaseIterable, Identifiable, Sendable {
    case none = 1, two, three, four

    var id: Self { self }
    var clicksPerBeat: Int { rawValue }

    var shortLabel: String {
        switch self {
        case .none: "♩"
        case .two: "♫"
        case .three: "3"
        case .four: "4"
        }
    }

    var menuLabel: String {
        switch self {
        case .none: "None"
        case .two: "2 per beat"
        case .three: "3 per beat (triplets)"
        case .four: "4 per beat"
        }
    }
}

/// Everything the metronome plays from. Not remembered between launches: it
/// starts from `default` every time.
nonisolated struct MetronomeSettings: Equatable, Sendable {
    static let tempoRange = 30...300
    static let `default` = MetronomeSettings()

    /// Changing it resets the beat sounds to the new meter's defaults.
    var timeSignature: TimeSignature = .fourFour {
        didSet { if timeSignature != oldValue { beatSounds = timeSignature.defaultBeatSounds } }
    }
    var subdivision: Subdivision = .none
    /// One per beat block.
    var beatSounds: [BeatSound] = TimeSignature.fourFour.defaultBeatSounds
    /// Beats per minute, clamped to 30–300. In x/8 meters it counts dotted
    /// quarters.
    var bpm: Int = 100 {
        didSet { bpm = min(max(bpm, Self.tempoRange.lowerBound), Self.tempoRange.upperBound) }
    }

    /// Time from one click to the next, including Subdivision clicks.
    var secondsPerClick: Double {
        let secondsPerBeatBlock = 60.0 / Double(bpm) / (timeSignature.isEighthBased ? 3 : 1)
        return secondsPerBeatBlock / Double(subdivision.clicksPerBeat)
    }
}

/// What a single click sounds like.
nonisolated enum ClickSound: Sendable {
    case accent, normal, subdivision
}

/// One bar of clicks, evenly spaced `secondsPerClick` apart.
nonisolated struct ClickPattern: Sendable {
    struct Click: Equatable, Sendable {
        /// The beat block it belongs to (0-based).
        let beat: Int
        /// Nil for a click that's silent.
        let sound: ClickSound?
    }

    let clicks: [Click]

    init(_ settings: MetronomeSettings) {
        let perBeat = settings.subdivision.clicksPerBeat
        clicks = settings.beatSounds.enumerated().flatMap { beat, beatSound in
            (0..<perBeat).map { step in
                let sound: ClickSound? = switch beatSound {
                case .silent: nil
                case .accent: step == 0 ? .accent : .subdivision
                case .normal: step == 0 ? .normal : .subdivision
                }
                return Click(beat: beat, sound: sound)
            }
        }
    }
}
