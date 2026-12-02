import Foundation

/// A finished Take waiting to be saved as a Recording or discarded.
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
