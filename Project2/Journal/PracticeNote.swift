import Foundation

/// A dated journal entry a user writes about a practice session.
nonisolated struct PracticeNote: Identifiable, Hashable, Sendable {
    let id: String
    /// The owner's Firebase Auth uid.
    let userID: String
    var title: String
    var body: String
    /// Groups the list by day.
    let createdAt: Date
    var updatedAt: Date

    /// Nothing but whitespace in both the title and the body.
    var isBlank: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The row label in the list: the title, or the time of day when there
    /// isn't one, so same-day Practice Notes can be told apart.
    func listTitle(timeZone: TimeZone = .current, locale: Locale = .current) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty else { return trimmed }
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = timeZone
        return createdAt.formatted(style)
    }
}

/// One header's worth of the Practice Notes list.
nonisolated struct PracticeNoteDay: Identifiable, Sendable {
    /// Midnight at the start of the day.
    let day: Date
    /// Newest first.
    let practiceNotes: [PracticeNote]

    var id: Date { day }

    /// Groups Practice Notes by the calendar day they were created, newest
    /// day first and newest first within each day.
    static func group(_ practiceNotes: [PracticeNote], calendar: Calendar = .current) -> [PracticeNoteDay] {
        Dictionary(grouping: practiceNotes) { calendar.startOfDay(for: $0.createdAt) }
            .map { PracticeNoteDay(day: $0.key, practiceNotes: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.day > $1.day }
    }
}
