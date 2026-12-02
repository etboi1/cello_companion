import AVFoundation
import Observation

/// Plays an audio file: a finished Take on the recorder screen, or a saved
/// Recording on its Practice Note.
@Observable
final class AudioFilePlayer {
    private(set) var isPlaying = false
    private(set) var duration: TimeInterval = 0
    /// Playback position in seconds; set it to seek.
    var position: TimeInterval = 0 {
        didSet { if !isUpdatingPosition { player?.currentTime = position } }
    }

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var isUpdatingPosition = false
    @ObservationIgnored private var ticker: Task<Void, Never>?
    /// Where playback stops, when previewing part of the file.
    @ObservationIgnored private var stopPosition: TimeInterval?

    func load(_ file: URL) {
        player = try? AVAudioPlayer(contentsOf: file)
        duration = player?.duration ?? 0
        position = 0
    }

    func togglePlayback() {
        isPlaying ? pause() : play()
    }

    /// Plays just `range` (seconds), e.g. to preview a Trim.
    func play(_ range: ClosedRange<TimeInterval>) {
        guard let player else { return }
        player.currentTime = range.lowerBound
        stopPosition = range.upperBound
        startPlaying()
    }

    func play() {
        guard let player else { return }
        stopPosition = nil
        if player.currentTime >= player.duration - 0.05 { player.currentTime = 0 }
        startPlaying()
    }

    private func startPlaying() {
        guard let player else { return }
        try? AudioSession.activate()
        player.play()
        isPlaying = true
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                self?.tick()
            }
        }
    }

    func pause() {
        player?.pause()
        isPlaying = false
        ticker?.cancel()
    }

    private func tick() {
        guard let player else { return }
        isUpdatingPosition = true
        position = player.currentTime
        isUpdatingPosition = false
        if !player.isPlaying || (stopPosition.map { player.currentTime >= $0 } ?? false) { pause() }
    }
}
