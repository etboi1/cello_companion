import Foundation
import Testing
import FirebaseFirestore
import FirebaseStorage
@testable import Project2

/// Saving and managing Recordings, against the Firestore and Storage emulators.
@MainActor
@Suite(.serialized, .enabled(if: FirebaseEmulator.isRunning, "Start the Firebase emulators first: npm run emulators"))
struct RecordingTests {
    let accounts = AccountService()
    let connection = FakeConnectivity()

    init() throws {
        try accounts.logOut()
    }

    private func journalForNewUser(email: String = FirebaseEmulator.uniqueEmail()) async throws -> PracticeJournal {
        try await accounts.signUp(email: email, password: "cello-pass", displayName: "Cellist")
        let journal = PracticeJournal(userID: try #require(accounts.currentAccount).uid, connectivity: connection)
        await journal.startListening()
        return journal
    }

    private func savedPracticeNote(in journal: PracticeJournal, title: String = "Bach") async throws -> PracticeNote {
        var practiceNote = journal.newPracticeNote()
        practiceNote.title = title
        try await journal.save(practiceNote)
        return practiceNote
    }

    /// A stand-in Take: a small file (its contents aren't played here).
    private func take(seconds: TimeInterval = 4.5) throws -> RecordedTake {
        let file = FileManager.default.temporaryDirectory.appending(path: "test-take-\(UUID().uuidString).m4a")
        try Data((0..<2_048).map { UInt8($0 % 251) }).write(to: file)
        return RecordedTake(file: file, duration: seconds)
    }

    @Test func savingATakeUploadsItsAudioAndListsTheRecordingOnItsPracticeNote() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let take = try take(seconds: 4.5)

        let recording = try await journal.saveTake(take, to: practiceNote)

        #expect(recording.title == "Recording 1")
        #expect(recording.practiceNoteID == practiceNote.id)
        #expect(recording.durationSeconds == 4.5)
        #expect(recording.fileName == "\(recording.id).m4a")
        try await eventually { journal.recordings(for: practiceNote).map(\.id) == [recording.id] }

        let downloaded = try await journal.audioFile(for: recording)
        #expect(try Data(contentsOf: downloaded) == Data(contentsOf: take.file))
    }

    @Test func recordingsAreNumberedPerPracticeNoteWithoutReusingNumbers() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let bach = try await savedPracticeNote(in: journal, title: "Bach")
        let elgar = try await savedPracticeNote(in: journal, title: "Elgar")

        let first = try await journal.saveTake(try take(), to: bach)
        let second = try await journal.saveTake(try take(), to: bach)
        #expect([first.title, second.title] == ["Recording 1", "Recording 2"])

        #expect(try await journal.saveTake(try take(), to: elgar).title == "Recording 1")

