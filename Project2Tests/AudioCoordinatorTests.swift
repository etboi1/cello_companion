import Testing
@testable import Project2

@MainActor
struct AudioCoordinatorTests {
    let microphone = FakePitchInput()
    let audio: AudioCoordinator

    init() {
        audio = AudioCoordinator(pitchInput: microphone)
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
