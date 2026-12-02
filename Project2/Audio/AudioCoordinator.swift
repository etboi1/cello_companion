import Observation

/// The microphone as Detect sees it: a stream of detected frequencies.
/// The real one listens through the audio engine; tests use a fake.
protocol PitchInput: AnyObject {
    func requestPermission() async -> Bool
    /// Starts listening; `onFrequency` gets each estimate, or nil for silence.
    func start(onFrequency: @escaping @MainActor (Double?) -> Void) throws
    func stop()
}

/// The single model every screen uses for Detect, Drone, Metronome, and
/// Recording, enforcing the audio rules. So far it runs Detect:
///
/// - Nothing listens at launch until the Detect view appears (the app opens
///   on it, so Detect is the only thing on).
/// - Detect listens only while the Detect view is on screen (and the app is
///   in the foreground).
@Observable
final class AudioCoordinator {
    enum DetectStatus: Equatable {
        case off
        case listening
        /// The user hasn't allowed microphone access.
        case microphoneDenied
        /// The microphone couldn't be started (e.g. another app holds it).
        case unavailable
    }

    private(set) var detectStatus: DetectStatus = .off
    /// The latest detected frequency in Hz, or nil when nothing is heard.
    private(set) var detectedFrequency: Double?

    /// Empty blocks in a row (about half a second) before the readout clears.
    /// Fewer than this are treated as a dropout and keep the last frequency.
    static let silentBlocksBeforeClearing = 10

    @ObservationIgnored private let pitchInput: PitchInput
    @ObservationIgnored private var isDetectViewVisible = false
    @ObservationIgnored private var silentBlocks = 0

    init(pitchInput: PitchInput) {
        self.pitchInput = pitchInput
    }

    func detectViewAppeared() async {
        isDetectViewVisible = true
        await startDetectIfVisible()
    }

    func detectViewDisappeared() {
        isDetectViewVisible = false
        stopDetect()
    }

    /// The app moved to the background: stop listening, but remember whether
    /// the Detect view is showing so it can resume.
    func appWentToBackground() {
        stopDetect()
    }

    /// The app came back to the foreground, possibly from Settings after the
    /// user allowed the microphone: resume Detect if its view is showing.
    func appBecameActive() async {
        await startDetectIfVisible()
    }

    private func startDetectIfVisible() async {
        guard isDetectViewVisible, detectStatus != .listening else { return }
        let granted = await pitchInput.requestPermission()

        // The user may have left Detect while the permission prompt was up.
        guard isDetectViewVisible, detectStatus != .listening else { return }
        guard granted else {
            detectStatus = .microphoneDenied
            return
        }
        do {
            try pitchInput.start { [weak self] frequency in
                guard let self, self.detectStatus == .listening else { return }
                self.hear(frequency)
            }
            detectStatus = .listening
        } catch {
            detectStatus = .unavailable
        }
    }

    private func hear(_ frequency: Double?) {
        if let frequency {
            silentBlocks = 0
            detectedFrequency = frequency
        } else {
            silentBlocks += 1
            if silentBlocks >= Self.silentBlocksBeforeClearing {
                detectedFrequency = nil
            }
        }
    }

    private func stopDetect() {
        if detectStatus == .listening {
            pitchInput.stop()
        }
        detectStatus = .off
        detectedFrequency = nil
        silentBlocks = 0
    }
}
