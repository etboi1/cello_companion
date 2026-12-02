import Foundation
import Observation
import FirebaseFirestore

/// The single interface for a user's Practice Notes (and, from ticket 11,
/// their Recordings), backed by Firestore.
///
/// Reads come from a live listener, so the list works offline from the local
/// cache and updates as edits sync. Writes return once the server has them;
/// offline they wait, queued in the cache, and the list shows them meanwhile.
@Observable
final class PracticeJournal {
    /// Newest first.
    private(set) var practiceNotes: [PracticeNote] = []
    /// True once the first list has arrived (from the server or the cache).
    private(set) var hasLoaded = false
    private(set) var loadError: String?
    /// A save or delete started from the editor that failed, for the list to
    /// show. Cleared with `dismissWriteFailure()`.
    private(set) var writeFailure: String?

    var days: [PracticeNoteDay] { PracticeNoteDay.group(practiceNotes) }

    let userID: String

    @ObservationIgnored private let collection: CollectionReference
    @ObservationIgnored private var listener: ListenerRegistration?
    /// The last saved title and body of every Practice Note this journal knows
    /// is stored, so unchanged saves are skipped and blank new ones discarded.
    @ObservationIgnored private var savedContent: [PracticeNote.ID: SavedContent] = [:]

    private struct SavedContent: Equatable {
        let title: String
        let body: String
    }

    /// Firestore field names for a Practice Note document.
    private enum Field: String {
        case userID = "userId", title, body, createdAt, updatedAt
    }

    init(userID: String) {
        self.userID = userID
        self.collection = Firestore.firestore().collection("practiceNotes")
    }

    /// Starts the live list; returns once the first list has arrived.
    func startListening() async {
        guard listener == nil else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var firstResult: CheckedContinuation<Void, Never>? = continuation
            listener = collection
                .whereField(Field.userID.rawValue, isEqualTo: userID)
                .addSnapshotListener { [weak self] snapshot, error in
                    MainActor.assumeIsolated {
                        self?.receive(snapshot, error)
                        firstResult?.resume()
                        firstResult = nil
                    }
                }
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    /// A new, unsaved Practice Note created now.
    func newPracticeNote() -> PracticeNote {
        let now = Date()
        return PracticeNote(id: collection.document().documentID, userID: userID,
                            title: "", body: "", createdAt: now, updatedAt: now)
    }

    /// Whether this Practice Note is stored (or queued to be, while offline).
    func isSaved(_ practiceNote: PracticeNote) -> Bool {
        savedContent[practiceNote.id] != nil
    }

    /// Saves a Practice Note's title and body, bumping its updatedAt.
    ///
    /// - A new Practice Note that's still blank is discarded, never written.
    /// - A save with nothing changed since the last one does nothing.
    func save(_ practiceNote: PracticeNote) async throws {
        let content = SavedContent(title: practiceNote.title, body: practiceNote.body)
        let previous = savedContent[practiceNote.id]
        if previous == nil && practiceNote.isBlank { return }
        if previous == content { return }

        // Recorded before the write so a second save while offline (the write
        // still pending) is seen as an update, not a new Practice Note.
        savedContent[practiceNote.id] = content
        do {
            try await collection.document(practiceNote.id).setData([
                Field.userID.rawValue: userID,
                Field.title.rawValue: practiceNote.title,
                Field.body.rawValue: practiceNote.body,
                Field.createdAt.rawValue: Timestamp(date: practiceNote.createdAt),
                Field.updatedAt.rawValue: Timestamp(date: Date()),
            ])
        } catch {
            savedContent[practiceNote.id] = previous
            throw error
        }
    }

    /// Deletes a Practice Note. (Its Recordings and their audio files are
    /// deleted with it once Recordings exist, in ticket 11.)
    func delete(_ practiceNote: PracticeNote) async throws {
        try await collection.document(practiceNote.id).delete()
        savedContent[practiceNote.id] = nil
    }

    /// Saves without waiting (the editor is closing); a failure is reported
    /// through `writeFailure`.
    func saveInBackground(_ practiceNote: PracticeNote) {
        Task { await reportingFailure("Your changes to \(practiceNote.listTitle()) couldn't be saved") {
            try await save(practiceNote)
        } }
    }

    /// Deletes without waiting; a failure is reported through `writeFailure`.
    func deleteInBackground(_ practiceNote: PracticeNote) {
        Task { await reportingFailure("\(practiceNote.listTitle()) couldn't be deleted") {
            try await delete(practiceNote)
        } }
    }

    func dismissWriteFailure() {
        writeFailure = nil
    }

    private func reportingFailure(_ summary: String, _ write: () async throws -> Void) async {
        do {
            try await write()
        } catch {
            writeFailure = "\(summary): \(error.localizedDescription)"
        }
    }

    private func receive(_ snapshot: QuerySnapshot?, _ error: Error?) {
        hasLoaded = true
        guard let snapshot else {
            loadError = error?.localizedDescription
            return
        }
        loadError = nil
        practiceNotes = snapshot.documents
            .compactMap(Self.practiceNote(from:))
            .sorted(by: PracticeNote.newestFirst)
        for practiceNote in practiceNotes where savedContent[practiceNote.id] == nil {
            savedContent[practiceNote.id] = SavedContent(title: practiceNote.title, body: practiceNote.body)
        }
    }

    private static func practiceNote(from document: QueryDocumentSnapshot) -> PracticeNote? {
        let data = document.data(with: .estimate)
        func value<T>(_ field: Field) -> T? { data[field.rawValue] as? T }
        guard
            let userID: String = value(.userID),
            let createdAt = (value(.createdAt) as Timestamp?)?.dateValue()
        else { return nil }
        return PracticeNote(
            id: document.documentID,
            userID: userID,
            title: value(.title) ?? "",
            body: value(.body) ?? "",
            createdAt: createdAt,
            updatedAt: (value(.updatedAt) as Timestamp?)?.dateValue() ?? createdAt
        )
    }
}
