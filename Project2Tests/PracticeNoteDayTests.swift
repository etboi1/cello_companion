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
        let practiceNotes = [
            Self.practiceNote("morning", at: Self.date(1, 9)),
            Self.practiceNote("lastWeek", at: Self.date(1, 9) - 7 * 86_400),
            Self.practiceNote("late", at: Self.date(1, 23, 59)),
            Self.practiceNote("justAfterMidnight", at: Self.date(2, 0, 1)),
        ]

        let days = PracticeNoteDay.group(practiceNotes, calendar: Self.calendar)

        #expect(days.map { $0.practiceNotes.map(\.id) } == [
            ["justAfterMidnight"],
            ["late", "morning"],
            ["lastWeek"],
        ])
        #expect(days.first?.startOfDay == Self.date(2, 0))
    }

    @Test func aTitledPracticeNoteIsListedByItsTitle() {
        let practiceNote = Self.practiceNote("1", at: Self.date(1, 15, 7), title: "  Bach Prelude  ")
        #expect(practiceNote.listTitle(timeZone: Self.calendar.timeZone) == "Bach Prelude")
    }

    @Test func anUntitledPracticeNoteIsListedByItsTimeOfDay() {
        let practiceNote = Self.practiceNote("1", at: Self.date(1, 15, 7), title: "   ")
        let label = practiceNote.listTitle(timeZone: Self.calendar.timeZone, locale: Locale(identifier: "en_US"))
        // ICU may put a narrow no-break space before "PM".
        #expect(label.replacingOccurrences(of: "\u{202F}", with: " ") == "3:07 PM")
    }

    @Test func aPracticeNoteWithOnlyWhitespaceIsBlank() {
        var practiceNote = Self.practiceNote("1", at: Self.date(1, 9))
        practiceNote.title = " \n"
        practiceNote.body = "  "
        #expect(practiceNote.isBlank)
        practiceNote.body = "Long tones"
        #expect(!practiceNote.isBlank)
    }
}
