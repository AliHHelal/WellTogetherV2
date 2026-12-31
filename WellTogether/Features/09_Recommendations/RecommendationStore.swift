import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ RecommendationStore — saved preferences, generated suggestions, chat.    │
// │ OWNER: Ali Hussain (Feature 9)                                           │
// │                                                                          │
// │ • Suggestions come from `RecommendationEngine` (rule based).             │
// │ • The chat goes through `AssistantService`: RemoteAssistantService when  │
// │   AppConfig.aiProxyURL is set (falls back to the mock on any failure),   │
// │   MockAssistantService when it is nil.                                   │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the preferences, the suggestions and the chat.
@Observable
final class RecommendationStore {
    private(set) var preferences: RecommendationPreferences

    private(set) var messages: [ChatMessage] = []
    private(set) var isAssistantTyping = false
    /// Which suggestion the current conversation is about (nil = general).
    private(set) var contextID: String?

    /// Suggestions the member hid. Cleared when the preferences change.
    private(set) var hiddenIDs: Set<String>
    private(set) var ratings: [String: SuggestionRating]
    /// Off until the member turns it on: only then are weekly totals sent to the AI service.
    private(set) var sharesTotals: Bool

    /// Uses the real AI when the Worker's address is set, and the built-in answers when it is not.
    @ObservationIgnored private var assistant: any AssistantService = {
        guard let url = AppConfig.aiProxyURL else { return MockAssistantService() }
        return RemoteAssistantService(endpoint: url, clientToken: AppConfig.aiClientToken)
    }()

    /// Online: sends the change to the database (RecommendationCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "recommendations.preferences"
    private static let hiddenKey = "recommendations.hidden"
    private static let ratingsKey = "recommendations.ratings"
    private static let sharesKey = "recommendations.sharesTotals"

    /// Loads the saved preferences, or starts with the onboarding answers.
    init(profile: UserProfile) {
        hiddenIDs = Persistence.load(Set<String>.self, key: Self.hiddenKey) ?? []
        ratings = Persistence.load([String: SuggestionRating].self, key: Self.ratingsKey) ?? [:]
        sharesTotals = Persistence.load(Bool.self, key: Self.sharesKey) ?? false
        if let saved = Persistence.load(RecommendationPreferences.self, key: Self.key) {
            preferences = saved
        } else {
            preferences = Self.starting(from: profile)
        }
    }

    /// Start from what the member told us in onboarding.
    static func starting(from profile: UserProfile) -> RecommendationPreferences {
        RecommendationPreferences(
            goal: profile.fitnessGoal,
            experience: profile.experience,
            sessionMinutes: 30,
            equipment: [.bodyweight, .dumbbells],
            interests: Set(profile.wellnessPriorities.compactMap { priority -> WellnessInterest? in
                switch priority {
                case .hydration: return .hydration
                case .sleep: return .sleep
                case .mood: return .stress
                }
            })
        )
    }

    // MARK: Preferences

    /// Saves the preferences. New ones also bring hidden suggestions back.
    func save(_ updated: RecommendationPreferences) {
        if updated != preferences { showHidden() }
        preferences = updated
        Persistence.save(updated, key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: RecommendationPreferences) { preferences = remote }

    /// Suggestions for the current preferences. Pass `WorkoutStore.exercises`.
    func recommendations(exercises: [Exercise]) -> [Recommendation] {
        RecommendationEngine.make(preferences: preferences, exercises: exercises)
    }

    func recommendation(id: String, exercises: [Exercise]) -> Recommendation? {
        recommendations(exercises: exercises).first { $0.id == id }
    }

    /// What the dashboard shows: no hidden ones, helpful ones first, not-helpful ones last.
    func visibleRecommendations(exercises: [Exercise]) -> [Recommendation] {
        let shown = recommendations(exercises: exercises).filter { !hiddenIDs.contains($0.id) }
        return shown.filter { ratings[$0.id] == .helpful }
            + shown.filter { ratings[$0.id] == nil }
            + shown.filter { ratings[$0.id] == .notHelpful }
    }

    // MARK: Hide / rate

    /// Hides one suggestion.
    func hide(_ id: String) {
        hiddenIDs.insert(id)
        Persistence.save(hiddenIDs, key: Self.hiddenKey)
    }

    /// Shows all hidden suggestions again.
    func showHidden() {
        hiddenIDs = []
        Persistence.save(hiddenIDs, key: Self.hiddenKey)
    }

    /// Choosing the same rating again clears it.
    func rate(_ id: String, _ rating: SuggestionRating) {
        ratings[id] = ratings[id] == rating ? nil : rating
        Persistence.save(ratings, key: Self.ratingsKey)
    }

    // MARK: Weekly review

    /// Saves whether the member agreed to share the weekly totals with the AI.
    func setSharesTotals(_ isOn: Bool) {
        sharesTotals = isOn
        Persistence.save(isOn, key: Self.sharesKey)
    }

    /// nil without the member's permission, or when the live assistant can't answer.
    @MainActor
    func generate(_ prompt: String) async -> String? {
        guard sharesTotals else { return nil }
        return await assistant.generate(prompt)
    }

    // MARK: Assistant chat (kept in memory only: closing the app or logging out deletes it)

    /// Starts an empty chat.
    func clearConversation() {
        messages = []
        contextID = nil
    }

    /// Opens (or continues) a conversation. A new context starts a fresh thread.
    func beginConversation(context: Recommendation?) {
        let newID = context?.id
        if !messages.isEmpty && newID == contextID { return }

        contextID = newID
        if let context {
            messages = [ChatMessage(sender: .assistant,
                                    text: "Let's talk about \"\(context.title)\". Ask me anything about it, for example why it was suggested.")]
        } else {
            messages = [ChatMessage(sender: .assistant,
                                    text: "Hi! I can share general, non-medical tips about workouts, hydration, sleep and habits. What would you like to know?")]
        }
    }

    /// Runs on the main actor so the typing indicator and new message update the UI safely.
    @MainActor
    func send(_ text: String, context: Recommendation?) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        messages.append(ChatMessage(sender: .user, text: trimmed))
        isAssistantTyping = true
        let answer = await assistant.reply(to: trimmed, context: context)
        isAssistantTyping = false
        guard !messages.isEmpty else { return }   // cleared (or logged out) while waiting
        messages.append(ChatMessage(sender: .assistant, text: answer))
    }

    static let suggestedPrompts = [
        "Why was this workout suggested?",
        "How much water should I aim for?",
        "Tips for sleeping better",
        "I'm short on time today",
    ]
}
