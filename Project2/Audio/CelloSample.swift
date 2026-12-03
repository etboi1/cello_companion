import AVFoundation

/// One recorded cello sample, mixed to mono, with the steady stretch the
/// Drone loops over: it skips the bow's attack at the start and the release
/// at the end, and blends the end of the loop into its start.
nonisolated struct CelloSample: Sendable {
    enum Failure: Error { case missing(String) }

    /// The Pitch recorded (at A4 = 440 Hz).
    let pitch: Pitch
    let samples: [Float]
    let sampleRate: Double
    let loopStart: Int
    let loopEnd: Int
    /// Frames before `loopEnd` over which the loop blends into its start.
    let crossfade: Int
    /// The frequency actually recorded, measured across the loop. Playback
    /// tunes from this, so the Drone is in tune even where a recording isn't.
    let recordedFrequency: Double
    /// The loop's loudness (RMS). Playback scales by this so every sample
    /// sounds equally loud, whatever level it was recorded at.
    let loopLoudness: Float

    /// Loads the sample the cello Drone uses for `pitch`.
    static func load(for pitch: Pitch, in bundle: Bundle = .main) throws -> CelloSample {
        let sample = CelloSamples.nearest(to: pitch).sample
        guard let url = CelloSamples.url(for: sample, in: bundle) else {
            throw Failure.missing("Cello_\(sample.name).wav")
        }
        return try load(from: url, pitch: sample)
    }

    static func load(from url: URL, pitch: Pitch = Pitch(.a, octave: 3)) throws -> CelloSample {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)) else {
            throw Failure.missing(url.lastPathComponent)
        }
        try file.read(into: buffer)
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else {
            throw Failure.missing(url.lastPathComponent)
        }

        let frames = Int(buffer.frameLength)
        let channelCount = Int(format.channelCount)
        var mono = [Float](repeating: 0, count: frames)
        for channel in 0..<channelCount {
            for frame in 0..<frames { mono[frame] += channels[channel][frame] }
        }
        if channelCount > 1 {
            let scale = 1 / Float(channelCount)
            for frame in 0..<frames { mono[frame] *= scale }
        }
        return CelloSample(pitch: pitch, samples: mono, sampleRate: format.sampleRate)
    }

    init(pitch: Pitch, samples: [Float], sampleRate: Double) {
        self.pitch = pitch
        self.samples = samples
        self.sampleRate = sampleRate
        let count = samples.count
        loopStart = min(Int(1.5 * sampleRate), count / 4)
        loopEnd = max(count - min(Int(0.75 * sampleRate), count / 6), loopStart + 2)
        crossfade = min(Int(0.25 * sampleRate), (loopEnd - loopStart) / 4, loopStart)
        recordedFrequency = Self.measureFrequency(of: samples, sampleRate: sampleRate,
                                                  in: loopStart..<loopEnd, expected: pitch.frequency(reference: 440))
        let loop = samples[loopStart..<loopEnd]
        loopLoudness = (loop.map { $0 * $0 }.reduce(0, +) / Float(max(loop.count, 1))).squareRoot()
    }

    /// The median detected frequency at several points in `range`. Falls back
    /// to `expected` if detection fails or lands more than 60¢ away (which
    /// would mean a misreading, not a tuning error).
    private static func measureFrequency(of samples: [Float], sampleRate: Double, in range: Range<Int>, expected: Double) -> Double {
        let detector = PitchDetector(sampleRate: sampleRate)
        let step = max(Int(sampleRate / 4), 1)
        let readings = stride(from: range.lowerBound, to: range.upperBound - detector.bufferSize, by: step)
            .compactMap { start in detector.frequency(in: Array(samples[start..<(start + detector.bufferSize)])) }
            .sorted()
        guard !readings.isEmpty else { return expected }
        let median = readings[readings.count / 2]
        return abs(1200 * log2(median / expected)) <= 60 ? median : expected
    }
}
