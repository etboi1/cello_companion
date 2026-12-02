import Foundation
import Testing
@testable import Project2

@MainActor
struct AudioCoordinatorTests {
    let microphone = FakePitchInput()
    let droneOutput = FakeDroneOutput()
    let metronomeOutput = FakeMetronomeOutput()
    let recorder = FakeRecorder()
    let settings = UserDefaults(suiteName: "AudioCoordinatorTests-\(UUID().uuidString)")!
    let audio: AudioCoordinator

    init() {
        audio = AudioCoordinator(pitchInput: microphone, droneOutput: droneOutput,
                                 metronomeOutput: metronomeOutput, recorder: recorder, settings: settings)
    }

    @Test func nothingListensUntilTheDetectViewAppears() {
        #expect(audio.detectStatus == .off)
        #expect(!microphone.isRunning)
    }

    @Test func atLaunchDetectIsTheOnlyThingOn() async {
        // The app opens on the Tuner's Detect view.
        await audio.detectViewAppeared()

        #expect(audio.detectStatus == .listening)
        #expect(microphone.isRunning)
    }

    @Test func detectStopsListeningWhenItsViewDisappears() async {
        await audio.detectViewAppeared()
        audio.detectViewDisappeared()

        #expect(audio.detectStatus == .off)
        #expect(!microphone.isRunning)
        #expect(audio.detectedFrequency == nil)
    }

    @Test func detectedFrequenciesComeThrough() async {
        await audio.detectViewAppeared()

        microphone.hear(440)
        #expect(audio.detectedFrequency == 440)

        microphone.hear(220)
        #expect(audio.detectedFrequency == 220)
    }

    /// Real input has the odd empty block in the middle of a held pitch; the readout shouldn't
    /// flicker to blank for those.
    @Test func aBriefDropoutKeepsTheLastFrequency() async {
        await audio.detectViewAppeared()
        microphone.hear(440)

        for _ in 0..<3 { microphone.hear(nil) }

        #expect(audio.detectedFrequency == 440)
    }

    @Test func sustainedSilenceClearsTheFrequency() async {
        await audio.detectViewAppeared()
        microphone.hear(440)

        // About half a second of empty blocks (they arrive ~23 times a second).
        for _ in 0..<AudioCoordinator.silentBlocksBeforeClearing { microphone.hear(nil) }

        #expect(audio.detectedFrequency == nil)
    }

    @Test func aDeniedMicrophoneIsReportedAndNothingListens() async {
        microphone.permissionGranted = false
        await audio.detectViewAppeared()

        #expect(audio.detectStatus == .microphoneDenied)
        #expect(!microphone.isRunning)
    }

    @Test func leavingDetectBeforePermissionIsAnsweredDoesNotStartListening() async {
        microphone.answerPermissionLater = true
        async let appeared: Void = audio.detectViewAppeared()
        await Task.yield()
        audio.detectViewDisappeared()
        microphone.answerPermission()
        await appeared

        #expect(audio.detectStatus == .off)
        #expect(!microphone.isRunning)
    }

    @Test func allowingTheMicrophoneInSettingsStartsDetectOnReturn() async {
        microphone.permissionGranted = false
        await audio.detectViewAppeared()
        #expect(audio.detectStatus == .microphoneDenied)

        microphone.permissionGranted = true   // the user allowed it in Settings
        await audio.appBecameActive()

        #expect(audio.detectStatus == .listening)
        #expect(microphone.isRunning)
    }

    @Test func detectStopsInTheBackgroundAndResumesWhenTheAppReturns() async {
        await audio.detectViewAppeared()

        audio.appWentToBackground()
        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .off)

