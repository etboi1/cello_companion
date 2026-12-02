import Testing
@testable import Project2

struct TapTempoTests {
    @Test func theFirstTapAloneDoesNotSetATempo() {
        var tapTempo = TapTempo()
        #expect(tapTempo.tap(at: 10) == nil)
    }

    @Test func steadyTapsSetTheirTempo() {
        var tapTempo = TapTempo()
        _ = tapTempo.tap(at: 0)
        #expect(tapTempo.tap(at: 0.5) == 120)
        #expect(tapTempo.tap(at: 1.0) == 120)
        #expect(tapTempo.tap(at: 1.5) == 120)
    }

    @Test func theTempoIsTheAverageOfTheLastFourTaps() {
        var tapTempo = TapTempo()
        // A slow first gap, averaged in: (1.0 + 0.6 + 0.4) / 3 s = 0.667 s → 90 BPM.
        for time in [0, 1.0, 1.6, 2.0] { _ = tapTempo.tap(at: time) }
        #expect(tapTempo.bpm == 90)

        // A fifth tap drops the first: (0.6 + 0.4 + 0.5) / 3 s = 0.5 s → 120.
        #expect(tapTempo.tap(at: 2.5) == 120)
    }

    @Test func afterATwoSecondPauseTheNextTapStartsAFreshAverage() {
        var tapTempo = TapTempo()
        for time in [0, 0.5, 1.0] { _ = tapTempo.tap(at: time) }   // 120 BPM

        // Stopped tapping: the tempo holds…
        #expect(tapTempo.bpm == 120)
        // …and a tap after the pause neither counts the gap nor changes it.
        #expect(tapTempo.tap(at: 3.5) == nil)
        #expect(tapTempo.bpm == 120)
        // The new taps alone set the tempo.
        #expect(tapTempo.tap(at: 4.25) == 80)
    }

    @Test func tappedTempoIsClampedToTheMetronomeRange() {
        var tapTempo = TapTempo()
        _ = tapTempo.tap(at: 0)
        #expect(tapTempo.tap(at: 0.1) == 300)     // 600 BPM tapped
    }
}
