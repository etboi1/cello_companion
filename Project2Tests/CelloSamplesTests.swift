import Foundation
import Testing
@testable import Project2

struct CelloSamplesTests {
    @Test(arguments: [
        (Pitch(.c, octave: 2), Pitch(.c, octave: 2), 0),
        (Pitch(.cSharp, octave: 2), Pitch(.c, octave: 2), 1),
        (Pitch(.d, octave: 2), Pitch(.dSharp, octave: 2), -1),
        (Pitch(.g, octave: 3), Pitch(.fSharp, octave: 3), 1),
        (Pitch(.b, octave: 4), Pitch(.c, octave: 5), -1),
        (Pitch(.aSharp, octave: 5), Pitch(.a, octave: 5), 1),
        (Pitch(.b, octave: 5), Pitch(.a, octave: 5), 2),
    ])
    func eachPitchPlaysFromItsNearestSample(pitch: Pitch, sample: Pitch, semitones: Int) {
        let choice = CelloSamples.nearest(to: pitch)
        #expect(choice.sample == sample)
        #expect(choice.semitones == semitones)
    }

    @Test func noPitchInTheCelloRangeIsShiftedMoreThanASemitoneExceptB5() {
        let range = DroneTimbre.cello.range
        for octave in 2...5 {
            for pitchClass in PitchClass.allCases {
                let pitch = Pitch(pitchClass, octave: octave)
                guard range.contains(pitch) else { continue }
                let limit = pitch == Pitch(.b, octave: 5) ? 2 : 1
                #expect(abs(CelloSamples.nearest(to: pitch).semitones) <= limit, "\(pitch.name)")
            }
        }
    }

    @Test func everySampleIsBundledWithTheApp() {
        #expect(CelloSamples.pitches.count == 16)
        for pitch in CelloSamples.pitches {
            #expect(CelloSamples.url(for: pitch) != nil, "missing \(pitch.name)")
        }
    }
}
