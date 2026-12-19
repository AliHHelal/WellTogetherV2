import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ RecommendationStore — saved preferences, generated suggestions, chat.    │
// │ OWNERS: Ali Hussain & Amjad Hussain (Feature 9)                          │
// │                                                                          │
// │ • Suggestions come from `RecommendationEngine` (rule based).             │
// │ • The chat goes through `AssistantService`: RemoteAssistantService when  │
// │   AppConfig.aiProxyURL is set (falls back to the mock on any failure),   │
// │   MockAssistantService when it is nil.                                   │
// └──────────────────────────────────────────────────────────────────────────┘

@Observable
final class RecommendationStore {
    private(set) var preferences: RecommendationPreferences

    private(set) var messages: [ChatMessage] = []
    private(set) var isAssistantTyping = false
    /// Which suggestion the current conversation is about (nil = general).
    private(set) var contextID: String?

    @ObservationIgnored private var assistant: any AssistantService = {
        guard let url = AppConfig.aiProxyURL else { return MockAssistantService() }
        return RemoteAssistantService(endpoint: url, clientToken: AppConfig.aiClientToken)
    }()

    private static let key = "recommendations.preferences"

    init(profile: UserProfile) {
        if let saved = Persistence.load(RecommendationPreferences.self, key: Self.key) {
            preferences = saved
        } else {
            // Start from what the member told us in onboarding.
            preferences = RecommendationPreferences(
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
    }

    // MARK: Preferences

    func save(_ updated: RecommendationPreferences) {
        preferences = updated
        Persistence.save(updated, key: Self.key)
    }

    /// Suggestions for the current preferences. Pass `WorkoutStore.exercises`.
    func recommendations(exercises: [Exercise]) -> [Recommendation] {
        RecommendationEngine.make(preferences: preferences, exercises: exercises)
    }

    func recommendation(id: String, exercises: [Exercise]) -> Recommendation? {
        recommendations(exercises: exercises).first { $0.id == id }
    }

    // MARK: Assistant chat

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
        messages.append(ChatMessage(sender: .assistant, text: answer))
    }

    static let suggestedPrompts = [
        "Why was this workout suggested?",
        "How much water should I aim for?",
        "Tips for sleeping better",
        "I'm short on time today",
    ]
}
