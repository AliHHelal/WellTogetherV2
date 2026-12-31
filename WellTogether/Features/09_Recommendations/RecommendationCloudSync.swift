import Foundation

/// The member's suggestion preferences, online. The chat is never saved.
/// OWNER: Ali Hussain (Recommendations & AI)
final class RecommendationCloudSync: FeatureSync {
    private let env: AppEnvironment
    private let preferences: SyncedDocument<RecommendationPreferences>

    /// Connects the preferences with the member's document in Firestore.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        preferences = SyncedDocument(context.mine("preferences/recommendations"), context: context)
    }

    /// Loads the saved preferences, then sends every later change.
    func start() {
        // Nothing saved yet: start from the onboarding answers.
        env.recommendations.apply(RecommendationStore.starting(from: env.profile.profile))
        preferences.start(required: false) { [weak self] saved in
            if let saved { self?.env.recommendations.apply(saved) }
        }
        env.recommendations.onChange = { [weak self] in
            guard let self else { return }
            preferences.push(env.recommendations.preferences)
        }
    }

    func stop() { preferences.stop() }   // deleted together with the other preferences
}
