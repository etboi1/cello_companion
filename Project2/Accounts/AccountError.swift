import Foundation
import FirebaseAuth

/// Account failures the user can act on, with messages to show them.
nonisolated enum AccountError: LocalizedError, Equatable, Sendable {
    case invalidCredentials
    case emailAlreadyInUse
    case weakPassword
    case invalidEmail
    case offline
    /// Debug builds without the real config use the local emulators; this
    /// means they aren't running.
    case emulatorNotRunning
    case tooManyAttempts
    case signUpIncomplete
    case other(String)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: "That email and password don't match an account."
        case .emailAlreadyInUse: "An account with that email already exists. Try logging in."
        case .weakPassword: "Choose a password with at least 6 characters."
        case .invalidEmail: "That doesn't look like an email address."
        case .offline: "You're offline. Connect to the internet and try again."
        case .emulatorNotRunning: "Can't reach the local Firebase emulators. Start them with \"npm run emulators\" (see README), then try again."
        case .tooManyAttempts: "Too many attempts. Wait a moment and try again."
        case .signUpIncomplete: "We couldn't finish creating your account. Check your connection and try again."
        case .other(let message): message
        }
    }

    /// Translates a Firebase Auth error into one the user can act on.
    /// `usingEmulator` says whether the app is talking to the local
    /// emulators, where a network error means they aren't running.
    init(_ error: Error, usingEmulator: Bool = FirebaseSetup.isUsingEmulator) {
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) else {
            self = .other(nsError.localizedDescription)
            return
        }
        switch code {
        case .wrongPassword, .userNotFound, .invalidCredential, .userDisabled: self = .invalidCredentials
        case .emailAlreadyInUse: self = .emailAlreadyInUse
        case .weakPassword: self = .weakPassword
        case .invalidEmail, .missingEmail: self = .invalidEmail
        case .networkError: self = usingEmulator ? .emulatorNotRunning : .offline
        case .tooManyRequests: self = .tooManyAttempts
        default: self = .other(nsError.localizedDescription)
        }
    }
}
