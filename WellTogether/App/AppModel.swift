import Foundation
import Observation

/// Owns the stores and the connection to Firebase. Created once in `WellTogetherApp`.
///
/// Demo mode: one set of stores with sample data.
/// Online: every person who logs in gets new, empty stores, which `CloudSync` fills and keeps up to date.
@MainActor
@Observable
final class AppModel {
    private(set) var env: AppEnvironment

    @ObservationIgnored private var cloud: CloudSync?

    /// Chooses online or demo mode first, then creates all the stores.
    init(isOnline: Bool = BackendConfig.dataSource == .firestore) {
        Persistence.isOnline = isOnline
        env = AppEnvironment()
    }

    /// Called when the first screen appears, after Firebase was configured.
    func start() async {
        guard Persistence.isOnline, cloud == nil else { return }
        connect(auth: FirebaseAuthService(), database: FirestoreDatabase())
        await env.session.restoreOnline()
    }

    /// Connects the app to Firebase: signing in loads the account and starts the sync, and signing out empties the app.
    func connect(auth: AuthService, database: CloudDatabase) {
        let cloud = CloudSync(database: database)
        self.cloud = cloud
        let session = env.session
        let online = OnlineAccounts(auth: auth, database: database)

        online.open = { [weak self] user, role, account in
            guard let self else { return }
            Persistence.accountID = user.uid
            env = AppEnvironment(session: session)
            env.profile.apply(account.profile)
            await cloud.start(env: env, user: user, role: role, displayName: account.displayName)
        }
        online.close = { [weak self] in
            guard let self else { return }
            cloud.stop()
            Persistence.accountID = nil
            env = AppEnvironment(session: session)
            env.router.authPath = [.auth(.login)]   // Settings → Log Out → Login
        }
        online.deleteData = { try await cloud.deleteEverything() }
        session.online = online
    }

    /// Demo mode, after Delete Account: the stores still hold the old data, so start with new ones.
    func startOver() {
        env = AppEnvironment()
    }
}