        await audio.appBecameActive()
        #expect(microphone.isRunning)
        #expect(audio.detectStatus == .listening)
    }

    @Test func returningToTheAppDoesNotStartDetectOffItsView() async {
        await audio.detectViewAppeared()
        audio.detectViewDisappeared()

        audio.appWentToBackground()
        await audio.appBecameActive()

        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .off)
    }

    @Test func aMicrophoneThatFailsToStartIsReported() async {
        microphone.startError = FakePitchInput.Failure()
        await audio.detectViewAppeared()

        #expect(audio.detectStatus == .unavailable)
        #expect(!microphone.isRunning)
    }

    // MARK: Drone

    @Test func theDroneSoundsTheSelectedPitchAtTheReferencePitch() {
        audio.dronePitch = Pitch(.a, octave: 3)
        audio.startDrone()

        #expect(audio.isDronePlaying)
        #expect(droneOutput.frequency.map { abs($0 - 220) < 0.001 } == true)

        audio.referencePitch = 415
        #expect(droneOutput.frequency.map { abs($0 - 207.5) < 0.001 } == true)

        audio.dronePitch = Pitch(.e, octave: 3)
        #expect(droneOutput.frequency.map { abs($0 - 155.449) < 0.01 } == true)   // E3 at A4 = 415
    }

    @Test func stoppingTheDroneSilencesIt() {
        audio.startDrone()
        audio.stopDrone()

        #expect(!audio.isDronePlaying)
        #expect(droneOutput.frequency == nil)
    }

    @Test func switchingViewsAndTabsLeavesTheDronePlayingAndDetectOff() async {
        audio.startDrone()

        await audio.detectViewAppeared()      // switched to Detect
        #expect(audio.isDronePlaying)
        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .blockedByPlayback)

        audio.detectViewDisappeared()         // switched tab
        #expect(audio.isDronePlaying)
        #expect(droneOutput.frequency != nil)
    }

    @Test func startingTheDroneWhileDetectListensStopsDetect() async {
        await audio.detectViewAppeared()
        #expect(microphone.isRunning)

        audio.startDrone()

        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .blockedByPlayback)
    }

    @Test func stoppingTheLastPlaybackOnDetectStartsListening() async {
        audio.startDrone()
        audio.startMetronome()
        await audio.detectViewAppeared()

        audio.stopDrone()
        #expect(!microphone.isRunning)        // the metronome is still playing

        audio.stopMetronome()
        try? await eventually { microphone.isRunning }
        #expect(audio.detectStatus == .listening)
    }

    @Test func detectNamesWhatIsBlockingIt() async {
        #expect(audio.detectBlockers.isEmpty)

        audio.startDrone()
        #expect(audio.detectBlockers == [.drone])

        audio.startMetronome()
        #expect(audio.detectBlockers == [.drone, .metronome])

        audio.stopDrone()
        #expect(audio.detectBlockers == [.metronome])

        audio.stopMetronome()
        await audio.startRecording()
        #expect(audio.detectBlockers == [.recording])
    }

    @Test func aDroneThatCannotPlayIsReportedNotCrashed() {
        droneOutput.failsToPlay = true
        audio.droneTimbre = .cello
        audio.startDrone()

        #expect(!audio.isDronePlaying)
        #expect(audio.playbackProblem == .droneUnavailable)
    }

    @Test func theDronePitchStaysInTheTimbresRange() {
        audio.droneTimbre = .organ
        audio.dronePitch = Pitch(.c, octave: 7)

        audio.droneTimbre = .cello            // cello stops at B5

        #expect(audio.dronePitch == Pitch(.c, octave: 5))
    }

    @Test func referencePitchAndDroneTimbreAreRememberedBetweenLaunches() {
        audio.referencePitch = 432
        audio.droneTimbre = .organ

        let nextLaunch = AudioCoordinator(pitchInput: FakePitchInput(), droneOutput: FakeDroneOutput(),
                                          metronomeOutput: FakeMetronomeOutput(), recorder: FakeRecorder(), settings: settings)
        #expect(nextLaunch.referencePitch == 432)
        #expect(nextLaunch.droneTimbre == .organ)
    }

    // MARK: Detect blocked by playback

    @Test func stopAndTuneStopsTheDroneAndMetronomeAndStartsDetect() async {
        audio.startDrone()
        audio.startMetronome()
        await audio.detectViewAppeared()
        #expect(audio.detectStatus == .blockedByPlayback)

        await audio.stopPlaybackAndTune()

        #expect(!audio.isDronePlaying)
        #expect(!audio.isMetronomePlaying)
        #expect(droneOutput.frequency == nil)
        #expect(metronomeOutput.settings == nil)
        #expect(microphone.isRunning)
        #expect(audio.detectStatus == .listening)
    }

    @Test func cancellingLeavesDetectOffAndPlaybackRunning() async {
        audio.startMetronome()
        await audio.detectViewAppeared()

        // Cancel: nothing is stopped.
        #expect(audio.isMetronomePlaying)
        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .blockedByPlayback)
    }

    @Test func reopeningDetectWhilePlaybackContinuesIsBlockedAgain() async {
        audio.startDrone()
        await audio.detectViewAppeared()
        audio.detectViewDisappeared()      // e.g. went to Play Drone

        await audio.detectViewAppeared()

        #expect(audio.detectStatus == .blockedByPlayback)
        #expect(audio.detectBlockers == [.drone])
        #expect(!microphone.isRunning)
    }

    // MARK: Metronome

    @Test func theMetronomePlaysItsSettingsAndFollowsChanges() {
        audio.metronome.bpm = 120
        audio.startMetronome()

        #expect(audio.isMetronomePlaying)
        #expect(metronomeOutput.settings?.bpm == 120)

        audio.metronome.timeSignature = .sixEight
        #expect(metronomeOutput.settings?.timeSignature == .sixEight)
    }

    @Test func theCurrentBeatFollowsPlaybackAndClearsOnStop() {
        audio.startMetronome()
        metronomeOutput.reachBeat(2)
        #expect(audio.metronomeBeat == 2)

        audio.stopMetronome()
        #expect(!audio.isMetronomePlaying)
        #expect(metronomeOutput.settings == nil)
        #expect(audio.metronomeBeat == nil)
    }

    @Test func detectDoesNotRunWhileTheMetronomePlays() async {
        audio.startMetronome()
        await audio.detectViewAppeared()

        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .blockedByPlayback)
    }

    @Test func metronomeSettingsStartFromTheDefaultsEachLaunch() {
        #expect(audio.metronome == .default)
    }

    // MARK: Recording

    @Test func aRecordingStartsPausesResumesAndStops() async {
        await audio.startRecording()
        #expect(audio.recording.isRecording)
        #expect(recorder.isCapturing)

        audio.pauseRecording()
        #expect(audio.recording.isPaused)
        #expect(!recorder.isCapturing)

        audio.resumeRecording()
        #expect(audio.recording.isRecording)

        recorder.capturedSeconds = 12.5
        audio.stopRecording()
        #expect(audio.recording.take?.duration == 12.5)
        #expect(!recorder.isCapturing)
    }

    @Test func discardingATakeDeletesItsFile() async throws {
        await audio.startRecording()
        audio.stopRecording()
        let take = try #require(audio.recording.take)

        audio.discardRecording()

        #expect(recorder.deletedFiles == [take.file])
        #expect(audio.recording == .none)
    }

    @Test func trimmingATakeReplacesItAndDeletesTheOriginal() async throws {
        await audio.startRecording()
        recorder.capturedSeconds = 30
        audio.stopRecording()
        let original = try #require(audio.recording.take)
        let trimmedFile = URL(filePath: "/tmp/trimmed.m4a")

        audio.replaceTake(with: RecordedTake(file: trimmedFile, duration: 22.5))

        #expect(audio.recording.take == RecordedTake(file: trimmedFile, duration: 22.5))
        #expect(recorder.deletedFiles == [original.file])
    }

    @Test func detectCannotStartDuringARecording() async {
        await audio.startRecording()
        await audio.detectViewAppeared()

        #expect(!microphone.isRunning)
        #expect(audio.detectStatus == .blockedByPlayback)
    }

    @Test func recordingTakesTheMicrophoneFromDetect() async {
        await audio.detectViewAppeared()
        await audio.startRecording()

        #expect(!microphone.isRunning)
        #expect(recorder.isCapturing)
    }

    @Test func theMetronomeCanPlayDuringARecording() async {
        audio.startMetronome()
        await audio.startRecording()

        #expect(audio.isMetronomePlaying)
        #expect(recorder.isCapturing)
    }

    @Test func aDeniedMicrophoneMeansNoRecording() async {
        recorder.permissionGranted = false
        await audio.startRecording()

        #expect(audio.recording == .none)
        #expect(audio.recordingProblem == .microphoneDenied)
    }
}

