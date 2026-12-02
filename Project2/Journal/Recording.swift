import Foundation

/// An audio clip captured inside, and owned by, a single Practice Note.
nonisolated struct Recording: Identifiable, Hashable, Sendable {
    let id: String
    let userID: String
    let practiceNoteID: PracticeNote.ID
    var title: String
    /// The audio object's name in Storage: `<id>.m4a`, or `<id>-<suffix>.m4a`
    /// after a Trim.
    var fileName: String
    var durationSeconds: Double
    let createdAt: Date

    private static let automaticTitlePrefix = "Recording "

    /// "Recording N" for automatic titles.
    static func automaticTitle(_ number: Int) -> String { "\(automaticTitlePrefix)\(number)" }

    /// The N of an automatic title, if this still has one.
    var automaticNumber: Int? {
        guard title.hasPrefix(Self.automaticTitlePrefix) else { return nil }
        return Int(title.dropFirst(Self.automaticTitlePrefix.count))
    }
}
