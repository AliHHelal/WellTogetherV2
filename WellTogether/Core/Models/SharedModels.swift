import Foundation

// MARK: - Roles

enum UserRole: String, Codable, CaseIterable, Identifiable, Hashable {
    case member
    case fitnessCoach
    case advisor
    case admin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .member: return "Member"
        case .fitnessCoach: return "Fitness Coach"
        case .advisor: return "Wellness Advisor"
        case .admin: return "Admin"
        }
    }
}

/// Which staff role is looking at member data (Feature 10).
/// Coach = training data only. Advisor = nutrition + wellness data only.
enum StaffContext: String, Codable, Hashable {
    case coach
    case advisor
}

// MARK: - Profile enums (set in onboarding, edited in Edit Profile, used by Recommendations)

enum FitnessGoal: String, Codable, CaseIterable, Identifiable, Hashable {
    case buildStrength = "Build strength"
    case improveFitness = "Improve fitness"
    case stayActive = "Stay active"
    case supportWellbeing = "Support wellbeing"

    var id: String { rawValue }
    var title: String { rawValue }
}

enum ExperienceLevel: String, Codable, CaseIterable, Identifiable, Hashable, Comparable {
    case beginner = "Beginner"
    case intermediate = "Intermediate"
    case advanced = "Advanced"

    var id: String { rawValue }
    var title: String { rawValue }

    private var order: Int {
        switch self {
        case .beginner: return 0
        case .intermediate: return 1
        case .advanced: return 2
        }
    }

    static func < (lhs: ExperienceLevel, rhs: ExperienceLevel) -> Bool { lhs.order < rhs.order }
}

enum WellnessPriority: String, Codable, CaseIterable, Identifiable, Hashable {
    case hydration = "Hydration"
    case sleep = "Sleep"
    case mood = "Mood"

    var id: String { rawValue }
    var title: String { rawValue }
}

/// The signed-in member's own profile. Edited by Edit Profile (Feature 12),
/// created by onboarding (Feature 1).
struct UserProfile: Codable, Equatable, Identifiable {
    var id: String = "me"
    var displayName: String
    /// Public handle without the "@" (shown as "@alex_m"). Empty = derived from the display name.
    var username: String = ""
    var email: String
    var bio: String
    var fitnessGoal: FitnessGoal
    var experience: ExperienceLevel
    var weeklyTarget: Int
    var wellnessPriorities: Set<WellnessPriority>
    /// SF Symbol name for the avatar placeholder. nil = show initials.
    var avatarSymbol: String?
    /// Uploaded photo (Cloudinary `secure_url`). Takes priority over `avatarSymbol` when set.
    var avatarURL: URL? = nil

    /// "@alex_m" — the saved username, or one derived from the display name.
    var handle: String {
        let saved = username.trimmingCharacters(in: .whitespaces)
        if !saved.isEmpty { return "@" + saved.replacingOccurrences(of: "@", with: "") }
        let parts = displayName.lowercased().split(separator: " ").map(String.init)
        let base = parts.first ?? "member"
        let tail = parts.dropFirst().first?.prefix(1) ?? ""
        return "@" + (tail.isEmpty ? base : "\(base)_\(tail)")
    }
}

// MARK: - Notifications (Feature 12 owns the store; every feature can post one)

enum NotificationKind: String, Codable, CaseIterable, Hashable {
    case trainingFeedback
    case friendRequest
    case challengeUpdate
    case groupActivity
    case badgeEarned
    /// Someone liked or commented on the member's post. targetID = post id.
    case postActivity
    /// A coach plan or advisor targets were added. targetID = routine id, or nil for nutrition targets.
    case planUpdate
    /// The outcome of a report the member sent, a warning, or a lifted suspension.
    case accountNotice

    var symbol: String {
        switch self {
        case .trainingFeedback: return "text.bubble.fill"
        case .friendRequest: return "person.crop.circle.badge.plus"
        case .challengeUpdate: return "trophy.fill"
        case .groupActivity: return "person.3.fill"
        case .badgeEarned: return "medal.fill"
        case .postActivity: return "heart.fill"
        case .planUpdate: return "calendar.badge.plus"
        case .accountNotice: return "shield.fill"
        }
    }
}

struct AppNotification: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var kind: NotificationKind
    var title: String
    var body: String
    var date: Date = Date()
    var isRead: Bool = false
    /// The thing to open when tapped: feedback message id, challenge id, badge id…
    var targetID: String? = nil
}
