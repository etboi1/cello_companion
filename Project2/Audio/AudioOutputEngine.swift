import AVFoundation

/// Something the output engine pulls mono samples from on the audio thread.
protocol SourceRenderer: AnyObject, Sendable {
    /// Fills `buffer` with the next samples. Called on the audio thread.
    nonisolated func render(into buffer: UnsafeMutableBufferPointer<Float>)
}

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

    /// Activates the audio session and returns the sample rate new sources
    /// should render at.
    func activate() throws -> Double {
        try AudioSession.activate()
        let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        return rate > 0 ? rate : 48_000
    }

    /// Adds a mono source, rendered at `sampleRate`, to the mix.
    func addSource(_ renderer: SourceRenderer, sampleRate: Double) {
        let node = Self.makeNode(for: renderer)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode,
                       format: AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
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

    private func restartIfNeeded() {
        guard !users.isEmpty, !engine.isRunning else { return }
        engine.prepare()
        try? engine.start()
    }

    /// Built outside the main actor: the node's block runs on the audio thread.
    private nonisolated static func makeNode(for renderer: SourceRenderer) -> AVAudioSourceNode {
        AVAudioSourceNode { _, _, frameCount, bufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            guard let data = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            renderer.render(into: UnsafeMutableBufferPointer(start: data, count: Int(frameCount)))
            return noErr
        }
    }
}
