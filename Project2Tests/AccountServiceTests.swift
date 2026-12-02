import Foundation
import Testing
@testable import Project2

/// Runs against the Firebase Local Emulator Suite (`npm run emulators`).
/// The test scheme sets USE_FIREBASE_EMULATOR=1 so the app host points
/// Firebase at it.
@MainActor
@Suite(.serialized, .enabled(if: FirebaseEmulator.isRunning, "Start the Firebase emulators first: npm run emulators"))
struct AccountServiceTests {
    let service = AccountService()

    init() throws {
        try service.logOut()
    }

    @Test func signUpLogsTheUserInAndSavesTheirProfile() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        try await service.signUp(email: email, password: "cello-pass", displayName: "Yo-Yo")

        let account = try #require(service.currentAccount)
        #expect(account.email == email)
        #expect(account.displayName == "Yo-Yo")

        let profile = try #require(try await service.loadProfile())
        #expect(profile.email == email)
        #expect(profile.displayName == "Yo-Yo")
        #expect(abs(profile.createdAt.timeIntervalSinceNow) < 60)
    }

    @Test func aRegisteredUserCanLogBackIn() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        try await service.signUp(email: email, password: "cello-pass", displayName: "Jacqueline")
        try service.logOut()
        #expect(service.currentAccount == nil)

        try await service.logIn(email: email, password: "cello-pass")

        #expect(service.currentAccount?.email == email)
        #expect(service.currentAccount?.displayName == "Jacqueline")
    }

    @Test func wrongPasswordIsReportedAsInvalidCredentials() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        try await service.signUp(email: email, password: "cello-pass", displayName: "Mstislav")
        try service.logOut()

        await #expect(throws: AccountError.invalidCredentials) {
            try await service.logIn(email: email, password: "viola-pass")
        }
        #expect(service.currentAccount == nil)
    }

    @Test func signingUpWithAnEmailInUseIsReported() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        try await service.signUp(email: email, password: "cello-pass", displayName: "Pablo")
        try service.logOut()

        await #expect(throws: AccountError.emailAlreadyInUse) {
            try await service.signUp(email: email, password: "other-pass", displayName: "Pablo 2")
        }
    }

    @Test func aSessionIsRestoredByAFreshServiceUntilLogOut() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        try await service.signUp(email: email, password: "cello-pass", displayName: "Steven")

        // A new service, like the one created on the next launch.
        #expect(AccountService().currentAccount?.email == email)

        try service.logOut()
        #expect(service.currentAccount == nil)
        #expect(AccountService().currentAccount == nil)
    }

    @Test func passwordResetSendsAnEmail() async throws {
        let email = FirebaseEmulator.uniqueEmail()
        try await service.signUp(email: email, password: "cello-pass", displayName: "Alisa")
        try service.logOut()

        try await service.sendPasswordReset(email: email)

        let sent = try await FirebaseEmulator.sentEmails()
        #expect(sent.contains { $0.email == email && $0.requestType == "PASSWORD_RESET" })
    }

    @Test func weakPasswordIsReported() async throws {
        await #expect(throws: AccountError.weakPassword) {
            try await service.signUp(email: FirebaseEmulator.uniqueEmail(), password: "123", displayName: "Short")
        }
    }

    @Test func errorsHaveMessagesForTheUser() {
        #expect(AccountError.invalidCredentials.errorDescription == "That email and password don't match an account.")
        #expect(AccountError.emailAlreadyInUse.errorDescription == "An account with that email already exists. Try logging in.")
    }
}

/// Helpers for talking to the Firebase emulators from tests.
enum FirebaseEmulator {
    private typealias Config = FirebaseEmulatorConfig

    private static var authBaseURL: URL {
        URL(string: "http://\(Config.host):\(Config.authPort)")!
    }

    static var isRunning: Bool {
        (try? Data(contentsOf: authBaseURL)) != nil
    }

    struct SentEmail: Decodable {
        let email: String
        let requestType: String
    }

    /// Emails the Auth emulator has "sent" (it records them instead).
    static func sentEmails() async throws -> [SentEmail] {
        struct Response: Decodable { let oobCodes: [SentEmail] }
        let url = authBaseURL.appending(path: "emulator/v1/projects/\(Config.projectID)/oobCodes")
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(Response.self, from: data).oobCodes
    }

    static func uniqueEmail() -> String {
        "cellist-\(UUID().uuidString.prefix(8).lowercased())@example.com"
    }
}
