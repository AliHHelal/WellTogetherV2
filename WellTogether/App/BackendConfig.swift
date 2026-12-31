import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

/// Where screens get their data from.
///
/// - `.firestore`: the real Firebase project (Spark plan), or the local emulator in development.
///   Used whenever `GoogleService-Info.plist` is in the build.
/// - `.demo`: sample data kept on the device. Used when that file is missing, so a fresh clone still runs.
enum DataSource: String {
    case demo
    case firestore
}

/// Decides where the app keeps its data: Firebase or sample data on the device.
enum BackendConfig {

    /// `GoogleService-Info.plist` is git-ignored. A fresh clone without it still builds and runs in demo mode.
    static var hasFirebaseConfig: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }

    /// Set the `WT_DATA_SOURCE=demo` environment variable in the Xcode scheme to see the sample data anyway.
    private static let defaultDataSource: DataSource = .firestore

    /// Demo mode when the Firebase file is missing. Otherwise a debug setting can override the default.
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