        try await journal.delete(first)
        try await eventually { journal.recordings(for: bach).count == 1 }
        #expect(try await journal.saveTake(try take(), to: bach).title == "Recording 3")
    }

    @Test func numbersAreNeverReusedEvenAfterDeletingEveryRecording() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let first = try await journal.saveTake(try take(), to: practiceNote)
        let second = try await journal.saveTake(try take(), to: practiceNote)

        try await journal.delete(first)
        try await journal.delete(second)
        try await eventually { journal.recordings(for: practiceNote).isEmpty }

        #expect(try await journal.saveTake(try take(), to: practiceNote).title == "Recording 3")
    }

    @Test func numbersAreNeverReusedAfterARenameAndADelete() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let first = try await journal.saveTake(try take(), to: practiceNote)
        let second = try await journal.saveTake(try take(), to: practiceNote)

        try await journal.rename(second, to: "Good take")
        try await journal.delete(first)
        try await eventually { journal.recordings(for: practiceNote).map(\.title) == ["Good take"] }

        #expect(try await journal.saveTake(try take(), to: practiceNote).title == "Recording 3")
    }

    @Test func aFailedSaveToANewBlankPracticeNoteLeavesNothingBehind() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let blank = journal.newPracticeNote()
        let missingAudio = RecordedTake(file: URL(filePath: "/nonexistent/take.m4a"), duration: 1)

        await #expect(throws: (any Error).self) { try await journal.saveTake(missingAudio, to: blank) }

        let reloaded = PracticeJournal(userID: blank.userID, connectivity: connection)
        await reloaded.startListening()
        defer { reloaded.stopListening() }
        #expect(reloaded.practiceNotes.isEmpty)
        #expect(reloaded.recordings.isEmpty)
    }

    @Test func deletingAPracticeNoteDeletesRecordingsThisDeviceHasNotLoaded() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let recording = try await journal.saveTake(try take(), to: practiceNote)

        // Another device (or a fresh launch) that hasn't loaded anything yet.
        let elsewhere = PracticeJournal(userID: practiceNote.userID, connectivity: connection)
        try await elsewhere.delete(practiceNote)

        try await eventually { journal.recordings.isEmpty && journal.practiceNotes.isEmpty }
        await #expect(throws: (any Error).self) { try await journal.audioFile(for: recording) }
    }

    @Test func deletingAPracticeNoteWithRecordingsOfflineIsRefusedAndNothingIsDeleted() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        _ = try await journal.saveTake(try take(), to: practiceNote)
        try await eventually { journal.recordings(for: practiceNote).count == 1 }
        connection.isOnline = false

        await #expect(throws: PracticeJournal.OfflineError.cannotDeleteRecordings) {
            try await journal.delete(practiceNote)
        }

        #expect(journal.practiceNotes.map(\.id) == [practiceNote.id])
        #expect(journal.recordings(for: practiceNote).count == 1)
    }

    // MARK: Trim

    /// The stored audio, read straight from Storage (not the local cache).
    private func storedDuration(of recording: Recording) async throws -> TimeInterval {
        let data = try await Storage.storage()
            .reference(withPath: PracticeJournal.storagePath(for: recording))
            .data(maxSize: 20 * 1024 * 1024)
        let file = FileManager.default.temporaryDirectory.appending(path: "stored-\(UUID().uuidString).m4a")
        try data.write(to: file)
        return try await AudioTrimmer.duration(of: file)
    }

    private func savedThreeSecondRecording(in journal: PracticeJournal) async throws -> (PracticeNote, Recording) {
        let practiceNote = try await savedPracticeNote(in: journal)
        let take = RecordedTake(file: try AudioTrimmerTests.threePitchFile(), duration: 3)
        return (practiceNote, try await journal.saveTake(take, to: practiceNote))
    }

    @Test func trimmingASavedRecordingReplacesItsAudioAndDuration() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let (practiceNote, recording) = try await savedThreeSecondRecording(in: journal)

        let trimmed = try await journal.trim(recording, to: 1.1...1.9)

        #expect(abs(trimmed.durationSeconds - 0.8) < 0.05)
        try await eventually {
            journal.recordings(for: practiceNote).first.map {
                $0.fileName == trimmed.fileName && abs($0.durationSeconds - 0.8) < 0.05
            } ?? false
        }
        // The trimmed audio is stored under a new name; the original is gone.
        #expect(trimmed.fileName != recording.fileName)
        #expect(abs(try await storedDuration(of: trimmed) - 0.8) < 0.05)
        await #expect(throws: (any Error).self) { try await storedDuration(of: recording) }
        // Playing it afterwards plays the trimmed audio.
        #expect(abs(try await AudioTrimmer.duration(of: journal.audioFile(for: trimmed)) - 0.8) < 0.05)
    }

    @Test func offlineTrimmingIsRefusedAndNothingChanges() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let (practiceNote, recording) = try await savedThreeSecondRecording(in: journal)
        connection.isOnline = false

        await #expect(throws: PracticeJournal.OfflineError.cannotTrimRecording) {
            try await journal.trim(recording, to: 1.1...1.9)
        }

        #expect(journal.recordings(for: practiceNote).first?.durationSeconds == 3)
        #expect(abs(try await storedDuration(of: recording) - 3) < 0.05)
    }

    @Test func aUserCannotTrimAnotherUsersRecording() async throws {
        let emailOfA = FirebaseEmulator.uniqueEmail()
        let journalA = try await journalForNewUser(email: emailOfA)
        let (practiceNoteOfA, recordingOfA) = try await savedThreeSecondRecording(in: journalA)
        journalA.stopListening()
        try accounts.logOut()

        let journalB = try await journalForNewUser()
        await #expect(throws: (any Error).self) { try await journalB.trim(recordingOfA, to: 0.5...1.5) }
        // Writing straight over A's stored audio is refused too.
        await #expect(throws: (any Error).self) {
            _ = try await Storage.storage().reference(withPath: PracticeJournal.storagePath(for: recordingOfA))
                .putFileAsync(from: try AudioTrimmerTests.threePitchFile())
        }
        journalB.stopListening()
        try accounts.logOut()

        // A's Recording is untouched.
        try await accounts.logIn(email: emailOfA, password: "cello-pass")
        let journalAAgain = PracticeJournal(userID: recordingOfA.userID, connectivity: connection)
        await journalAAgain.startListening()
        defer { journalAAgain.stopListening() }
        #expect(journalAAgain.recordings(for: practiceNoteOfA).first?.durationSeconds == 3)
        #expect(abs(try await storedDuration(of: recordingOfA) - 3) < 0.05)
    }

    @Test func aRecordingCanBeRenamed() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let recording = try await journal.saveTake(try take(), to: practiceNote)

        try await journal.rename(recording, to: "Bars 1–22 at 72")

        try await eventually { journal.recordings(for: practiceNote).first?.title == "Bars 1–22 at 72" }
    }

    @Test func deletingARecordingRemovesItAndItsAudio() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let keep = try await journal.saveTake(try take(), to: practiceNote)
        let remove = try await journal.saveTake(try take(), to: practiceNote)

        try await journal.delete(remove)

        try await eventually { journal.recordings(for: practiceNote).map(\.id) == [keep.id] }
        await #expect(throws: (any Error).self) { try await journal.audioFile(for: remove) }
    }

    @Test func deletingAPracticeNoteDeletesItsRecordingsAndTheirAudio() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        let first = try await journal.saveTake(try take(), to: practiceNote)
        let second = try await journal.saveTake(try take(), to: practiceNote)

        try await journal.delete(practiceNote)

        try await eventually { journal.recordings.isEmpty && journal.practiceNotes.isEmpty }
        for recording in [first, second] {
            await #expect(throws: (any Error).self) { try await journal.audioFile(for: recording) }
        }
    }

    @Test func offlineSavingIsRefusedAndNothingIsWritten() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let practiceNote = try await savedPracticeNote(in: journal)
        connection.isOnline = false

        await #expect(throws: PracticeJournal.OfflineError.cannotSaveRecording) {
            try await journal.saveTake(try take(), to: practiceNote)
        }

        let reloaded = PracticeJournal(userID: practiceNote.userID, connectivity: connection)
        await reloaded.startListening()
        defer { reloaded.stopListening() }
        #expect(reloaded.recordings.isEmpty)
    }

    @Test func savingToANewBlankPracticeNoteSavesThePracticeNoteToo() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }
        let blank = journal.newPracticeNote()

        let recording = try await journal.saveTake(try take(), to: blank)

        try await eventually { journal.practiceNotes.map(\.id) == [blank.id] }
        #expect(recording.practiceNoteID == blank.id)
    }

    @Test func aUserCannotReachAnotherUsersRecordingsOrAudio() async throws {
        let journalA = try await journalForNewUser()
        let practiceNoteOfA = try await savedPracticeNote(in: journalA)
        let recordingOfA = try await journalA.saveTake(try take(), to: practiceNoteOfA)
        journalA.stopListening()
        try accounts.logOut()

        let journalB = try await journalForNewUser()
        defer { journalB.stopListening() }

        await #expect(throws: (any Error).self) { try await journalB.audioFile(for: recordingOfA) }
        await #expect(throws: (any Error).self) { try await journalB.rename(recordingOfA, to: "Mine now") }
        await #expect(throws: (any Error).self) { try await journalB.delete(recordingOfA) }
        await #expect(throws: (any Error).self) { try await journalB.saveTake(try take(), to: practiceNoteOfA) }

        // Going around the journal (as a modified app could) is refused too.
        await #expect(throws: (any Error).self) {
            try await Firestore.firestore().collection("recordings").document(recordingOfA.id).getDocument(source: .server)
        }
    }

    @Test func aRecordingCannotBeWrittenWithoutAPracticeNote() async throws {
        let journal = try await journalForNewUser()
        defer { journal.stopListening() }

        await #expect(throws: (any Error).self) {
            try await Firestore.firestore().collection("recordings").document().setData([
                "userId": journal.userID,
                "practiceNoteId": "no-such-practice-note",
                "title": "Recording 1",
                "fileName": "x.m4a",
                "durationSeconds": 1.0,
                "createdAt": Timestamp(date: Date()),
            ])
        }
    }
}

@MainActor
final class FakeConnectivity: Connectivity {
    var isOnline = true
}
