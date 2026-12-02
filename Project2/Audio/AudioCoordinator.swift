import Foundation
import Observation

/// The microphone as Detect sees it: a stream of detected frequencies.
/// The real one listens through the audio engine; tests use a fake.
protocol PitchInput: AnyObject {
    func requestPermission() async -> Bool
    /// Starts listening; `onFrequency` gets each estimate, or nil for silence.
    func start(onFrequency: @escaping @MainActor (Double?) -> Void) throws
    func stop()
}

/// Plays the Drone. Calling `play` while playing changes Pitch smoothly.
protocol DroneOutput: AnyObject {
    func play(frequency: Double, timbre: DroneTimbre) throws
    func stop()
}

/// Plays the Metronome's clicks; `onBeat` reports each beat block as it sounds.
protocol MetronomeOutput: AnyObject {
    func start(_ settings: MetronomeSettings, onBeat: @escaping @MainActor (Int) -> Void) throws
    /// New settings take effect from the next click.
    func update(_ settings: MetronomeSettings)
    func stop()
}

/// Records takes from the microphone to `.m4a` files.
protocol RecordingInput: AnyObject {
    func requestPermission() async -> Bool
    /// Starts a new take and returns the file it's being recorded to.
    func start() throws -> URL
    func pause()
    func resume()
    /// Finishes the take and returns its length in seconds.
    func stop() -> TimeInterval
    /// The current input level, 0 (silence) to 1.
    var level: Float { get }
    /// Seconds recorded so far (not counting pauses).
    var currentTime: TimeInterval { get }
    func delete(_ file: URL)
}

/// A finished recording waiting to be saved or discarded.
struct RecordedTake: Equatable {
    let file: URL
    let duration: TimeInterval
}

enum RecordingState: Equatable {
    case none
    case recording(URL)
    case paused(URL)
    case stopped(RecordedTake)

    var isRecording: Bool { if case .recording = self { true } else { false } }
    var isPaused: Bool { if case .paused = self { true } else { false } }
    var take: RecordedTake? { if case .stopped(let take) = self { take } else { nil } }
    /// Recording or paused: the microphone belongs to the recorder.
    var isCapturing: Bool { isRecording || isPaused }
}

/// The single model every screen uses for Detect, Drone, Metronome, and
/// Recording, enforcing the audio rules:
///
/// - Nothing listens at launch until the Detect view appears (the app opens
///   on it, so Detect is the only thing on).
/// - Detect listens only while the Detect view is on screen (and the app is
///   in the foreground), and never while the Drone, Metronome, or a Recording
///   is active.
/// - Only one thing uses the microphone at a time: a Recording stops Detect.
/// - The Drone and Metronome keep playing across tab changes; the Metronome
///   may play during a Recording.
@Observable
final class AudioCoordinator {
    enum DetectStatus: Equatable {
        case off
        case listening
        /// The Drone, Metronome, or a Recording is active.
        case blockedByPlayback
        /// The user hasn't allowed microphone access.
        case microphoneDenied
        /// The microphone couldn't be started (e.g. another app holds it).
        case unavailable
    }

    enum RecordingProblem: Equatable {
        case microphoneDenied
        case unavailable
    }

    // MARK: State

    private(set) var detectStatus: DetectStatus = .off
    /// The latest detected frequency in Hz, or nil when nothing is heard.
    private(set) var detectedFrequency: Double?

    /// A4's frequency; remembered between launches.
    var referencePitch: Double {
        didSet {
            // In an @Observable class this re-enters didSet, so only when needed.
            let clamped = ReferencePitch.clamped(referencePitch)
            guard clamped == referencePitch else { referencePitch = clamped; return }
            settings.set(referencePitch, forKey: Keys.referencePitch)
            retuneDrone()
        }
    }

    /// Remembered between launches. Changing it keeps the Drone Pitch in the
    /// new timbre's range.
    var droneTimbre: DroneTimbre {
        didSet {
            settings.set(droneTimbre.rawValue, forKey: Keys.droneTimbre)
            dronePitch = droneTimbre.range.clamped(dronePitch)
            retuneDrone()
        }
    }

    /// The Pitch chosen on the Play Drone screen; changing it while playing
    /// glides there.
    var dronePitch = Pitch(.c, octave: 2) {
        didSet { retuneDrone() }
    }
    private(set) var isDronePlaying = false

    /// Starts from the defaults every launch. Changes apply while playing.
    var metronome = MetronomeSettings.default {
        didSet { if isMetronomePlaying { metronomeOutput.update(metronome) } }
    }
    private(set) var isMetronomePlaying = false
    /// The beat block sounding now, while the Metronome plays.
    private(set) var metronomeBeat: Int?

    private(set) var recording: RecordingState = .none
    private(set) var recordingProblem: RecordingProblem?

    /// The Drone or Metronome couldn't start.
    private(set) var playbackProblem: String?

    /// Empty blocks in a row (about half a second) before the readout clears.
    /// Fewer than this are treated as a dropout and keep the last frequency.
    static let silentBlocksBeforeClearing = 10

