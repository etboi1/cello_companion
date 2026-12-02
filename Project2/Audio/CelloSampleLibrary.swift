import Foundation
import os

/// Loads and measures the cello samples once, in the background from launch,
/// so choosing a Pitch never stalls the screen while a sample is read and
/// its tuning measured.
nonisolated final class CelloSampleLibrary: Sendable {
    private let loaded = OSAllocatedUnfairLock(initialState: [Pitch: CelloSample]())

    /// Starts loading every sample off the main thread.
    func preloadAll() {
        Task.detached(priority: .utility) { [self] in
            for pitch in CelloSamples.pitches {
                _ = try? sample(for: pitch)
            }
        }
    }

    /// The sample for `pitch`, loading it now if the background load hasn't
    /// reached it yet. Throws if the file is missing or unreadable.
    func sample(for pitch: Pitch) throws -> CelloSample {
        let recorded = CelloSamples.nearest(to: pitch).sample
        if let cached = loaded.withLock({ $0[recorded] }) { return cached }
        let sample = try CelloSample.load(for: recorded)
        loaded.withLock { $0[recorded] = sample }
        return sample
    }
}
