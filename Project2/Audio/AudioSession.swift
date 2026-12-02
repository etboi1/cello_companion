import AVFoundation

/// One audio session setup shared by Detect, the Drone, the Metronome, and
/// the recorder, so they can run together where the audio rules allow.
enum AudioSession {
    static func activate() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        // playAndRecord so playback and the microphone can share the session;
        // measurement mode turns off voice processing that would colour the
        // cello's sound for Detect and recordings.
        if session.category != .playAndRecord || session.mode != .measurement {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        }
        try session.setActive(true)
        #endif
    }
}
