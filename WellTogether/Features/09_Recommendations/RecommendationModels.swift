import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Recommendations & AI Wellness Assistant — models.                        │
// │ OWNER: Ali Hussain (Feature 9 — the advanced feature)                    │
// │                                                                          │
// │ SAFETY RULES from the design document — keep them true:                  │
// │  • Suggestions are non-medical and always say WHY they were made.        │
// │  • A suggestion is NEVER added to workout history automatically.         │
// │  • The questionnaire never asks for medical information.                 │
// └──────────────────────────────────────────────────────────────────────────┘

/// The wellness subjects the member can choose.
enum WellnessInterest: String, Codable, CaseIterable, Identifiable, Hashable {
    case hydration = "Hydration"
    case sleep = "Sleep"
    case stress = "Stress & mood"
    case mobility = "Mobility"
    case nutritionHabits = "Nutrition habits"
    case dailySteps = "Daily steps"

    var id: String { rawValue }
    var title: String { rawValue }
}

/// What the suggestions are based on.
struct RecommendationPreferences: Codable, Equatable {
    var goal: FitnessGoal
    var experience: ExperienceLevel
    /// Minutes available per workout: 20, 30, 45 or 60.
    var sessionMinutes: Int
    var equipment: Set<Equipment>
    var interests: Set<WellnessInterest>

    static let sessionLengths = [20, 30, 45, 60]
}

/// Whether the suggestion is a workout or a habit.
enum RecommendationKind: String, Codable, Hashable {
    case workout
    case wellness
}

/// One suggestion.
struct Recommendation: Identifiable, Hashable {
    let id: String
    let kind: RecommendationKind
    let title: String
    let summary: String
    let symbol: String
    /// Workouts only.
    let minutes: Int?
    /// Workouts only — ids from `WorkoutStore.exercises`.
    let exerciseIDs: [String]
    /// "Why this suggestion?" — which saved preferences led here.
    let reasons: [String]
    /// "Suggested approach" — general guidance only.
    let approach: [String]
}

// MARK: - Assistant chat

/// One message in the chat.
struct ChatMessage: Identifiable, Hashable {
    enum Sender { case user, assistant }

    let id = UUID()
    let sender: Sender
    let text: String
    let date = Date()
}

/// The seam for the real language-model service.
/// `RemoteAssistantService` calls the AI proxy Worker; `MockAssistantService` is the offline fallback.
protocol AssistantService {
    func reply(to message: String, context: Recommendation?) async -> String
    /// Text for the weekly review. nil when there is no live answer; the app then uses its own rules and says so.
    func generate(_ prompt: String) async -> String?
}

/// What the member thinks of a suggestion.
enum SuggestionRating: String, Codable, Hashable {
    case helpful, notHelpful
}
