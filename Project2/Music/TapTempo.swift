import Foundation

/// Setting the tempo by tapping along with the beat.
///
/// The tempo is the average interval of the last 4 taps. When tapping stops
/// the tempo holds; after a pause of more than 2 seconds the next tap starts
/// a fresh average, so the gap doesn't count.
nonisolated struct TapTempo: Sendable {
    static let tapsAveraged = 4
    static let pauseBeforeFreshAverage: TimeInterval = 2

    /// The last tapped tempo, clamped to the Metronome's range; held after
    /// tapping stops.
    private(set) var bpm: Int?
    private var taps: [TimeInterval] = []

    /// Records a tap at `time` (seconds) and returns the new tempo, or nil
    /// when there aren't yet two taps to measure.
    @discardableResult
    mutating func tap(at time: TimeInterval) -> Int? {
        if let last = taps.last, time - last > Self.pauseBeforeFreshAverage {
            taps.removeAll()
        }
        taps.append(time)
        taps = Array(taps.suffix(Self.tapsAveraged))

        guard let first = taps.first, let last = taps.last, taps.count >= 2, last > first else { return nil }
        let averageInterval = (last - first) / Double(taps.count - 1)
        let range = MetronomeSettings.tempoRange
        let tapped = min(max(Int((60 / averageInterval).rounded()), range.lowerBound), range.upperBound)
        bpm = tapped
        return tapped
    }
}
