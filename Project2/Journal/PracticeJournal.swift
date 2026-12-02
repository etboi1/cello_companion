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

    init(userID: String, firestore: Firestore = .firestore()) {
        self.userID = userID
        self.collection = firestore.collection("practiceNotes")
    }

    /// Starts the live list; returns once the first list has arrived.
    func startListening() async {
        guard listener == nil else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var firstResult: CheckedContinuation<Void, Never>? = continuation
            listener = collection
                .whereField("userId", isEqualTo: userID)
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

    /// Saves a Practice Note's title and body, bumping its updatedAt.
    ///
    /// - A new Practice Note that's still blank is discarded, never written.
    /// - A save with nothing changed since the last one does nothing.
    func save(_ note: PracticeNote) async throws {
        let content = SavedContent(title: note.title, body: note.body)
        let previous = savedContent[note.id]
        if previous == nil && note.isBlank { return }
        if previous == content { return }

        // Recorded before the write so a second save while offline (the write
        // still pending) is seen as an update, not a new Practice Note.
        savedContent[note.id] = content
        do {
            try await collection.document(note.id).setData([
                "userId": userID,
                "title": note.title,
                "body": note.body,
                "createdAt": Timestamp(date: note.createdAt),
                "updatedAt": Timestamp(date: Date()),
            ])
        } catch {
            savedContent[note.id] = previous
            throw error
        }
    }

    /// Deletes a Practice Note. (Its Recordings and their audio files are
    /// deleted with it once Recordings exist, in ticket 11.)
    func delete(_ note: PracticeNote) async throws {
        try await collection.document(note.id).delete()
        savedContent[note.id] = nil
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
            .sorted { $0.createdAt > $1.createdAt }
        for note in practiceNotes where savedContent[note.id] == nil {
            savedContent[note.id] = SavedContent(title: note.title, body: note.body)
        }
    }

    private static func practiceNote(from document: QueryDocumentSnapshot) -> PracticeNote? {
        let data = document.data(with: .estimate)
        guard
            let userID = data["userId"] as? String,
            let createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
        else { return nil }
        return PracticeNote(
            id: document.documentID,
            userID: userID,
            title: data["title"] as? String ?? "",
            body: data["body"] as? String ?? "",
            createdAt: createdAt,
            updatedAt: (data["updatedAt"] as? Timestamp)?.dateValue() ?? createdAt
        )
    }
}
