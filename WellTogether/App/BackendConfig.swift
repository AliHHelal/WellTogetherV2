import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// Where screens get their data from.
///
/// - `.demo`: the in-app seed data (the original stores). This is the SAFE FALLBACK and the default
///   until Firestore has been tested end to end on a Mac. It is deleted once Firestore is confirmed.
/// - `.firestore`: the real Firebase project (Spark plan), or the local emulator in development.
enum DataSource: String {
    case demo
    case firestore
}

enum BackendConfig {

    /// `GoogleService-Info.plist` is git-ignored. A fresh clone without it still builds and runs in demo mode.
    static var hasFirebaseConfig: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }

    /// Flip this (or set the `WT_DATA_SOURCE=firestore` environment variable in the Xcode scheme)
    /// once the Firestore repositories are verified.
    private static let defaultDataSource: DataSource = .demo

    static var dataSource: DataSource {
        guard hasFirebaseConfig else { return .demo }
        let requested = ProcessInfo.processInfo.environment["WT_DATA_SOURCE"].flatMap(DataSource.init(rawValue:))
        return requested ?? defaultDataSource
    }

    /// Development: talk to the local Firebase Emulator Suite instead of the real project.
    /// Opt in with the `WT_USE_EMULATOR=1` environment variable (Xcode: Edit Scheme → Run → Arguments).
    /// Works in the iOS Simulator (it shares the Mac's localhost). Real projects are never touched by default.
    static var useEmulator: Bool {
        ProcessInfo.processInfo.environment["WT_USE_EMULATOR"] == "1"
    }

    /// Called once from the app delegate. Must not run before `FirebaseApp.configure()`,
    /// so nothing created earlier (e.g. `AppEnvironment`) may touch Firebase in its initializer.
    static func configureFirebase() {
        guard hasFirebaseConfig else { return }
        FirebaseApp.configure()

        if useEmulator {
            Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
            let settings = Firestore.firestore().settings
            settings.host = "127.0.0.1:8085"
            settings.cacheSettings = MemoryCacheSettings()
            settings.isSSLEnabled = false
            Firestore.firestore().settings = settings
        }
    }
}
