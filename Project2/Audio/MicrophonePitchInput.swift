import AVFoundation
import os

/// Listens to the microphone through the audio engine and runs the pitch
/// detector on overlapping blocks of input, off the main thread.
final class MicrophonePitchInput: PitchInput {
    enum Failure: Error { case noInputDevice }

    private let engine = AVAudioEngine()
    private var isTapInstalled = false

    func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start(onFrequency: @escaping @MainActor (Double?) -> Void) throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        // playAndRecord so the drone, metronome, and recorder can share the
        // session later; measurement mode turns off voice processing that
        // would colour the cello's sound.
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)
        #endif

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw Failure.noInputDevice }

        input.installTap(onBus: 0, bufferSize: 2_048, format: format,
                         block: Self.makeTap(sampleRate: format.sampleRate, onFrequency: onFrequency))
        isTapInstalled = true
        engine.prepare()
        do {
            try engine.start()
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if isTapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        engine.stop()
    }

    /// Built outside the main actor: the tap runs on the audio thread.
    private nonisolated static func makeTap(
        sampleRate: Double,
        onFrequency: @escaping @MainActor (Double?) -> Void
    ) -> AVAudioNodeTapBlock {
        let detector = PitchDetector(sampleRate: sampleRate)
        let window = SlidingWindow(size: detector.bufferSize)
        let analysis = DispatchQueue(label: "PitchDetection", qos: .userInteractive)

        return { buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            analysis.async {
                guard let block = window.append(samples) else { return }
                let frequency = detector.frequency(in: block)
                Task { @MainActor in onFrequency(frequency) }
            }
        }
    }
}

/// Keeps the most recent `size` samples; only used on the analysis queue.
private nonisolated final class SlidingWindow: @unchecked Sendable {
    private let size: Int
    private var samples: [Float] = []

    init(size: Int) { self.size = size }

    /// Adds new input and returns the latest full block, once there is one.
    func append(_ newSamples: [Float]) -> [Float]? {
        samples.append(contentsOf: newSamples)
        if samples.count > size { samples.removeFirst(samples.count - size) }
        return samples.count == size ? samples : nil
    }
}
