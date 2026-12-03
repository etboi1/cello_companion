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
    /// Recording audio lives in Cloud Storage, so these need a connection.
    enum OfflineError: Error, Equatable, LocalizedError {
        case cannotSaveRecording
        case cannotTrimRecording
        case cannotDeleteRecordings
        case cannotDeleteAccount

        var errorDescription: String? {
            switch self {
            case .cannotSaveRecording: "Saving needs an internet connection."
            case .cannotTrimRecording: "Trimming needs an internet connection."
            case .cannotDeleteRecordings: "Deleting a Practice Note with recordings needs an internet connection."
            case .cannotDeleteAccount: "Deleting your account needs an internet connection."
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

    /// Practice Notes deleted since they were listed, here or on another device.
    private var deletedIDs: Set<PracticeNote.ID> = []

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
        /// How many Recordings a Practice Note has ever had, for numbering.
        case recordingsCreated
    }

    /// Firestore field names only a Recording document has.
    private enum RecordingField: String {
        case practiceNoteID = "practiceNoteId", fileName, durationSeconds
    }

    init(userID: String, connectivity: Connectivity = NetworkMonitor.shared, firestore: Firestore = .firestore()) {
        self.userID = userID
        self.connectivity = connectivity
        collection = firestore.collection("practiceNotes")
        recordingsCollection = firestore.collection("recordings")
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

    /// Whether this Practice Note was deleted, here or on another device.
    func wasDeleted(_ practiceNote: PracticeNote) -> Bool {
        deletedIDs.contains(practiceNote.id)
    }

    /// Saves a Practice Note's title and body, bumping its updatedAt.
    ///
    /// - A new Practice Note that's still blank is discarded, never written.
    /// - A save with nothing changed since the last one does nothing.
    /// - A deleted Practice Note stays deleted.
    func save(_ practiceNote: PracticeNote) async throws {
        if wasDeleted(practiceNote) { return }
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
        let document = collection.document(practiceNote.id)
        do {
            if previous == nil {
                try await document.setData(practiceNoteFields(practiceNote), merge: true)
            } else {
                // Only changes one that still exists, so an edit can't bring
                // back a Practice Note deleted on another device.
                try await document.updateData(practiceNoteFields(practiceNote))
            }
        } catch {
            if previous != nil, let current = try? await document.getDocument(source: .server), !current.exists {
                markDeleted(practiceNote.id)
                return
            }
            savedContent[practiceNote.id] = previous
            deletedIDs.remove(practiceNote.id)
            throw error
        }
    }

    /// Deletes a Practice Note with all its Recordings and their audio.
    ///
    /// Online, the server says which Recordings belong to it (including any
    /// this device hasn't loaded). Offline, a Practice Note with Recordings
    /// can't be deleted, because their audio can't be.
    func delete(_ practiceNote: PracticeNote) async throws {
        let toDelete: [Recording]
        if connectivity.isOnline {
            toDelete = try await recordingsCollection
                .whereField(Field.userID.rawValue, isEqualTo: userID)
                .whereField(RecordingField.practiceNoteID.rawValue, isEqualTo: practiceNote.id)
                .getDocuments(source: .server)
                .documents.compactMap(Self.recording(from:))
        } else {
            guard recordings(for: practiceNote).isEmpty else { throw OfflineError.cannotDeleteRecordings }
            toDelete = []
        }
        for recording in toDelete {
            try await delete(recording)
        }
        try await collection.document(practiceNote.id).delete()
        markDeleted(practiceNote.id)
    }

    private func markDeleted(_ id: PracticeNote.ID) {
        deletedIDs.insert(id)
        savedContent[id] = nil
    }

    private func practiceNoteFields(_ practiceNote: PracticeNote) -> [String: Any] {
        [
            Field.userID.rawValue: userID,
            Field.title.rawValue: practiceNote.title,
            Field.body.rawValue: practiceNote.body,
            Field.createdAt.rawValue: Timestamp(date: practiceNote.createdAt),
            Field.updatedAt.rawValue: Timestamp(date: Date()),
        ]
    }

    /// Deletes all of this user's Recordings (audio, then documents) and
    /// Practice Notes, as the server has them. Used when deleting the
    /// account; needs a connection, because the audio must be deleted too.
    func deleteEverything() async throws {
        guard connectivity.isOnline else { throw OfflineError.cannotDeleteAccount }
        let allRecordings = try await recordingsCollection
            .whereField(Field.userID.rawValue, isEqualTo: userID)
            .getDocuments(source: .server)
            .documents.compactMap(Self.recording(from:))
        for recording in allRecordings {
            try await delete(recording)
        }
        let allPracticeNotes = try await collection
            .whereField(Field.userID.rawValue, isEqualTo: userID)
            .getDocuments(source: .server)
            .documents
        for document in allPracticeNotes {
            try await document.reference.delete()
        }
        savedContent.removeAll()
    }

    // MARK: Recordings

    /// A Practice Note's Recordings, oldest first.
    func recordings(for practiceNote: PracticeNote) -> [Recording] {
        recordings.filter { $0.practiceNoteID == practiceNote.id }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Saves a Take as a Recording on `practiceNote`, all or nothing:
    ///
    /// 1. Uploads the audio.
    /// 2. In one transaction: takes the next number from the Practice Note's
    ///    counter (so numbers never repeat), creates the Practice Note if it's
    ///    new (even if blank, since every Recording belongs to one), and writes
    ///    the Recording.
    ///
    /// If the transaction fails, the uploaded audio is removed again, so
    /// nothing is left half-saved.
    func saveTake(_ take: RecordedTake, to practiceNote: PracticeNote) async throws -> Recording {
        guard connectivity.isOnline else { throw OfflineError.cannotSaveRecording }

        let document = recordingsCollection.document()
        let fileName = "\(document.documentID).m4a"
        let createdAt = Date()
        let audio = audioReference(userID: userID, fileName: fileName)
        let metadata = StorageMetadata()
        metadata.contentType = "audio/mp4"
        _ = try await audio.putFileAsync(from: take.file, metadata: metadata)

        let number: Int
        do {
            number = try await writeRecording(document, fileName: fileName, duration: take.duration,
                                               createdAt: createdAt, to: practiceNote)
        } catch {
            try? await audio.delete()
            throw error
        }
        if savedContent[practiceNote.id] == nil {
            savedContent[practiceNote.id] = SavedContent(title: practiceNote.title, body: practiceNote.body)
        }
        return Recording(id: document.documentID, userID: userID, practiceNoteID: practiceNote.id,
                         title: Recording.automaticTitle(number), fileName: fileName,
                         durationSeconds: take.duration, createdAt: createdAt)
    }

    /// The transaction behind `saveTake`; returns the Recording's number.
    private func writeRecording(_ document: DocumentReference, fileName: String, duration: TimeInterval,
                                createdAt: Date, to practiceNote: PracticeNote) async throws -> Int {
        let practiceNoteRef = collection.document(practiceNote.id)
        // Practice Notes saved before the counter existed carry on from their
        // Recordings' numbers.
        let numbersUsedSoFar = {
            let existing = recordings(for: practiceNote)
            return max(existing.compactMap(\.automaticNumber).max() ?? 0, existing.count)
        }()
        let newPracticeNote = practiceNoteFields(practiceNote)
        var recordingFields: [String: Any] = [
            Field.userID.rawValue: userID,
            RecordingField.practiceNoteID.rawValue: practiceNote.id,
            RecordingField.fileName.rawValue: fileName,
            RecordingField.durationSeconds.rawValue: duration,
            Field.createdAt.rawValue: Timestamp(date: createdAt),
        ]
        let counter = Field.recordingsCreated.rawValue

        let result = try await collection.firestore.runTransaction { transaction, errorPointer -> Any? in
            let snapshot: DocumentSnapshot
            do {
                snapshot = try transaction.getDocument(practiceNoteRef)
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
            let number = (snapshot.data()?[counter] as? Int ?? numbersUsedSoFar) + 1
            if snapshot.exists {
                transaction.updateData([counter: number], forDocument: practiceNoteRef)
            } else {
                transaction.setData(newPracticeNote.merging([counter: number]) { $1 }, forDocument: practiceNoteRef)
            }
            recordingFields[Field.title.rawValue] = Recording.automaticTitle(number)
            transaction.setData(recordingFields, forDocument: document)
            return number
        }
        guard let number = result as? Int else { throw OfflineError.cannotSaveRecording }
        return number
    }

    /// Trims a saved Recording to `range` (seconds). The trimmed audio is
    /// uploaded under a new name, then one update points the Recording at it
    /// with its new duration, then the old file is deleted. So the stored
    /// audio and duration always match: if the update fails, only the new
    /// file is removed and the Recording is as it was.
    func trim(_ recording: Recording, to range: ClosedRange<TimeInterval>) async throws -> Recording {
        guard connectivity.isOnline else { throw OfflineError.cannotTrimRecording }

        let trimmedTake = try await AudioTrimmer.trim(try await audioFile(for: recording), to: range)
        var trimmed = recording
        trimmed.fileName = "\(recording.id)-\(UUID().uuidString.prefix(8).lowercased()).m4a"
        trimmed.durationSeconds = trimmedTake.duration

        let newAudio = audioReference(for: trimmed)
        let metadata = StorageMetadata()
        metadata.contentType = "audio/mp4"
        _ = try await newAudio.putFileAsync(from: trimmedTake.file, metadata: metadata)
        do {
            try await recordingsCollection.document(recording.id).updateData([
                RecordingField.fileName.rawValue: trimmed.fileName,
                RecordingField.durationSeconds.rawValue: trimmed.durationSeconds,
            ])
        } catch {
            try? await newAudio.delete()
            throw error
        }
        // The old file is no longer referenced; if this fails it's only an
        // unused file left in Storage.
        try? await audioReference(for: recording).delete()

        // Keep the local copy in step so playback plays the trimmed audio.
        try? FileManager.default.removeItem(at: cachedAudioURL(for: recording))
        try? FileManager.default.moveItem(at: trimmedTake.file, to: cachedAudioURL(for: trimmed))
        return trimmed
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
    func audioFile(for recording: Recording) async throws -> URL {
        let local = cachedAudioURL(for: recording)
        if FileManager.default.fileExists(atPath: local.path) { return local }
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

    /// Where a Recording's audio lives in Storage.
    static func storagePath(for recording: Recording) -> String {
        storagePath(userID: recording.userID, fileName: recording.fileName)
    }

    private static func storagePath(userID: String, fileName: String) -> String {
        "users/\(userID)/recordings/\(fileName)"
    }

    private func audioReference(for recording: Recording) -> StorageReference {
        audioReference(userID: recording.userID, fileName: recording.fileName)
    }

    private func audioReference(userID: String, fileName: String) -> StorageReference {
        Storage.storage().reference(withPath: Self.storagePath(userID: userID, fileName: fileName))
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
        let listedBefore = practiceNotes.map(\.id)
        practiceNotes = snapshot.documents
            .compactMap(Self.practiceNote(from:))
            .sorted(by: PracticeNote.newestFirst)
        let listedNow = Set(practiceNotes.map(\.id))
        for id in listedBefore where !listedNow.contains(id) { markDeleted(id) }
        deletedIDs.subtract(listedNow)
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
