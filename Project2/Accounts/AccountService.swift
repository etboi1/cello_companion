import Foundation
import Observation
import FirebaseAuth
import FirebaseFirestore

/// The logged-in user, as the app shows them.
nonisolated struct Account: Equatable, Sendable {
    let uid: String
    let email: String
    let displayName: String
}

/// The User profile saved in Firestore when an account is created.
nonisolated struct UserProfile: Equatable, Sendable {
    let email: String
    let displayName: String
    let createdAt: Date
}

/// Sign up, log in, log out, and password reset, on Firebase Auth.
/// Sessions persist between launches (Firebase keeps them in the keychain).
@Observable
final class AccountService {
    private(set) var currentAccount: Account?

    @ObservationIgnored private let auth: Auth
    @ObservationIgnored private let users: CollectionReference

    init(auth: Auth = .auth(), firestore: Firestore = .firestore()) {
        self.auth = auth
        self.users = firestore.collection("users")
        refresh()
    }

    /// Creates the account, sets its display name, and saves the User
    /// profile (id, email, displayName, createdAt).
    ///
    /// All or nothing: if the profile can't be saved, the new account is
    /// deleted again so the user isn't left logged in without one.
    func signUp(email: String, password: String, displayName: String) async throws {
        let user = try await mappingAuthErrors {
            try await auth.createUser(withEmail: email, password: password).user
        }

        do {
            let change = user.createProfileChangeRequest()
            change.displayName = displayName
            try await change.commitChanges()

            try await users.document(user.uid).setData([
                "email": email,
                "displayName": displayName,
                "createdAt": FieldValue.serverTimestamp(),
            ])
        } catch {
            try? await user.delete()
            try? auth.signOut()
            refresh()
            throw AccountError.signUpIncomplete
        }
        refresh()
    }

    func logIn(email: String, password: String) async throws {
        try await mappingAuthErrors {
            try await auth.signIn(withEmail: email, password: password)
        }
        refresh()
    }

    /// Emails a reset link. Firebase doesn't reveal whether the email has an
    /// account, so this succeeds either way.
    func sendPasswordReset(email: String) async throws {
        try await mappingAuthErrors {
            try await auth.sendPasswordReset(withEmail: email)
        }
    }

    func logOut() throws {
        try auth.signOut()
        refresh()
    }

    /// Deletes the account and everything in it, all or nothing as far as
    /// possible:
    ///
    /// 1. Confirms the password (Firebase requires a recent login to delete an
    ///    account); a wrong one stops here, with nothing deleted.
    /// 2. `deletingUserData` deletes the Practice Notes and Recordings.
    /// 3. Deletes the profile, then the account itself, and logs out.
    func deleteAccount(password: String, deletingUserData: () async throws -> Void) async throws {
        guard let user = auth.currentUser, let email = user.email else { return }
        let credential = EmailAuthProvider.credential(withEmail: email, password: password)
        try await mappingAuthErrors { try await user.reauthenticate(with: credential) }

        try await deletingUserData()
        try await users.document(user.uid).delete()
        try await mappingAuthErrors { try await user.delete() }
        refresh()
    }

    /// The logged-in user's saved profile, or nil when logged out.
    func loadProfile() async throws -> UserProfile? {
        guard let uid = auth.currentUser?.uid else { return nil }
        let snapshot = try await users.document(uid).getDocument()
        guard
            let email = snapshot.get("email") as? String,
            let displayName = snapshot.get("displayName") as? String,
            let createdAt = snapshot.get("createdAt") as? Timestamp
        else { return nil }
        return UserProfile(email: email, displayName: displayName, createdAt: createdAt.dateValue())
    }

    private func refresh() {
        currentAccount = auth.currentUser.map {
            Account(uid: $0.uid, email: $0.email ?? "", displayName: $0.displayName ?? "")
        }
    }

    /// Runs a Firebase Auth call, translating its errors into `AccountError`.
    @discardableResult
    private func mappingAuthErrors<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch {
            throw AccountError(error)
        }
    }
}

extension AccountService {
    /// For SwiftUI previews, which don't run the app's launch code.
    static func forPreview() -> AccountService {
        FirebaseSetup.configure()
        return AccountService()
    }
}
