import Foundation

// The audio hardware the coordinator drives. The real implementations use
// AVFoundation; tests and previews use fakes.

/// The microphone as Detect sees it: a stream of detected frequencies.
/// The real one listens through the audio engine; tests use a fake.
protocol PitchInput: AnyObject {
    func requestPermission() async -> Bool
    /// Starts listening; `onFrequency` gets each estimate, or nil for silence.
    func start(onFrequency: @escaping @MainActor (Double?) -> Void) throws
    func stop()
}

/// Plays the Drone. Calling `play` while playing changes Pitch (or timbre)
/// smoothly.
protocol DroneOutput: AnyObject {
    func play(_ pitch: Pitch, reference: Double, timbre: DroneTimbre) throws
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
