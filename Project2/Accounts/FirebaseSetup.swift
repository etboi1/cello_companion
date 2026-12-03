import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

/// Where the Firebase Local Emulator Suite runs. Must match `firebase.json`
/// (ports) and `.firebaserc` (the "demo" project); a test checks they agree.
nonisolated enum FirebaseEmulatorConfig {
    static let projectID = "demo-cello-practice"
    static let host = "127.0.0.1"
    static let authPort = 9099
    static let firestorePort = 8080
    static let storagePort = 9199
}

/// Configures Firebase once at launch.
///
/// - With the real `GoogleService-Info.plist` in the app bundle, the app talks
///   to the live Firebase project.
/// - Debug builds only: with `USE_FIREBASE_EMULATOR=1` (set by the test
///   scheme), or when the real config is missing, the app talks to the Local
///   Emulator Suite on this Mac (`npm run emulators`) instead.
/// - Release builds without the real config stop at launch with a message
///   saying so, rather than quietly using the emulators.
enum FirebaseSetup {
    /// True when the app is talking to the local emulators (Debug only).
    nonisolated(unsafe) private(set) static var isUsingEmulator = false

    static func configure() {
        guard FirebaseApp.app() == nil else { return }

        let hasRealConfig = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil

        #if DEBUG
        let wantsEmulator = ProcessInfo.processInfo.environment["USE_FIREBASE_EMULATOR"] == "1"
        if hasRealConfig && !wantsEmulator {
            FirebaseApp.configure()
        } else {
            if !hasRealConfig {
                print("FirebaseSetup: GoogleService-Info.plist not found; using the local Firebase emulators. See README.")
            }
            configureForEmulator()
        }
        #else
        guard hasRealConfig else {
            fatalError("GoogleService-Info.plist is missing from the app bundle. See README → Configuration.")
        }
        FirebaseApp.configure()
        #endif

        enableOfflinePersistence()
    }

    /// Keeps Practice Notes readable and editable offline; changes sync later.
    private static func enableOfflinePersistence() {
        let settings = Firestore.firestore().settings
        settings.cacheSettings = PersistentCacheSettings()
        Firestore.firestore().settings = settings
    }

    #if DEBUG
    private static func configureForEmulator() {
        typealias Emulator = FirebaseEmulatorConfig
        isUsingEmulator = true

        // Placeholder identifiers: the emulators accept any values for a
        // "demo-" project and never contact real Firebase servers.
        let options = FirebaseOptions(googleAppID: "1:123456789012:ios:0123456789abcdef", gcmSenderID: "123456789012")
        options.apiKey = "demo-api-key"
        options.projectID = Emulator.projectID
        options.storageBucket = "\(Emulator.projectID).appspot.com"
        FirebaseApp.configure(options: options)

        Auth.auth().useEmulator(withHost: Emulator.host, port: Emulator.authPort)

        let settings = Firestore.firestore().settings
        settings.host = "\(Emulator.host):\(Emulator.firestorePort)"
        settings.isSSLEnabled = false
        Firestore.firestore().settings = settings

        Storage.storage().useEmulator(withHost: Emulator.host, port: Emulator.storagePort)
    }
    #endif
}
