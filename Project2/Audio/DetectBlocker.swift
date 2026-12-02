/// What's playing or recording that stops Detect from listening.
nonisolated enum DetectBlocker: String, CaseIterable, Sendable {
    case drone, metronome, recording

    /// The message shown on Detect, naming exactly what's in the way.
    static func message(for blockers: [DetectBlocker]) -> String {
        if blockers.contains(.recording) { return "Finish recording to tune" }
        let names = allCases.filter(blockers.contains).map(\.rawValue)
        return "Stop the \(names.joined(separator: " and ")) to tune"
    }
}
