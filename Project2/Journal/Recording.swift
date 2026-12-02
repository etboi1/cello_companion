import Foundation

/// An audio clip captured inside, and owned by, a single Practice Note.
nonisolated struct Recording: Identifiable, Hashable, Sendable {
    let id: String
    let userID: String
    let practiceNoteID: PracticeNote.ID
    var title: String
    /// The audio object's name in Storage: `<id>.m4a`.
    let fileName: String
    let durationSeconds: Double
    let createdAt: Date

    /// "Recording N" for automatic titles.
    static func automaticTitle(_ number: Int) -> String { "Recording \(number)" }

    /// The N of an automatic title, if this still has one.
    var automaticNumber: Int? {
        let prefix = "Recording "
        guard title.hasPrefix(prefix) else { return nil }
        return Int(title.dropFirst(prefix.count))
    }
}
