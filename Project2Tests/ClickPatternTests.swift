import Testing
@testable import Project2

struct ClickPatternTests {
    private func sounds(_ settings: MetronomeSettings) -> [ClickSound?] {
        ClickPattern(settings).clicks.map(\.sound)
    }

    @Test func defaultsAreFourFourAtOneHundredWithTheFirstBeatAccented() {
        let settings = MetronomeSettings.default
        #expect(settings.timeSignature == .fourFour)
        #expect(settings.bpm == 100)
        #expect(settings.subdivision == .none)
        #expect(settings.beatSounds == [.accent, .normal, .normal, .normal])
    }

    @Test func fourFourClicksEachBeatWithTheDownbeatAccented() {
        #expect(sounds(.default) == [.accent, .normal, .normal, .normal])
    }

    @Test func threeFourHasThreeClicks() {
        var settings = MetronomeSettings.default
        settings.timeSignature = .threeFour
        #expect(sounds(settings) == [.accent, .normal, .normal])
    }

    @Test func sixEightClicksEveryEighthAccentingOneAndFour() {
        var settings = MetronomeSettings.default
        settings.timeSignature = .sixEight
        #expect(sounds(settings) == [.accent, .normal, .normal, .accent, .normal, .normal])
    }

    @Test func threeEightClicksEveryEighthAccentingOne() {
        var settings = MetronomeSettings.default
        settings.timeSignature = .threeEight
        #expect(sounds(settings) == [.accent, .normal, .normal])
    }

    @Test func subdivisionsAddSofterClicksBetweenBeats() {
        var settings = MetronomeSettings.default
        settings.timeSignature = .threeFour
        settings.subdivision = .three
        #expect(sounds(settings) == [
            .accent, .subdivision, .subdivision,
            .normal, .subdivision, .subdivision,
            .normal, .subdivision, .subdivision,
        ])
        #expect(ClickPattern(settings).clicks.map(\.beat) == [0, 0, 0, 1, 1, 1, 2, 2, 2])
    }

    @Test func subdivisionsInSixEightSplitEachEighth() {
        var settings = MetronomeSettings.default
        settings.timeSignature = .sixEight
        settings.subdivision = .two
        #expect(sounds(settings) == [
            .accent, .subdivision, .normal, .subdivision, .normal, .subdivision,
            .accent, .subdivision, .normal, .subdivision, .normal, .subdivision,
        ])
    }

    @Test func aSilentBeatSilencesItsSubdivisionsToo() {
        var settings = MetronomeSettings.default
        settings.subdivision = .four
        settings.beatSounds = [.accent, .silent, .normal, .silent]
        #expect(sounds(settings) == [
            .accent, .subdivision, .subdivision, .subdivision,
            nil, nil, nil, nil,
            .normal, .subdivision, .subdivision, .subdivision,
            nil, nil, nil, nil,
        ])
    }

    @Test func beatSoundsCycleAccentNormalSilent() {
        #expect(BeatSound.accent.next == .normal)
        #expect(BeatSound.normal.next == .silent)
        #expect(BeatSound.silent.next == .accent)
    }

    @Test func changingTheTimeSignatureResetsBeatSoundsToItsDefaults() {
        var settings = MetronomeSettings.default
        settings.beatSounds = [.silent, .silent, .silent, .silent]
        settings.timeSignature = .sixEight
        #expect(settings.beatSounds == [.accent, .normal, .normal, .accent, .normal, .normal])
    }

    @Test func tempoIsClampedToThirtyThroughThreeHundred() {
        var settings = MetronomeSettings.default
        settings.bpm = 10
        #expect(settings.bpm == 30)
        settings.bpm = 400
        #expect(settings.bpm == 300)
        settings.bpm = 72
        #expect(settings.bpm == 72)
    }

    /// x/4: one beat block per beat. x/8: BPM counts dotted quarters and each
    /// block is an eighth, a third of a beat.
    @Test func secondsBetweenClicksFollowTheTempoAndSubdivision() {
        var settings = MetronomeSettings.default
        settings.bpm = 120
        #expect(settings.secondsPerClick == 0.5)

        settings.subdivision = .four
        #expect(settings.secondsPerClick == 0.125)

        settings.timeSignature = .sixEight
        settings.subdivision = .none
        settings.bpm = 60
        // 6/8 at 60: two dotted quarters a second apart, so eighths every 1/3 s.
        #expect(abs(settings.secondsPerClick - 1.0 / 3.0) < 1e-12)
    }
}