@MainActor
final class FakeDroneOutput: DroneOutput {
    /// The sounding frequency, or nil when silent.
    private(set) var frequency: Double?
    private(set) var timbre: DroneTimbre?

    var failsToPlay = false

    func play(_ pitch: Pitch, reference: Double, timbre: DroneTimbre) throws {
        if failsToPlay { throw FakePitchInput.Failure() }
        self.frequency = pitch.frequency(reference: reference)
        self.timbre = timbre
    }

    func stop() {
        frequency = nil
        timbre = nil
    }
}

@MainActor
final class FakeMetronomeOutput: MetronomeOutput {
    /// What's playing, or nil when stopped.
    private(set) var settings: MetronomeSettings?
    private var onBeat: ((Int) -> Void)?

    func start(_ settings: MetronomeSettings, onBeat: @escaping @MainActor (Int) -> Void) throws {
        self.settings = settings
        self.onBeat = onBeat
    }

    func update(_ settings: MetronomeSettings) {
        self.settings = settings
    }

    func stop() {
        settings = nil
        onBeat = nil
    }

    func reachBeat(_ beat: Int) {
        onBeat?(beat)
    }
}

@MainActor
final class FakeRecorder: RecordingInput {
    var permissionGranted = true
    var capturedSeconds: TimeInterval = 3
    private(set) var isCapturing = false
    private(set) var deletedFiles: [URL] = []

