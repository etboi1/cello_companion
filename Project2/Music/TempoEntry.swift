import Foundation

/// A tempo typed into the Metronome: used as is if it's a whole number from
/// 30 to 300, clamped (with a message) if it's outside that, rejected (with a
/// message) if it isn't a whole number.
nonisolated enum TempoEntry: Equatable, Sendable {
    case accepted(Int)
    case clamped(Int)
    case rejected

    init(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let isNegative = trimmed.hasPrefix("-")
        let digits = isNegative ? trimmed.dropFirst() : Substring(trimmed)
        // A whole number: an optional minus, then ASCII digits only.
        guard !digits.isEmpty, digits.allSatisfy({ ("0"..."9").contains($0) }) else {
            self = .rejected
            return
        }
        // Too many digits for an Int is just very large (or very negative).
        let typed = Int(trimmed) ?? (isNegative ? Int.min : Int.max)
        let range = MetronomeSettings.tempoRange
        let clamped = min(max(typed, range.lowerBound), range.upperBound)
        self = clamped == typed ? .accepted(typed) : .clamped(clamped)
    }

    /// The tempo to use, or nil to keep the current one.
    var bpm: Int? {
        switch self {
        case .accepted(let bpm), .clamped(let bpm): bpm
        case .rejected: nil
        }
    }

    /// What to tell the user, if anything.
    var message: String? {
        let range = MetronomeSettings.tempoRange
        return switch self {
        case .accepted: nil
        case .clamped(let bpm): "Tempo goes from \(range.lowerBound) to \(range.upperBound) BPM, so it's set to \(bpm)."
        case .rejected: "Type a whole number of beats per minute, from \(range.lowerBound) to \(range.upperBound)."
        }
    }
}
