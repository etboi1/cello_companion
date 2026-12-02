import Foundation
import Observation
import FirebaseFirestore
import FirebaseStorage

/// The single interface for a user's Practice Notes and Recordings, backed by
/// Firestore (documents) and Cloud Storage (Recording audio).
///
/// Reads come from live listeners, so the list works offline from the local
/// cache and updates as edits sync. Practice Note writes return once the
/// server has them; offline they wait, queued in the cache, and the list shows
/// them meanwhile. Saving a Recording needs a connection, because its audio
/// must upload.
@Observable
final class PracticeJournal {
    enum SaveError: Error, Equatable, LocalizedError {
        case offline

        var errorDescription: String? {
            switch self {
            case .offline: "Saving a recording needs an internet connection."
            }
        }
    }

    /// Newest first.
    private(set) var practiceNotes: [PracticeNote] = []
    /// All the user's Recordings; see `recordings(for:)`.
    private(set) var recordings: [Recording] = []
    /// True once the first list has arrived (from the server or the cache).
    private(set) var hasLoaded = false
    private(set) var loadError: String?
    /// A save or delete started from the editor that failed, for the list to
    /// show. Cleared with `dismissWriteFailure()`.
    private(set) var writeFailure: String?

    var days: [PracticeNoteDay] { PracticeNoteDay.group(practiceNotes) }

    let userID: String
    /// Whether a Recording can be saved right now.
    var isOnline: Bool { connectivity.isOnline }

    @ObservationIgnored private let collection: CollectionReference
    @ObservationIgnored private let recordingsCollection: CollectionReference
    @ObservationIgnored private let connectivity: Connectivity
    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var recordingsListener: ListenerRegistration?
    /// The last saved title and body of every Practice Note this journal knows
    /// is stored, so unchanged saves are skipped and blank new ones discarded.
    @ObservationIgnored private var savedContent: [PracticeNote.ID: SavedContent] = [:]

    private struct SavedContent: Equatable {
        let title: String
        let body: String
    }

    /// Firestore field names for a Practice Note document (title, userId and
    /// createdAt are shared with Recordings).
    private enum Field: String {
        case userID = "userId", title, body, createdAt, updatedAt
    }

    /// Firestore field names only a Recording document has.
    private enum RecordingField: String {
        case practiceNoteID = "practiceNoteId", fileName, durationSeconds
    }

    init(userID: String, connectivity: Connectivity = NetworkMonitor.shared) {
        self.userID = userID
        self.connectivity = connectivity
        collection = Firestore.firestore().collection("practiceNotes")
        recordingsCollection = Firestore.firestore().collection("recordings")
    }

    /// Starts the live lists; returns once the first of each has arrived.
    func startListening() async {
        guard listener == nil else { return }
        listener = await listen(to: collection) { [weak self] in self?.receive($0, $1) }
        recordingsListener = await listen(to: recordingsCollection) { [weak self] in self?.receiveRecordings($0, $1) }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        recordingsListener?.remove()
        recordingsListener = nil
    }

    /// Listens to this user's documents in `collection`, returning once the
    /// first result has been handled.
    private func listen(to collection: CollectionReference,
                        _ handle: @escaping (QuerySnapshot?, Error?) -> Void) async -> ListenerRegistration {
        var registration: ListenerRegistration?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var firstResult: CheckedContinuation<Void, Never>? = continuation
            registration = collection
                .whereField(Field.userID.rawValue, isEqualTo: userID)
                .addSnapshotListener { snapshot, error in
                    MainActor.assumeIsolated {
                        handle(snapshot, error)
                        firstResult?.resume()
                        firstResult = nil
                    }
                }
        }
        return registration!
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