    // MARK: Dependencies

    private enum Keys {
        static let referencePitch = "referenceA4Hz"
        static let droneTimbre = "droneTimbre"
    }

    @ObservationIgnored private let pitchInput: PitchInput
    @ObservationIgnored private let droneOutput: DroneOutput
    @ObservationIgnored private let metronomeOutput: MetronomeOutput
    @ObservationIgnored private let recorder: RecordingInput
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private var isDetectViewVisible = false
    @ObservationIgnored private var silentBlocks = 0

    init(pitchInput: PitchInput, droneOutput: DroneOutput, metronomeOutput: MetronomeOutput,
         recorder: RecordingInput, settings: UserDefaults = .standard) {
        self.pitchInput = pitchInput
        self.droneOutput = droneOutput
        self.metronomeOutput = metronomeOutput
        self.recorder = recorder
        self.settings = settings
        let storedReference = settings.double(forKey: Keys.referencePitch)
        referencePitch = storedReference == 0 ? ReferencePitch.default : ReferencePitch.clamped(storedReference)
        droneTimbre = settings.string(forKey: Keys.droneTimbre).flatMap(DroneTimbre.init(rawValue:)) ?? .organ
    }

    /// Something is making sound or recording, so Detect must stay off.
    var isDetectBlocked: Bool {
        isDronePlaying || isMetronomePlaying || recording.isCapturing
    }

    // MARK: Detect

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
        guard !isDetectBlocked else {
            detectStatus = .blockedByPlayback
            return
        }
        let granted = await pitchInput.requestPermission()

        // The user may have left Detect, or started something, meanwhile.
        guard isDetectViewVisible, detectStatus != .listening else { return }
        guard !isDetectBlocked else {
            detectStatus = .blockedByPlayback
            return
        }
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

    /// Called whenever something starts making sound or recording.
    private func blockDetect() {
        guard isDetectViewVisible else { return }
        stopDetect()
        detectStatus = .blockedByPlayback
    }

    /// Called whenever something stops: Detect resumes once nothing's left.
    private func playbackEnded() {
        guard !isDetectBlocked, isDetectViewVisible else { return }
        Task { await startDetectIfVisible() }
    }

    // MARK: Drone

    func startDrone() {
        do {
            try droneOutput.play(frequency: droneFrequency, timbre: droneTimbre)
            isDronePlaying = true
            playbackProblem = nil
            blockDetect()
        } catch {
            playbackProblem = "The drone couldn't start."
        }
    }

    func stopDrone() {
        guard isDronePlaying else { return }
        droneOutput.stop()
        isDronePlaying = false
        playbackEnded()
    }

    private var droneFrequency: Double {
        dronePitch.frequency(reference: referencePitch)
    }

    private func retuneDrone() {
        guard isDronePlaying else { return }
        try? droneOutput.play(frequency: droneFrequency, timbre: droneTimbre)
    }

    // MARK: Metronome

    func startMetronome() {
        guard !isMetronomePlaying else { return }
        do {
            try metronomeOutput.start(metronome) { [weak self] beat in
                guard let self, self.isMetronomePlaying else { return }
                self.metronomeBeat = beat
            }
            isMetronomePlaying = true
            playbackProblem = nil
            blockDetect()
        } catch {
            playbackProblem = "The metronome couldn't start."
        }
    }

    func stopMetronome() {
        guard isMetronomePlaying else { return }
        metronomeOutput.stop()
        isMetronomePlaying = false
        metronomeBeat = nil
        playbackEnded()
    }

    // MARK: Recording

    func startRecording() async {
        guard recording == .none else { return }
        recordingProblem = nil
        guard await recorder.requestPermission() else {
            recordingProblem = .microphoneDenied
            return
        }
        stopDetect()   // one microphone user at a time
        do {
            recording = .recording(try recorder.start())
            blockDetect()
        } catch {
            recordingProblem = .unavailable
            playbackEnded()
        }
    }

    func pauseRecording() {
        guard case .recording(let file) = recording else { return }
        recorder.pause()
        recording = .paused(file)
    }

    func resumeRecording() {
        guard case .paused(let file) = recording else { return }
        recorder.resume()
        recording = .recording(file)
    }

    func stopRecording() {
        let file: URL
        switch recording {
        case .recording(let current), .paused(let current): file = current
        case .none, .stopped: return
        }
        recording = .stopped(RecordedTake(file: file, duration: recorder.stop()))
        playbackEnded()
    }

    /// Throws away a finished take and its file.
    func discardRecording() {
        if let take = recording.take {
            recorder.delete(take.file)
        }
        recording = .none
    }

    /// The input level while recording, 0 to 1.
    var recordingLevel: Float { recording.isRecording ? recorder.level : 0 }
    /// Seconds recorded so far.
    var recordingTime: TimeInterval { recording.isCapturing ? recorder.currentTime : (recording.take?.duration ?? 0) }
}
