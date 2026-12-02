import Testing
@testable import Project2

struct PitchTests {
    @Test func pitchNamesUseSharpsAndIncludeTheOctave() {
        #expect(Pitch(.c, octave: 2).name == "C2")
        #expect(Pitch(.cSharp, octave: 3).name == "C#3")
        #expect(Pitch(.aSharp, octave: 4).name == "A#4")
    }

    @Test func everyPitchClassIsNamedWithSharpsNeverFlats() {
        let names = PitchClass.allCases.map(\.name)
        #expect(names == ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])
    }
}

struct PitchFrequencyTests {
    // Expected values are standard equal-temperament reference figures.
    @Test(arguments: [
        (Pitch(.a, octave: 4), 440.0, 440.0),
        (Pitch(.c, octave: 2), 440.0, 65.406),
        (Pitch(.c, octave: 7), 440.0, 2093.005),
        (Pitch(.cSharp, octave: 4), 440.0, 277.183),
        (Pitch(.a, octave: 3), 415.0, 207.5),
        (Pitch(.a, octave: 5), 445.0, 890.0),
        (Pitch(.c, octave: 4), 415.0, 246.761),
    ])
    func frequencyFollowsTheReferencePitch(pitch: Pitch, reference: Double, expectedHz: Double) {
        #expect(abs(pitch.frequency(reference: reference) - expectedHz) < 0.01)
    }
}

struct PitchRoundTripTests {
    @Test(arguments: [415.0, 440.0, 445.0])
    func everyDetectPitchsFrequencyReadsBackAsThatPitchInTune(reference: Double) throws {
        for octave in 2...7 {
            for pitchClass in PitchClass.allCases {
                let pitch = Pitch(pitchClass, octave: octave)
                guard PitchRange.detect.contains(pitch) else { continue }

                let reading = try #require(TuningReading(frequency: pitch.frequency(reference: reference), reference: reference))
                #expect(reading.pitch == pitch)
                #expect(abs(reading.cents) < 0.001)
            }
        }
    }
}
