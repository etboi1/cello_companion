import Foundation
import Testing
@testable import Project2

struct TuningReadingTests {
    @Test func exactReferenceFrequencyReadsAsA4InTune() throws {
        let reading = try #require(TuningReading(frequency: 440, reference: 440))
        #expect(reading.pitch == Pitch(.a, octave: 4))
        #expect(abs(reading.cents) < 0.001)
        #expect(reading.isInTune)
    }

    // Frequencies worked out by hand from standard tables.
    @Test(arguments: [
        // 66.0 Hz is about 15.6¢ sharp of C2 (65.406 Hz) at A4 = 440.
        (66.0, 440.0, Pitch(.c, octave: 2), 15.6),
        // 98.0 Hz is about 0.02¢ sharp of G2 (97.999 Hz).
        (98.0, 440.0, Pitch(.g, octave: 2), 0.02),
        // At A4 = 415, 440 Hz is about 101.27¢ above A4, so the nearest pitch
        // is A#4 at +1.27¢.
        (440.0, 415.0, Pitch(.aSharp, octave: 4), 1.27),
        // At A4 = 445, 440 Hz is about 19.6¢ flat of A4.
        (440.0, 445.0, Pitch(.a, octave: 4), -19.56),
        // 2093 Hz is C7 at A4 = 440.
        (2093.0, 440.0, Pitch(.c, octave: 7), 0.0),
    ])
    func nearestPitchAndCentsAtAnyReference(frequency: Double, reference: Double, pitch: Pitch, cents: Double) throws {
        let reading = try #require(TuningReading(frequency: frequency, reference: reference))
        #expect(reading.pitch == pitch)
        #expect(abs(reading.cents - cents) < 0.05)
    }

    @Test func withinFiveCentsIsInTuneAndBeyondIsNot() throws {
        let a4 = 440.0
        func hz(cents: Double) -> Double { a4 * pow(2, cents / 1200) }

        #expect(try #require(TuningReading(frequency: hz(cents: 4.9), reference: a4)).isInTune)
        #expect(try #require(TuningReading(frequency: hz(cents: -5.0), reference: a4)).isInTune)
        #expect(try #require(TuningReading(frequency: hz(cents: 5.1), reference: a4)).isInTune == false)
        #expect(try #require(TuningReading(frequency: hz(cents: -5.1), reference: a4)).isInTune == false)
    }

    @Test func nearestPitchKeepsCentsWithinHalfASemitone() throws {
        // 49¢ sharp of A4 still reads as A4; 51¢ sharp reads as A#4, 49¢ flat.
        let sharp49 = try #require(TuningReading(frequency: 440 * pow(2, 49.0 / 1200), reference: 440))
        #expect(sharp49.pitch == Pitch(.a, octave: 4))
        #expect(abs(sharp49.cents - 49) < 0.01)

        let sharp51 = try #require(TuningReading(frequency: 440 * pow(2, 51.0 / 1200), reference: 440))
        #expect(sharp51.pitch == Pitch(.aSharp, octave: 4))
        #expect(abs(sharp51.cents - -49) < 0.01)
    }

    @Test func frequenciesWhoseNearestPitchIsOutsideDetectRangeGiveNoReading() {
        // B1 (61.74 Hz) is below C2; C#7 (2217.46 Hz) is above C7.
        #expect(TuningReading(frequency: 61.74, reference: 440) == nil)
        #expect(TuningReading(frequency: 2217.46, reference: 440) == nil)
        #expect(TuningReading(frequency: 0, reference: 440) == nil)
    }
}
