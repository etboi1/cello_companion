import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

/// Configures Firebase once at launch.
///
/// - With the real `GoogleService-Info.plist` in the app bundle, the app talks
///   to the live Firebase project.
/// - With `USE_FIREBASE_EMULATOR=1` (set by the test scheme), or when the real
///   config is missing, it talks to the Local Emulator Suite on this Mac
///   (`npm run emulators`) using a demo project.
enum FirebaseSetup {
    static let emulatorProjectID = "demo-cello-practice"
    private static let emulatorHost = "127.0.0.1"

    static func configure() {
        guard FirebaseApp.app() == nil else { return }

        let wantsEmulator = ProcessInfo.processInfo.environment["USE_FIREBASE_EMULATOR"] == "1"
        let hasRealConfig = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil

        if hasRealConfig && !wantsEmulator {
            FirebaseApp.configure()
        } else {
            if !hasRealConfig {
                print("FirebaseSetup: GoogleService-Info.plist not found; using the local Firebase emulators. See README.")
            }
            configureForEmulator()
        }
    }

    private static func configureForEmulator() {
        // Placeholder identifiers: the emulators accept any values for a
        // "demo-" project and never contact real Firebase servers.
        let options = FirebaseOptions(googleAppID: "1:123456789012:ios:0123456789abcdef", gcmSenderID: "123456789012")
        options.apiKey = "demo-api-key"
        options.projectID = emulatorProjectID
        options.storageBucket = "\(emulatorProjectID).appspot.com"
        FirebaseApp.configure(options: options)

        Auth.auth().useEmulator(withHost: emulatorHost, port: 9099)

        let settings = Firestore.firestore().settings
        settings.host = "\(emulatorHost):8080"
        settings.isSSLEnabled = false
        Firestore.firestore().settings = settings

        Storage.storage().useEmulator(withHost: emulatorHost, port: 9199)
    }
}
