import AVFoundation
import Testing
@testable import Project2

struct AudioTrimmerTests {
    /// A real .m4a: 1 s of A3, then 1 s of E4, then 1 s of A4.
    static func threePitchFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "three-pitches-\(UUID().uuidString).m4a")
        let sampleRate = 44_100.0
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
        ])
        for frequency in [220.0, 329.628, 440.0] {
            let tone = Signal.tone(frequency, partials: [1, 0.5], sampleRate: sampleRate, count: Int(sampleRate))
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(tone.count))!
            buffer.frameLength = AVAudioFrameCount(tone.count)
            for (index, sample) in tone.enumerated() { buffer.floatChannelData![0][index] = sample }
            try file.write(from: buffer)
        }
        return url
    }

    static func samples(of url: URL) throws -> (samples: [Float], sampleRate: Double) {
        let file = try AVAudioFile(forReading: url)
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
        try file.read(into: buffer)
        return (Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))),
                file.processingFormat.sampleRate)
    }

    @Test func trimmingKeepsOnlyTheChosenRange() async throws {
        let source = try Self.threePitchFile()

        let trimmed = try await AudioTrimmer.trim(source, to: 1.1...1.9)

        #expect(trimmed.file != source)
        #expect(abs(trimmed.duration - 0.8) < 0.05)
        #expect(abs(try await AudioTrimmer.duration(of: trimmed.file) - trimmed.duration) < 0.001)

        let (samples, sampleRate) = try Self.samples(of: trimmed.file)
        let detector = PitchDetector(sampleRate: sampleRate)
        let middle = samples.count / 2 - detector.bufferSize / 2
        let detected = try #require(detector.frequency(in: Array(samples[middle..<(middle + detector.bufferSize)])))
        #expect(abs(Signal.cents(detected, from: 329.628)) < 10)
    }

    @Test func trimmingFromTheStartDropsTheFirstPitch() async throws {
        let source = try Self.threePitchFile()

        let trimmed = try await AudioTrimmer.trim(source, to: 2.1...3.0)

        let (samples, sampleRate) = try Self.samples(of: trimmed.file)
        let detector = PitchDetector(sampleRate: sampleRate)
        let detected = try #require(detector.frequency(in: Array(samples.prefix(detector.bufferSize))))
        #expect(abs(Signal.cents(detected, from: 440)) < 10)
    }
}
