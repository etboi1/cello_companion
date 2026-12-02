/// Works out which audio frame each metronome click lands on, one render
/// block at a time, for sample-accurate playback.
///
/// Click times are computed from an anchor (click n is at
/// anchor + n × framesPerClick, rounded), not by adding up rounded gaps, so
/// they never drift. A tempo change moves the anchor to the next click.
nonisolated struct ClickSchedule: Sendable {
    private(set) var settings: MetronomeSettings
    let sampleRate: Double

    private var pattern: ClickPattern
    private var framesPerClick: Double
    /// Frames already handed out.
    private var renderedFrames = 0
    private var anchorFrame = 0.0
    private var clicksSinceAnchor = 0
    /// Index into the pattern of the next click.
    private var clickIndex = 0

    init(settings: MetronomeSettings, sampleRate: Double) {
        self.settings = settings
        self.sampleRate = sampleRate
        pattern = ClickPattern(settings)
        framesPerClick = settings.secondsPerClick * sampleRate
    }

    private var nextClickFrame: Int {
        Int((anchorFrame + Double(clicksSinceAnchor) * framesPerClick).rounded())
    }

    /// The clicks in the next `frameCount` frames, with their offsets from the
    /// start of that block.
    mutating func clicks(inNext frameCount: Int) -> [(offset: Int, click: ClickPattern.Click)] {
        let end = renderedFrames + frameCount
        var events: [(offset: Int, click: ClickPattern.Click)] = []
        while nextClickFrame < end {
            events.append((nextClickFrame - renderedFrames, pattern.clicks[clickIndex]))
            clickIndex = (clickIndex + 1) % pattern.clicks.count
            clicksSinceAnchor += 1
        }
        renderedFrames = end
        return events
    }

    /// Applies new settings from the next click on. A new time signature
    /// starts a new bar there; other changes keep the place in the bar.
    mutating func update(_ newSettings: MetronomeSettings) {
        let oldClicksPerBeat = settings.subdivision.clicksPerBeat
        let newMeter = newSettings.timeSignature != settings.timeSignature

        anchorFrame = Double(nextClickFrame)
        clicksSinceAnchor = 0
        settings = newSettings
        pattern = ClickPattern(newSettings)
        framesPerClick = newSettings.secondsPerClick * sampleRate

        if newMeter {
            clickIndex = 0
        } else if newSettings.subdivision.clicksPerBeat != oldClicksPerBeat {
            // Mid-beat, carry on from the next beat rather than repeat this one.
            let beat = (clickIndex + oldClicksPerBeat - 1) / oldClicksPerBeat
            clickIndex = (beat * newSettings.subdivision.clicksPerBeat) % pattern.clicks.count
        }
    }
}