        try await write(practiceNote)
    }

    /// Writes a Practice Note whatever its content, bumping its updatedAt.
    private func write(_ practiceNote: PracticeNote) async throws {
        let previous = savedContent[practiceNote.id]
        // Recorded before the write so a second save while offline (the write
        // still pending) is seen as an update, not a new Practice Note.
        savedContent[practiceNote.id] = SavedContent(title: practiceNote.title, body: practiceNote.body)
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

    /// Deletes a Practice Note with all its Recordings and their audio.
    func delete(_ practiceNote: PracticeNote) async throws {
        for recording in recordings(for: practiceNote) {
            try await delete(recording)
        }
        try await collection.document(practiceNote.id).delete()
        savedContent[practiceNote.id] = nil
    }

    // MARK: Recordings

    /// A Practice Note's Recordings, oldest first.
    func recordings(for practiceNote: PracticeNote) -> [Recording] {
        recordings.filter { $0.practiceNoteID == practiceNote.id }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Saves a Take as a Recording on `practiceNote`: uploads its audio, then
    /// writes the Recording with the next automatic title. All or nothing: if
    /// the document can't be written, the uploaded audio is removed again.
    /// A new Practice Note is saved first, even if it's still blank, because
    /// every Recording belongs to one.
    func saveTake(_ take: RecordedTake, to practiceNote: PracticeNote) async throws -> Recording {
        guard connectivity.isOnline else { throw SaveError.offline }
        if !isSaved(practiceNote) {
            try await write(practiceNote)
        }

        let document = recordingsCollection.document()
        let recording = Recording(
            id: document.documentID, userID: userID, practiceNoteID: practiceNote.id,
            title: Recording.automaticTitle(nextRecordingNumber(for: practiceNote)),
            fileName: "\(document.documentID).m4a", durationSeconds: take.duration, createdAt: Date())

        let audio = audioReference(for: recording)
        let metadata = StorageMetadata()
        metadata.contentType = "audio/mp4"
        _ = try await audio.putFileAsync(from: take.file, metadata: metadata)
        do {
            try await document.setData([
                Field.userID.rawValue: userID,
                RecordingField.practiceNoteID.rawValue: recording.practiceNoteID,
                Field.title.rawValue: recording.title,
                RecordingField.fileName.rawValue: recording.fileName,
                RecordingField.durationSeconds.rawValue: recording.durationSeconds,
                Field.createdAt.rawValue: Timestamp(date: recording.createdAt),
            ])
        } catch {
            try? await audio.delete()
            throw error
        }
        return recording
    }

    func rename(_ recording: Recording, to title: String) async throws {
        try await recordingsCollection.document(recording.id).updateData([Field.title.rawValue: title])
    }

    /// Deletes a Recording's audio, then its document.
    func delete(_ recording: Recording) async throws {
        do {
            try await audioReference(for: recording).delete()
        } catch let error as NSError where error.domain == StorageErrorDomain
                    && StorageErrorCode(rawValue: error.code) == .objectNotFound {
            // Already gone; carry on and remove the document.
        }
        try await recordingsCollection.document(recording.id).delete()
        try? FileManager.default.removeItem(at: cachedAudioURL(for: recording))
    }

    /// A local copy of a Recording's audio to play, downloaded once and kept
    /// in the cache.
    func audioFile(for recording: Recording, useCache: Bool = true) async throws -> URL {
        let local = cachedAudioURL(for: recording)
        if useCache, FileManager.default.fileExists(atPath: local.path) { return local }
        _ = try await audioReference(for: recording).writeAsync(toFile: local)
        return local
    }

    func renameInBackground(_ recording: Recording, to title: String) {
        Task { await reportingFailure("\(recording.title) couldn't be renamed") {
            try await rename(recording, to: title)
        } }
    }

    func deleteInBackground(_ recording: Recording) {
        Task { await reportingFailure("\(recording.title) couldn't be deleted") {
            try await delete(recording)
        } }
    }

    /// One more than the highest number used on this Practice Note, so
    /// deleting a Recording never makes a number repeat.
    private func nextRecordingNumber(for practiceNote: PracticeNote) -> Int {
        let existing = recordings(for: practiceNote)
        let highest = existing.compactMap(\.automaticNumber).max() ?? 0
        return max(highest, existing.count) + 1
    }

    private func audioReference(for recording: Recording) -> StorageReference {
        Storage.storage().reference(withPath: "users/\(recording.userID)/recordings/\(recording.fileName)")
    }

    private func cachedAudioURL(for recording: Recording) -> URL {
        FileManager.default.temporaryDirectory.appending(path: "recording-\(recording.fileName)")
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

    private func receiveRecordings(_ snapshot: QuerySnapshot?, _ error: Error?) {
        guard let snapshot else { return }
        recordings = snapshot.documents.compactMap(Self.recording(from:))
    }

    private nonisolated static func recording(from document: QueryDocumentSnapshot) -> Recording? {
        let data = document.data(with: .estimate)
        guard
            let userID = data[Field.userID.rawValue] as? String,
            let practiceNoteID = data[RecordingField.practiceNoteID.rawValue] as? String,
            let fileName = data[RecordingField.fileName.rawValue] as? String,
            let createdAt = (data[Field.createdAt.rawValue] as? Timestamp)?.dateValue()
        else { return nil }
        return Recording(
            id: document.documentID, userID: userID, practiceNoteID: practiceNoteID,
            title: data[Field.title.rawValue] as? String ?? "",
            fileName: fileName,
            durationSeconds: data[RecordingField.durationSeconds.rawValue] as? Double ?? 0,
            createdAt: createdAt)
    }

    private nonisolated static func practiceNote(from document: QueryDocumentSnapshot) -> PracticeNote? {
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
