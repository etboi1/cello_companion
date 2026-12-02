import Foundation
import Testing
import FirebaseFirestore
@testable import Project2

/// Runs against the Firebase Local Emulator Suite (`npm run emulators`).
@MainActor
@Suite(.serialized, .enabled(if: FirebaseEmulator.isRunning, "Start the Firebase emulators first: npm run emulators"))
struct PracticeJournalTests {
    let accounts = AccountService()

    init() throws {
        try accounts.logOut()
    }

    /// Signs up a fresh user and returns their journal, already listening.
    private func journalForNewUser() async throws -> PracticeJournal {
        try await accounts.signUp(email: FirebaseEmulator.uniqueEmail(), password: "cello-pass", displayName: "Cellist")
        let journal = PracticeJournal(userID: try #require(accounts.currentAccount).uid)
        await journal.startListening()
        return journal
    }

    @Test func savedPracticeNotesAreListedNewestFirst() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }

        var first = journal.newPracticeNote()
        first.title = "Scales"
        try await journal.save(first)

        var second = journal.newPracticeNote()
        second.body = "Bach Prelude, bars 1–22"
        try await journal.save(second)

        try await eventually { journal.practiceNotes.count == 2 }
        #expect(journal.practiceNotes.map(\.id) == [second.id, first.id])
        #expect(journal.practiceNotes.last?.title == "Scales")

        // A fresh journal (like the next launch) loads the same list.
        let reloaded = PracticeJournal(userID: first.userID)
        await reloaded.startListening()
        defer { reloaded.stopListening() }
        #expect(reloaded.practiceNotes.map(\.id) == [second.id, first.id])
    }

    @Test func anEmptyNewPracticeNoteIsDiscarded() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }

        var blank = journal.newPracticeNote()
        blank.title = "  "
        try await journal.save(blank)

        let reloaded = PracticeJournal(userID: blank.userID)
        await reloaded.startListening()
        defer { reloaded.stopListening() }
        #expect(reloaded.practiceNotes.isEmpty)
        #expect(journal.practiceNotes.isEmpty)
    }

    @Test func editsAreSavedAndBumpUpdatedAtButUnchangedSavesDoNot() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }

        var practiceNote = journal.newPracticeNote()
        practiceNote.title = "Elgar"
        try await journal.save(practiceNote)
        try await eventually { journal.practiceNotes.count == 1 }
        let firstSave = try #require(journal.practiceNotes.first).updatedAt

        try await Task.sleep(for: .milliseconds(20))
        try await journal.save(practiceNote)   // nothing changed
        try await eventually { journal.practiceNotes.first?.updatedAt == firstSave }
        #expect(journal.practiceNotes.first?.updatedAt == firstSave)

        practiceNote.body = "Opening chords close to the bridge."
        try await journal.save(practiceNote)
        try await eventually { journal.practiceNotes.first?.body == practiceNote.body }
        let edited = try #require(journal.practiceNotes.first)
        #expect(edited.title == "Elgar")
        #expect(edited.updatedAt > firstSave)
        // Firestore keeps microseconds, so allow for rounding on the way back.
        #expect(abs(edited.createdAt.timeIntervalSince(practiceNote.createdAt)) < 0.001)
    }

    @Test func deletingRemovesThePracticeNote() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }

        var keep = journal.newPracticeNote()
        keep.title = "Keep"
        var remove = journal.newPracticeNote()
        remove.title = "Remove"
        try await journal.save(keep)
        try await journal.save(remove)

        try await journal.delete(remove)

        let reloaded = PracticeJournal(userID: keep.userID)
        await reloaded.startListening()
        defer { reloaded.stopListening() }
        #expect(reloaded.practiceNotes.map(\.id) == [keep.id])
    }

    @Test func aUserCannotSeeChangeOrDeleteAnotherUsersPracticeNotes() async throws {
        let journalA = try await journalForNewUser()
        var practiceNoteOfA = journalA.newPracticeNote()
        practiceNoteOfA.title = "A's private practice"
        try await journalA.save(practiceNoteOfA)
        journalA.stopListening()
        try accounts.logOut()

        let journalB = try await journalForNewUser()
        defer { journalB.stopListening() }

        var tampered = practiceNoteOfA
        tampered.title = "Changed by B"
        await #expect(throws: (any Error).self) { try await journalB.save(tampered) }
        await #expect(throws: (any Error).self) { try await journalB.delete(practiceNoteOfA) }

        // Going around the journal (as a modified app could) is refused too.
        await #expect(throws: (any Error).self) {
            try await Firestore.firestore().collection("practiceNotes").document(practiceNoteOfA.id).getDocument(source: .server)
        }

        // From the editor, failures are reported rather than lost silently.
        #expect(journalB.writeFailure == nil)
        journalB.saveInBackground(tampered)
        try await eventually { journalB.writeFailure != nil }
        journalB.dismissWriteFailure()
        #expect(journalB.writeFailure == nil)

        journalB.deleteInBackground(practiceNoteOfA)
        try await eventually { journalB.writeFailure != nil }
    }

    @Test func aPracticeNoteIsSavedOnceTheJournalHasIt() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }

        var practiceNote = journal.newPracticeNote()
        #expect(!journal.isSaved(practiceNote))

        practiceNote.title = "Scales"
        try await journal.save(practiceNote)
        #expect(journal.isSaved(practiceNote))

        try await journal.delete(practiceNote)
        #expect(!journal.isSaved(practiceNote))
    }
}

/// Waits up to two seconds for `condition` to become true.
@MainActor
func eventually(_ condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    for _ in 0..<40 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(50))
    }
    Issue.record("Condition never became true", sourceLocation: sourceLocation)
}
