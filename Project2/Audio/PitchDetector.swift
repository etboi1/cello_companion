import Accelerate

/// Estimates the fundamental frequency of a block of microphone audio, tuned
/// for the cello's range (C2 at a low reference pitch up to just above C7).
///
/// Uses the YIN algorithm (de Cheveigné & Kawahara, 2002): find the shortest
/// lag at which the signal best matches a delayed copy of itself, then refine
/// it between samples.
nonisolated struct PitchDetector: Sendable {
    let sampleRate: Double
    /// How many samples `frequency(in:)` needs.
    let bufferSize: Int

    /// Lowest and highest frequency reported: a little below C2 at A4 = 415
    /// (61.7 Hz) and a little above C7 at A4 = 445 (2117 Hz).
    private static let lowestHz = 55.0
    private static let highestHz = 2_400.0
    /// Below this RMS level the input counts as silence.
    private static let silenceRMS: Float = 0.005
    /// YIN's dip threshold: lower is stricter about what counts as pitched.
    private static let threshold: Float = 0.15
    /// A dip already this good is taken as the period; only weaker ones are
    /// checked against twice the lag.
    private static let octaveCheckFloor: Float = 0.02
    /// How much better a longer lag must fit to win.
    private static let octaveCheckRatio: Float = 0.2
    /// Only first dips below this are checked: the weak-fundamental problem
    /// is a low-string one, and at high Pitches a period that falls between
    /// samples would make a longer lag look better than it is.
    private static let octaveCheckBelowHz = 400.0
    /// The octave check never lands below this: just under C2 at A4 = 415.
    private static let lowestOctaveCheckResultHz = 60.0

    private let minLag: Int
    private let maxLag: Int
    private let window: Int

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        minLag = max(2, Int(sampleRate / Self.highestHz))
        maxLag = Int((sampleRate / Self.lowestHz).rounded(.up))
        // At least two periods of the lowest pitch to compare, rounded up to
        // a power of two for the audio tap.
        var size = 1
        while size < maxLag * 3 { size *= 2 }
        bufferSize = size
        window = size - maxLag
    }

    /// The detected frequency in Hz, or nil for silence or unpitched sound.
    func frequency(in samples: [Float]) -> Double? {
        guard samples.count >= bufferSize else { return nil }
        let samples = Array(samples.prefix(bufferSize))
        guard vDSP.rootMeanSquare(samples) >= Self.silenceRMS else { return nil }

        // d(lag): squared difference between the window and its delayed copy.
        var difference = [Float](repeating: 0, count: maxLag + 2)
        samples.withUnsafeBufferPointer { buffer in
            let base = buffer.baseAddress!
            for lag in 1...(maxLag + 1) {
                vDSP_distancesq(base, 1, base + lag, 1, &difference[lag], vDSP_Length(window))
            }
        }

        // d'(lag): cumulative-mean-normalized difference.
        var normalized = [Float](repeating: 1, count: maxLag + 2)
        var runningSum: Float = 0
        for lag in 1...(maxLag + 1) {
            runningSum += difference[lag]
            normalized[lag] = runningSum > 0 ? difference[lag] * Float(lag) / runningSum : 1
        }

        // The first dip below the threshold, followed down to its minimum.
        guard var lag = (minLag...maxLag).first(where: { normalized[$0] < Self.threshold }) else { return nil }
        lag = localMinimum(normalized, from: lag)

        // A low cello string can have a fundamental much weaker than its
        // second harmonic, so the first dip is at half the true period. If
        // twice the lag fits far better, that's the pitch, as long as it
        // stays within Detect's range.
        if normalized[lag] > Self.octaveCheckFloor, sampleRate / Double(lag) < Self.octaveCheckBelowHz {
            let center = lag * 2
            let window = (center - center / 20)...(center + center / 20)
            if window.upperBound <= maxLag, sampleRate / Double(window.upperBound) >= Self.lowestOctaveCheckResultHz {
                let best = window.min { normalized[$0] < normalized[$1] }!
                if normalized[best] < normalized[lag] * Self.octaveCheckRatio {
                    lag = best
                }
            }
        }

        // Parabolic interpolation around the minimum for sub-sample accuracy.
        let before = difference[lag - 1], at = difference[lag], after = difference[lag + 1]
        let curvature = before - 2 * at + after
        let offset = curvature > 0 ? 0.5 * (before - after) / curvature : 0
        return sampleRate / (Double(lag) + Double(offset))
    }

    private func localMinimum(_ values: [Float], from start: Int) -> Int {
        var index = start
        while index < maxLag && values[index + 1] < values[index] { index += 1 }
        return index
    }
}
