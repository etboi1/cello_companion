import AVFoundation

/// Records takes to `.m4a` files in the temporary folder with AVAudioRecorder,
/// which handles pause/resume and input metering.
final class SystemRecorder: RecordingInput {
    enum Failure: Error { case couldNotStart }

    private var recorder: AVAudioRecorder?

    func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start() throws -> URL {
        try AudioSession.activate()
        let file = FileManager.default.temporaryDirectory
            .appending(path: "take-\(UUID().uuidString).m4a")
        let recorder = try AVAudioRecorder(url: file, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ])
        recorder.isMeteringEnabled = true
        guard recorder.record() else { throw Failure.couldNotStart }
        self.recorder = recorder
        return file
    }

    func pause() { recorder?.pause() }
    func resume() { recorder?.record() }

    func stop() -> TimeInterval {
        let duration = recorder?.currentTime ?? 0
        recorder?.stop()
        recorder = nil
        return duration
    }

    /// Average power mapped from −50…0 dB to 0…1.
    var level: Float {
        guard let recorder else { return 0 }
        recorder.updateMeters()
        let decibels = recorder.averagePower(forChannel: 0)
        return min(max((decibels + 50) / 50, 0), 1)
    }

    var currentTime: TimeInterval { recorder?.currentTime ?? 0 }

    func delete(_ file: URL) {
        try? FileManager.default.removeItem(at: file)
    }
}
