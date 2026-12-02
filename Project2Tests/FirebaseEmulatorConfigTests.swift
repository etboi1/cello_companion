import Foundation
import Testing
@testable import Project2

/// The emulator settings live in the Swift app (FirebaseEmulatorConfig) and in
/// the Firebase CLI's files. They can't share one file, so this keeps them in
/// step: change one without the other and this fails.
struct FirebaseEmulatorConfigTests {
    private static let repoRoot = URL(filePath: #filePath)
        .deletingLastPathComponent()   // Project2Tests
        .deletingLastPathComponent()   // repo root

    private func json(_ name: String) throws -> [String: Any] {
        let data = try Data(contentsOf: Self.repoRoot.appending(path: name))
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func portsMatchFirebaseJSON() throws {
        let emulators = try #require(try json("firebase.json")["emulators"] as? [String: Any])
        func port(_ service: String) -> Int? {
            (emulators[service] as? [String: Any])?["port"] as? Int
        }
        #expect(port("auth") == FirebaseEmulatorConfig.authPort)
        #expect(port("firestore") == FirebaseEmulatorConfig.firestorePort)
        #expect(port("storage") == FirebaseEmulatorConfig.storagePort)
    }

    @Test func projectMatchesTheDemoAliasInFirebaseRC() throws {
        let projects = try #require(try json(".firebaserc")["projects"] as? [String: String])
        #expect(projects["demo"] == FirebaseEmulatorConfig.projectID)
    }
}
