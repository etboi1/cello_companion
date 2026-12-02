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

/// Sign up, log in, log out, and password reset, on Firebase Auth.
/// Sessions persist between launches (Firebase keeps them in the keychain).
@Observable
final class AccountService {
    private(set) var currentAccount: Account?

    @ObservationIgnored private let auth: Auth
    @ObservationIgnored private let firestore: Firestore

    init(auth: Auth = .auth(), firestore: Firestore = .firestore()) {
        self.auth = auth
        self.firestore = firestore
        refresh()
    }

    /// Creates the account, sets its display name, and saves the User
    /// profile (id, email, displayName, createdAt).
    func signUp(email: String, password: String, displayName: String) async throws {
        let user: User
        do {
            user = try await auth.createUser(withEmail: email, password: password).user
        } catch {
            throw AccountError(error)
        }

        let change = user.createProfileChangeRequest()
        change.displayName = displayName
        try await change.commitChanges()

        try await firestore.collection("users").document(user.uid).setData([
            "email": email,
            "displayName": displayName,
            "createdAt": FieldValue.serverTimestamp(),
        ])
        refresh()
    }

    func logIn(email: String, password: String) async throws {
        do {
            try await auth.signIn(withEmail: email, password: password)
        } catch {
            throw AccountError(error)
        }
        refresh()
    }

    /// Emails a reset link. Firebase doesn't reveal whether the email has an
    /// account, so this succeeds either way.
    func sendPasswordReset(email: String) async throws {
        do {
            try await auth.sendPasswordReset(withEmail: email)
        } catch {
            throw AccountError(error)
        }
    }

    func logOut() throws {
        try auth.signOut()
        refresh()
    }

    private func refresh() {
        currentAccount = auth.currentUser.map {
            Account(uid: $0.uid, email: $0.email ?? "", displayName: $0.displayName ?? "")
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
