import Testing
@testable import Project2

struct DetectBlockerTests {
    @Test func theMessageNamesExactlyWhatIsPlaying() {
        #expect(DetectBlocker.message(for: [.drone]) == "Stop the drone to tune")
        #expect(DetectBlocker.message(for: [.metronome]) == "Stop the metronome to tune")
        #expect(DetectBlocker.message(for: [.drone, .metronome]) == "Stop the drone and metronome to tune")
        #expect(DetectBlocker.message(for: [.metronome, .drone]) == "Stop the drone and metronome to tune")
        #expect(DetectBlocker.message(for: [.recording]) == "Finish recording to tune")
    }
}
