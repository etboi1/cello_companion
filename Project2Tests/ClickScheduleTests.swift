import Testing
@testable import Project2

struct ClickScheduleTests {
    /// Runs the schedule the way the audio engine does, one render block at a
    /// time, and returns the absolute frame of every click in `seconds`.
    private func clickFrames(_ settings: MetronomeSettings, sampleRate: Double, seconds: Double, blockSize: Int = 512) -> [(frame: Int, click: ClickPattern.Click)] {
        var schedule = ClickSchedule(settings: settings, sampleRate: sampleRate)
        var result: [(Int, ClickPattern.Click)] = []
        var start = 0
        let total = Int(seconds * sampleRate)
        while start <= total {
            for event in schedule.clicks(inNext: blockSize) {
                result.append((start + event.offset, event.click))
            }
            start += blockSize
        }
        return result.filter { $0.0 <= total }
    }

    @Test func threeHundredBPMHasNoDriftOverAMinute() {
        var settings = MetronomeSettings.default
        settings.bpm = 300
        let frames = clickFrames(settings, sampleRate: 44_100, seconds: 60)

        // 300 beats a minute: 301 clicks including both ends, 8820 frames apart.
        #expect(frames.count == 301)
        #expect(frames.last?.frame == 60 * 44_100)
        for (index, event) in frames.enumerated() {
            #expect(event.frame == index * 8_820)
        }
    }

    /// 113 BPM at 48 kHz is 25486.7… frames per click, so rounding errors
    /// would build up if each gap were rounded on its own.
    @Test func aTempoWithFractionalFramesStillLandsExactlyOnTheMinute() {
        var settings = MetronomeSettings.default
        settings.bpm = 113
        let frames = clickFrames(settings, sampleRate: 48_000, seconds: 60, blockSize: 333)

        #expect(frames.count == 114)
        #expect(frames.last?.frame == 60 * 48_000)
        for (index, event) in frames.enumerated() {
            let ideal = Double(index) * 48_000 * 60 / 113
            #expect(abs(Double(event.frame) - ideal) <= 1)
        }
    }

    @Test func clicksFollowTheBarPatternInOrder() {
        var settings = MetronomeSettings.default
        settings.timeSignature = .threeFour
        settings.bpm = 60
        let frames = clickFrames(settings, sampleRate: 1_000, seconds: 5.5, blockSize: 100)

        #expect(frames.map(\.click.beat) == [0, 1, 2, 0, 1, 2])
        #expect(frames.map(\.frame) == [0, 1_000, 2_000, 3_000, 4_000, 5_000])
    }

    /// A tempo change takes effect from the next click, without restarting
    /// the bar or shifting the click that's already due.
    @Test func changingTempoMidBarKeepsThePlaceInTheBar() {
        var settings = MetronomeSettings.default
        settings.bpm = 60
        var schedule = ClickSchedule(settings: settings, sampleRate: 1_000)

        let first = schedule.clicks(inNext: 1_500)          // clicks at 0 and 1000
        #expect(first.map(\.offset) == [0, 1_000])

        settings.bpm = 120
        schedule.update(settings)
        let next = schedule.clicks(inNext: 1_500)           // frames 1500..<3000
        // The click due at 2000 stays there; after it, clicks are 500 apart.
        #expect(next.map(\.offset) == [500, 1_000])
        #expect(next.map(\.click.beat) == [2, 3])
    }

    @Test func changingTheTimeSignatureStartsANewBarAtTheNextClick() {
        var settings = MetronomeSettings.default
        settings.bpm = 60
        var schedule = ClickSchedule(settings: settings, sampleRate: 1_000)
        _ = schedule.clicks(inNext: 1_500)                   // beats 0 and 1 played

        settings.timeSignature = .threeFour
        schedule.update(settings)
        let next = schedule.clicks(inNext: 1_000)

        #expect(next.map(\.click.beat) == [0])
        #expect(next.map(\.offset) == [500])
    }

    @Test func changingABeatSoundKeepsTheExactPlaceInTheBar() {
        var settings = MetronomeSettings.default
        settings.bpm = 60
        settings.subdivision = .two
        var schedule = ClickSchedule(settings: settings, sampleRate: 1_000)
        _ = schedule.clicks(inNext: 400)                     // beat 0 only; its "and" is next

        settings.beatSounds[1] = .accent
        schedule.update(settings)
        let next = schedule.clicks(inNext: 1_000)            // frames 400..<1400

        #expect(next.map(\.click.beat) == [0, 1])
        #expect(next.map(\.click.sound) == [.subdivision, .accent])
    }

    @Test func changingSubdivisionMidBeatCarriesOnFromTheNextBeat() {
        var settings = MetronomeSettings.default
        settings.bpm = 60
        settings.subdivision = .two
        var schedule = ClickSchedule(settings: settings, sampleRate: 1_000)
        _ = schedule.clicks(inNext: 400)                     // beat 0 only; mid-beat now

        settings.subdivision = .none
        schedule.update(settings)
        let next = schedule.clicks(inNext: 1_000)

        #expect(next.map(\.click.beat) == [1])
    }
}
