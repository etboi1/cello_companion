import Foundation
import Testing
import FirebaseAuth
@testable import Project2

struct AccountErrorTests {
    private let networkError = NSError(domain: AuthErrorDomain, code: AuthErrorCode.networkError.rawValue)

    @Test func aNetworkErrorAgainstTheLiveProjectMeansOffline() {
        #expect(AccountError(networkError, usingEmulator: false) == .offline)
    }

    @Test func aNetworkErrorAgainstTheLocalEmulatorsSaysToStartThem() {
        let error = AccountError(networkError, usingEmulator: true)
        #expect(error == .emulatorNotRunning)
        #expect(error.errorDescription?.contains("npm run emulators") == true)
    }

    @Test func otherErrorsAreTheSameEitherWay() {
        let wrongPassword = NSError(domain: AuthErrorDomain, code: AuthErrorCode.wrongPassword.rawValue)
        #expect(AccountError(wrongPassword, usingEmulator: true) == .invalidCredentials)
        #expect(AccountError(wrongPassword, usingEmulator: false) == .invalidCredentials)
    }
}
