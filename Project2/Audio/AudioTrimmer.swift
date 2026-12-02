import AVFoundation

/// Trims audio off the start and end of an .m4a by re-exporting the kept
/// range to a new file.
nonisolated enum AudioTrimmer {
    enum Failure: Error { case cannotExport }

    /// Writes `range` (in seconds) of `file` to a new .m4a and returns it as
    /// a Take with its exact length. The original file is left alone.
    static func trim(_ file: URL, to range: ClosedRange<TimeInterval>) async throws -> RecordedTake {
        let asset = AVURLAsset(url: file)
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw Failure.cannotExport
        }
        export.timeRange = CMTimeRange(
            start: CMTime(seconds: range.lowerBound, preferredTimescale: 44_100),
            end: CMTime(seconds: range.upperBound, preferredTimescale: 44_100))
        let output = FileManager.default.temporaryDirectory.appending(path: "trimmed-\(UUID().uuidString).m4a")
        try await export.export(to: output, as: .m4a)
        return RecordedTake(file: output, duration: try await duration(of: output))
    }

    /// The length of an audio file in seconds.
    static func duration(of file: URL) async throws -> TimeInterval {
        try await AVURLAsset(url: file).load(.duration).seconds
    }
}
