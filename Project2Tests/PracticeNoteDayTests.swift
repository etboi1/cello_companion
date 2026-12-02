import Foundation
import Testing
@testable import Project2

struct PracticeNoteDayTests {
    /// A fixed calendar so "which day" doesn't depend on the test machine.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Denver")!
        return calendar
    }()

    static func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    static func practiceNote(_ id: String, at createdAt: Date, title: String = "") -> PracticeNote {
        PracticeNote(id: id, userID: "u", title: title, body: "Scales", createdAt: createdAt, updatedAt: createdAt)
    }

    @Test func groupsByCalendarDayNewestDayAndNewestPracticeNoteFirst() {
        let notes = [
            Self.practiceNote("morning", at: Self.date(1, 9)),
            Self.practiceNote("lastWeek", at: Self.date(1, 9) - 7 * 86_400),
            Self.practiceNote("late", at: Self.date(1, 23, 59)),
            Self.practiceNote("justAfterMidnight", at: Self.date(2, 0, 1)),
        ]

        let days = PracticeNoteDay.group(notes, calendar: Self.calendar)

        #expect(days.map { $0.practiceNotes.map(\.id) } == [
            ["justAfterMidnight"],
            ["late", "morning"],
            ["lastWeek"],
        ])
        #expect(days.first?.day == Self.date(2, 0))
    }

    @Test func aTitledPracticeNoteIsListedByItsTitle() {
        let note = Self.practiceNote("1", at: Self.date(1, 15, 7), title: "  Bach Prelude  ")
        #expect(note.listTitle(timeZone: Self.calendar.timeZone) == "Bach Prelude")
    }

    @Test func anUntitledPracticeNoteIsListedByItsTimeOfDay() {
        let note = Self.practiceNote("1", at: Self.date(1, 15, 7), title: "   ")
        let label = note.listTitle(timeZone: Self.calendar.timeZone, locale: Locale(identifier: "en_US"))
        // ICU may put a narrow no-break space before "PM".
        #expect(label.replacingOccurrences(of: "\u{202F}", with: " ") == "3:07 PM")
    }

    @Test func aPracticeNoteWithOnlyWhitespaceIsBlank() {
        var note = Self.practiceNote("1", at: Self.date(1, 9))
        note.title = " \n"
        note.body = "  "
        #expect(note.isBlank)
        note.body = "Long tones"
        #expect(!note.isBlank)
    }
}
