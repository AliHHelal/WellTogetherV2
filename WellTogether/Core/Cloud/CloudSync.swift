import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ CloudSync — starts and stops the online part of every feature.           │
// │ SHARED (Sprint 5, Ali). Each feature owns ONE sync class in its folder.  │
// │                                                                          │
// │ How a feature goes online:                                               │
// │  1. The store keeps its methods. After every change it calls `onChange`. │
// │  2. The sync class listens to the database and puts new values in the    │
// │     store, and sends the store's changes when `onChange` runs.           │
// │  3. Screens don't change: they still read the store.                     │
// └──────────────────────────────────────────────────────────────────────────┘

/// What each feature's sync class must be able to do.
protocol FeatureSync: AnyObject {
    init(env: AppEnvironment, context: CloudContext)
    /// Listens to the database and connects the store's `onChange`.
    func start()
    func stop()
    /// Everything this person saved in this feature, so Delete Account can remove it.
    func writesToDeleteEverything() async throws -> [CloudWrite]
}

extension FeatureSync {
    func writesToDeleteEverything() async throws -> [CloudWrite] { [] }
}

/// Starts and stops the cloud sync of every feature.
final class CloudSync {
    let database: CloudDatabase
    private(set) var context: CloudContext?
    private var features: [FeatureSync] = []
    private var waiting: CheckedContinuation<Void, Never>?
    private var timer: Task<Void, Never>?

    /// One line per feature.
    private static let all: [FeatureSync.Type] = [
        AccountCloudSync.self,            // Ali
        RecommendationCloudSync.self,     // Ali
        WorkoutCloudSync.self,            // Amjad
        NutritionWellnessCloudSync.self,  // Amjad
        CommunityCloudSync.self,          // Sayed
        FeedbackCloudSync.self,           // Sayed
        ChallengeCloudSync.self,          // Hussain
        ModerationCloudSync.self,         // Hussain
    ]

    init(database: CloudDatabase) {
        self.database = database
    }

    /// Returns when everything the first screen needs has arrived, or after `timeout` seconds (offline).
    @MainActor
    func start(env: AppEnvironment, user: AuthUser, role: UserRole, displayName: String, timeout: Double = 10) async {
        stop()
        let context = CloudContext(database: database, uid: user.uid, role: role, displayName: displayName, status: env.cloudStatus)
        self.context = context
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            waiting = continuation
            context.wait(for: "start")
            context.onReady = { [weak self] in self?.finishWaiting() }
            features = Self.all.map { $0.init(env: env, context: context) }
            features.forEach { $0.start() }
            context.arrived("start")
            timer = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                if !Task.isCancelled { self?.finishWaiting() }
            }
        }
    }

    /// Lets the login continue, either because all data arrived or because the time ran out.
    private func finishWaiting() {
        timer?.cancel()
        waiting?.resume()
        waiting = nil
    }

    /// Stops every feature, for example when the user signs out.
    func stop() {
        finishWaiting()
        features.forEach { $0.stop() }
        features = []
        context = nil
    }

    /// Removes everything the signed-in person saved. Call before deleting the login itself.
    @MainActor
    func deleteEverything() async throws {
        guard let context else { return }
        var writes: [CloudWrite] = []
        for feature in features { writes += try await feature.writesToDeleteEverything() }
        // The profile goes last, so an interrupted deletion can be repeated.
        writes += [.delete("publicProfiles/\(context.uid)"), .delete("users/\(context.uid)")]
        features.forEach { $0.stop() }   // so nothing is written back while it is being deleted
        do {
            for start in stride(from: 0, to: writes.count, by: 400) {
                try await database.commit(Array(writes[start..<min(start + 400, writes.count)]))
            }
        } catch {
            features.forEach { $0.start() }
            throw error
        }
    }
}

/// Helper used when an account and its data are deleted.
extension CloudContext {
    /// Deletes for every document in these collections of the signed-in person.
    func deletesForMine(_ collections: [String]) async throws -> [CloudWrite] {
        var writes: [CloudWrite] = []
        for name in collections {
            var query = CloudQuery(path: mine(name))
            query.limit = 2_000
            writes += try await database.fetchIDs(query).map { .delete("\(mine(name))/\($0)") }
        }
        return writes
    }
}
