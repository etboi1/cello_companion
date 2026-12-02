import Testing
@testable import Project2

struct RangeRulesTests {
    @Test func detectCoversC2ThroughC7() {
        #expect(PitchRange.detect.contains(Pitch(.c, octave: 2)))
        #expect(PitchRange.detect.contains(Pitch(.c, octave: 7)))
        #expect(!PitchRange.detect.contains(Pitch(.b, octave: 1)))
        #expect(!PitchRange.detect.contains(Pitch(.cSharp, octave: 7)))
    }

    @Test func organDroneCoversC2ThroughC7() {
        #expect(DroneTimbre.organ.range.contains(Pitch(.c, octave: 2)))
        #expect(DroneTimbre.organ.range.contains(Pitch(.c, octave: 7)))
        #expect(!DroneTimbre.organ.range.contains(Pitch(.cSharp, octave: 7)))
        #expect(!DroneTimbre.organ.range.contains(Pitch(.b, octave: 1)))
    }

    @Test func celloDroneCoversC2ThroughB5() {
        #expect(DroneTimbre.cello.range.contains(Pitch(.c, octave: 2)))
        #expect(DroneTimbre.cello.range.contains(Pitch(.b, octave: 5)))
        #expect(!DroneTimbre.cello.range.contains(Pitch(.c, octave: 6)))
        #expect(!DroneTimbre.cello.range.contains(Pitch(.b, octave: 1)))
    }

    @Test func octaveStepperAllowsOnlyOctavesInTheTimbresRange() {
        #expect(DroneTimbre.organ.range.octaves(for: .c) == 2...7)
        #expect(DroneTimbre.organ.range.octaves(for: .b) == 2...6)
        #expect(DroneTimbre.cello.range.octaves(for: .c) == 2...5)
        #expect(DroneTimbre.cello.range.octaves(for: .b) == 2...5)
    }

    @Test func rangesDescribeThemselvesWithPitchNames() {
        #expect(DroneTimbre.organ.range.description == "C2–C7")
        #expect(DroneTimbre.cello.range.description == "C2–B5")
    }

    @Test func referencePitchDefaultsTo440AndStaysWithin415To445() {
        #expect(ReferencePitch.default == 440)
        #expect(ReferencePitch.range == 415...445)
        #expect(ReferencePitch.clamped(400) == 415)
        #expect(ReferencePitch.clamped(450) == 445)
        #expect(ReferencePitch.clamped(432) == 432)
    }
}
