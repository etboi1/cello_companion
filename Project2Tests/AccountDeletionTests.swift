import Foundation
import Testing
@testable import Project2

/// Deleting an account, against the Firebase emulators. What's left behind
/// is checked directly in the emulators (with admin access), not through the
/// app.
@MainActor
@Suite(.serialized, .enabled(if: FirebaseEmulator.isRunning, "Start the Firebase emulators first: npm run emulators"))
struct AccountDeletionTests {
    let accounts = AccountService()
    let connection = FakeConnectivity()

    init() throws {
        try accounts.logOut()
    }

    /// A user with two Practice Notes, one of which has a Recording.
    private func userWithData(email: String) async throws -> (uid: String, journal: PracticeJournal) {
        try await accounts.signUp(email: email, password: "cello-pass", displayName: "Cellist")
        let uid = try #require(accounts.currentAccount).uid
        let journal = PracticeJournal(userID: uid, connectivity: connection)
        await journal.startListening()

        var first = journal.newPracticeNote()
        first.title = "Bach"
        try await journal.save(first)
        var second = journal.newPracticeNote()
        second.title = "Elgar"
        try await journal.save(second)
        _ = try await journal.saveTake(RecordedTake(file: try AudioTrimmerTests.threePitchFile(), duration: 3), to: first)
        return (uid, journal)
    }

    private func deleteAccount(password: String, journal: PracticeJournal) async throws {
        try await accounts.deleteAccount(password: password) { try await journal.deleteEverything() }
    }

    @Test func deletingAnAccountRemovesTheAccountAndAllItsData() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        let (uid, journal) = try await userWithData(email: email)
        #expect(try await FirebaseEmulator.documents(in: "practiceNotes", ownedBy: uid) == 2)
        #expect(try await FirebaseEmulator.storedFiles(ownedBy: uid) == 1)

        try await deleteAccount(password: "cello-pass", journal: journal)
        journal.stopListening()

        #expect(accounts.currentAccount == nil)
        #expect(try await FirebaseEmulator.documents(in: "practiceNotes", ownedBy: uid) == 0)
        #expect(try await FirebaseEmulator.documents(in: "recordings", ownedBy: uid) == 0)
        #expect(try await FirebaseEmulator.storedFiles(ownedBy: uid) == 0)
        #expect(try await !FirebaseEmulator.profileExists(uid))

        await #expect(throws: AccountError.invalidCredentials) {
            try await accounts.logIn(email: email, password: "cello-pass")
        }
        // The email is free to sign up again, as a new, empty account.
        try await accounts.signUp(email: email, password: "new-pass", displayName: "Again")
        #expect(accounts.currentAccount?.uid != uid)
    }

    @Test func aWrongPasswordDeletesNothing() async throws {
        let (uid, journal) = try await userWithData(email: FirebaseEmulator.uniqueEmail())
        defer { journal.stopListening() }

        await #expect(throws: AccountError.invalidCredentials) {
            try await deleteAccount(password: "wrong-pass", journal: journal)
        }

        #expect(accounts.currentAccount?.uid == uid)
        #expect(try await FirebaseEmulator.documents(in: "practiceNotes", ownedBy: uid) == 2)
        #expect(try await FirebaseEmulator.documents(in: "recordings", ownedBy: uid) == 1)
        #expect(try await FirebaseEmulator.storedFiles(ownedBy: uid) == 1)
        #expect(try await FirebaseEmulator.profileExists(uid))
    }

    @Test func deletingAnAccountOfflineIsRefusedAndDeletesNothing() async throws {
        let (uid, journal) = try await userWithData(email: FirebaseEmulator.uniqueEmail())
        defer { journal.stopListening() }
        connection.isOnline = false

        await #expect(throws: PracticeJournal.OfflineError.cannotDeleteAccount) {
            try await deleteAccount(password: "cello-pass", journal: journal)
        }

        #expect(accounts.currentAccount?.uid == uid)
        #expect(try await FirebaseEmulator.documents(in: "practiceNotes", ownedBy: uid) == 2)
        #expect(try await FirebaseEmulator.storedFiles(ownedBy: uid) == 1)
        #expect(try await FirebaseEmulator.profileExists(uid))
    }
}

extension FirebaseEmulator {
    private static func adminGet(_ url: URL) async throws -> (Data, Int) {
        var request = URLRequest(url: url)
        request.setValue("Bearer owner", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    private static var firestoreBase: String {
        "http://\(FirebaseEmulatorConfig.host):\(FirebaseEmulatorConfig.firestorePort)/v1/projects/\(FirebaseEmulatorConfig.projectID)/databases/(default)/documents"
    }

    /// How many documents in `collection` belong to `uid`.
    static func documents(in collection: String, ownedBy uid: String) async throws -> Int {
        struct Page: Decodable {
            struct Document: Decodable {
                struct Fields: Decodable {
                    struct Text: Decodable { let stringValue: String? }
                    let userId: Text?
                }
                let fields: Fields?
            }
            let documents: [Document]?
        }
        let (data, _) = try await adminGet(URL(string: "\(firestoreBase)/\(collection)?pageSize=1000")!)
        let page = try JSONDecoder().decode(Page.self, from: data)
        return (page.documents ?? []).filter { $0.fields?.userId?.stringValue == uid }.count
    }

    static func profileExists(_ uid: String) async throws -> Bool {
        try await adminGet(URL(string: "\(firestoreBase)/users/\(uid)")!).1 == 200
    }

    /// How many audio files are stored under the user's folder.
    static func storedFiles(ownedBy uid: String) async throws -> Int {
        struct Listing: Decodable { let items: [[String: String]]? }
        let bucket = "\(FirebaseEmulatorConfig.projectID).appspot.com"
        let prefix = "users/\(uid)/".addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
        let url = URL(string: "http://\(FirebaseEmulatorConfig.host):\(FirebaseEmulatorConfig.storagePort)/v0/b/\(bucket)/o?prefix=\(prefix)")!
        let (data, _) = try await adminGet(url)
        return (try JSONDecoder().decode(Listing.self, from: data).items ?? []).count
    }
}