    func requestPermission() async -> Bool { permissionGranted }

    func start() throws -> URL {
        isCapturing = true
        return URL(filePath: "/tmp/take-\(UUID().uuidString).m4a")
    }

    func pause() { isCapturing = false }
    func resume() { isCapturing = true }

    func stop() -> TimeInterval {
        isCapturing = false
        return capturedSeconds
    }

    var level: Float { isCapturing ? 0.5 : 0 }
    var currentTime: TimeInterval { capturedSeconds }

    func delete(_ file: URL) {
        deletedFiles.append(file)
    }
}

@MainActor
final class FakePitchInput: PitchInput {
    struct Failure: Error {}

    var permissionGranted = true
    var answerPermissionLater = false
    var startError: Error?
    private(set) var isRunning = false
    private var onFrequency: ((Double?) -> Void)?
    private var pendingPermission: CheckedContinuation<Bool, Never>?

    func requestPermission() async -> Bool {
        guard answerPermissionLater else { return permissionGranted }
        return await withCheckedContinuation { pendingPermission = $0 }
    }

    func answerPermission() {
        pendingPermission?.resume(returning: permissionGranted)
        pendingPermission = nil
    }

    func start(onFrequency: @escaping @MainActor (Double?) -> Void) throws {
        if let startError { throw startError }
        self.onFrequency = onFrequency
        isRunning = true
    }

    func stop() {
        isRunning = false
        onFrequency = nil
    }

    func hear(_ frequency: Double?) {
        onFrequency?(frequency)
    }
}
