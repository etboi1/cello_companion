import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import Testing
@testable import Project2

/// The same account on two devices. Each device has its own Firebase app, so
/// its own login and its own offline cache, like two real devices.
@MainActor
@Suite(.serialized, .enabled(if: FirebaseEmulator.isRunning, "Start the Firebase emulators first: npm run emulators"))
struct TwoDeviceTests {
    let email = FirebaseEmulator.uniqueEmail()
    let here = AccountService()
    let elsewhere: AccountService
    let elsewhereFirestore: Firestore

    init() throws {
        try here.logOut()
        let app = Self.secondDevice()
        elsewhereFirestore = Firestore.firestore(app: app)
        elsewhere = AccountService(auth: Auth.auth(app: app), firestore: elsewhereFirestore)
        try elsewhere.logOut()
    }

    private static func secondDevice() -> FirebaseApp {
        if let app = FirebaseApp.app(name: "second-device") { return app }
        FirebaseApp.configure(name: "second-device", options: FirebaseApp.app()!.options)
        let app = FirebaseApp.app(name: "second-device")!
        Auth.auth(app: app).useEmulator(withHost: FirebaseEmulatorConfig.host, port: FirebaseEmulatorConfig.authPort)
        let settings = Firestore.firestore(app: app).settings
        settings.host = "\(FirebaseEmulatorConfig.host):\(FirebaseEmulatorConfig.firestorePort)"
        settings.isSSLEnabled = false
        Firestore.firestore(app: app).settings = settings
        return app
    }

    /// Logs the same new account in on both devices.
    private func logInOnBoth() async throws -> String {
        try await here.signUp(email: email, password: "cello-pass", displayName: "Cellist")
        try await elsewhere.logIn(email: email, password: "cello-pass")
        return try #require(here.currentAccount).uid
    }

    /// Both devices' journals, with one Practice Note showing on each.
    private func sharedPracticeNote(uid: String) async throws -> (here: PracticeJournal, elsewhere: PracticeJournal, PracticeNote) {
        let journalHere = PracticeJournal(userID: uid)
        let journalElsewhere = PracticeJournal(userID: uid, firestore: elsewhereFirestore)
        await journalHere.startListening()
        await journalElsewhere.startListening()
        var practiceNote = journalHere.newPracticeNote()
        practiceNote.title = "Bach"
        try await journalHere.save(practiceNote)
        try await eventually { journalElsewhere.practiceNotes.count == 1 }
        return (journalHere, journalElsewhere, try #require(journalElsewhere.practiceNotes.first))
    }

    @Test func deletingTheAccountLogsTheOtherDeviceOut() async throws {
        let uid = try await logInOnBoth()
        #expect(elsewhere.currentAccount?.uid == uid)
        let journal = PracticeJournal(userID: uid)

        try await here.deleteAccount(password: "cello-pass") { try await journal.deleteEverything() }

        #expect(here.currentAccount == nil)
        try await eventually { elsewhere.currentAccount == nil }
    }

    /// The other device was closed when the account was deleted.
    @Test func returningToTheAppLogsOutOfADeletedAccount() async throws {
        let uid = try await logInOnBoth()
        try await elsewhereFirestore.disableNetwork()
        let journal = PracticeJournal(userID: uid)
        try await here.deleteAccount(password: "cello-pass") { try await journal.deleteEverything() }
        #expect(elsewhere.currentAccount?.uid == uid)

        await elsewhere.appBecameActive()

        #expect(elsewhere.currentAccount == nil)
        try await elsewhereFirestore.enableNetwork()
    }

    @Test func returningToTheAppKeepsALiveAccountLoggedIn() async throws {
        let uid = try await logInOnBoth()
        await elsewhere.appBecameActive()
        #expect(elsewhere.currentAccount?.uid == uid)
    }

    @Test func aPracticeNoteOpenElsewhereIsReportedDeletedAndItsEditsDoNotBringItBack() async throws {
        let uid = try await logInOnBoth()
        let (journalHere, journalElsewhere, open) = try await sharedPracticeNote(uid: uid)
        defer { journalHere.stopListening(); journalElsewhere.stopListening() }
        #expect(!journalElsewhere.wasDeleted(open))

        try await journalHere.delete(open)
        try await eventually { journalElsewhere.wasDeleted(open) }

        var edited = open
        edited.body = "Typed on the other device"
        try await journalElsewhere.save(edited)
        #expect(try await FirebaseEmulator.documents(in: "practiceNotes", ownedBy: uid) == 0)
    }

    /// The other device was offline, so it couldn't know about the delete.
    @Test func anOfflineEditDoesNotBringBackAPracticeNoteDeletedMeanwhile() async throws {
        let uid = try await logInOnBoth()
        let (journalHere, journalElsewhere, open) = try await sharedPracticeNote(uid: uid)
        defer { journalHere.stopListening(); journalElsewhere.stopListening() }
        try await elsewhereFirestore.disableNetwork()
        var edited = open
        edited.body = "Typed offline"
        journalElsewhere.saveInBackground(edited)
        try await eventually { journalElsewhere.practiceNotes.first?.body == "Typed offline" }

        try await journalHere.delete(open)
        try await elsewhereFirestore.enableNetwork()
        try await eventually { journalElsewhere.practiceNotes.isEmpty }

        #expect(try await FirebaseEmulator.documents(in: "practiceNotes", ownedBy: uid) == 0)
        #expect(journalElsewhere.writeFailure == nil)
    }
}
