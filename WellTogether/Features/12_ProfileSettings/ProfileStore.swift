import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ProfileStore — the signed-in member's own profile.                       │
// │ OWNER: Ali Hussain (Feature 12)                                          │
// │ Onboarding (Feature 1) writes the goal / experience / weekly target here │
// │ via `applyOnboarding(...)`.                                              │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the member's profile.
@Observable
final class ProfileStore {
    private(set) var profile: UserProfile

    /// Set by Edit Profile so My Profile can show a "Profile saved" banner once.
    var justSaved = false

    /// Online: sends the change to the database (AccountCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "profile"

    /// Loads the saved profile. Demo mode starts with a sample one.
    init() {
        if let saved = Persistence.load(UserProfile.self, key: Self.key) {
            profile = saved
        } else {
            profile = Persistence.usesDemoData ? ProfileStore.demoProfile : AccountDocument(displayName: "", email: "").profile
        }
    }

    static let demoProfile = UserProfile(
        displayName: "Alex",
        email: "member@welltogether.app",
        bio: "Building healthier habits, one session at a time.",
        fitnessGoal: .buildStrength,
        experience: .beginner,
        weeklyTarget: 3,
        wellnessPriorities: [.hydration, .sleep],
        avatarSymbol: nil
    )

    /// Saves the whole profile (Edit Profile → Save Changes).
    func save(_ updated: UserProfile) {
        profile = updated
        Persistence.save(updated, key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: UserProfile) { profile = remote }

    /// Called at the end of onboarding (Feature 1).
    func applyOnboarding(displayName: String? = nil,
                         email: String? = nil,
                         goal: FitnessGoal,
                         weeklyTarget: Int,
                         priorities: Set<WellnessPriority>,
                         experience: ExperienceLevel) {
        var updated = profile
        if let displayName, !displayName.isEmpty { updated.displayName = displayName }
        if let email, !email.isEmpty { updated.email = email }
        updated.fitnessGoal = goal
        updated.weeklyTarget = max(1, weeklyTarget)
        updated.wellnessPriorities = priorities
        updated.experience = experience
        save(updated)
    }

    /// Avatar placeholders the member can pick in Edit Profile (no image upload in the prototype).
    static let avatarSymbols: [String] = [
        "figure.run", "figure.strengthtraining.traditional", "figure.yoga",
        "figure.walk", "bolt.fill", "flame.fill", "leaf.fill", "heart.fill",
    ]
}
