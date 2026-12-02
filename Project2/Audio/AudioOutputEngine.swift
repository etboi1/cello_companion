import AVFoundation

/// The audio engine the Drone and Metronome play through. It runs while
/// either is playing and stops when neither is.
final class AudioOutputEngine {
    private let engine = AVAudioEngine()
    private var users = Set<ObjectIdentifier>()
    private var configurationObserver: NSObjectProtocol?

    init() {
        // iOS stops the engine when the audio setup changes (e.g. headphones
        // plugged in, or the recorder taking the microphone). Restart it if
        // the Drone or Metronome is still meant to be playing.
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.restartIfNeeded() }
        }
    }

    private func restartIfNeeded() {
        guard !users.isEmpty, !engine.isRunning else { return }
        engine.prepare()
        try? engine.start()
    }

    /// The sample rate the players should render at.
    var sampleRate: Double {
        let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        return rate > 0 ? rate : 48_000
    }

    /// Adds a mono source to the mix.
    func attach(_ node: AVAudioSourceNode, sampleRate: Double) {
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode,
                       format: AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
    }

    /// Prepares the session (needed before `sampleRate` is reliable).
    func prepareSession() throws {
        try AudioSession.activate()
    }

    /// Starts the engine for `user` if it isn't running.
    func acquire(_ user: AnyObject) throws {
        try AudioSession.activate()
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
        users.insert(ObjectIdentifier(user))
    }

    /// Stops the engine once no player needs it.
    func release(_ user: AnyObject) {
        users.remove(ObjectIdentifier(user))
        if users.isEmpty && engine.isRunning {
            engine.stop()
        }
    }
}
