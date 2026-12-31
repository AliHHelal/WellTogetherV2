import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Recommendations.  OWNER: Ali Hussain                     │
// └──────────────────────────────────────────────────────────────────────────┘

/// A short name for each fitness goal.
extension FitnessGoal {
    /// Short labels used on the questionnaire chips ("Strength", "Fitness", "Active", "Wellbeing").
    var shortTitle: String {
        switch self {
        case .buildStrength: return "Strength"
        case .improveFitness: return "Fitness"
        case .stayActive: return "Active"
        case .supportWellbeing: return "Wellbeing"
        }
    }
}

/// Edits a COPY of the saved preferences. Nothing changes until `save`.
/// The questionnaire never asks for medical information.
@MainActor
@Observable
final class PersonalizationViewModel {
    var draft: RecommendationPreferences
    private let original: RecommendationPreferences

    /// Keeps a copy of the start values, to see if something changed.
    init(current: RecommendationPreferences) {
        self.draft = current
        self.original = current
    }

    var hasChanges: Bool { draft != original }

    /// At least one piece of equipment, otherwise there is nothing to build a workout from.
    var isValid: Bool { !draft.equipment.isEmpty }

    /// Adds the equipment, or removes it if it was already chosen.
    func toggle(_ equipment: Equipment) {
        if draft.equipment.contains(equipment) {
            draft.equipment.remove(equipment)
        } else {
            draft.equipment.insert(equipment)
        }
    }

    /// Adds the interest, or removes it if it was already chosen.
    func toggle(_ interest: WellnessInterest) {
        if draft.interests.contains(interest) {
            draft.interests.remove(interest)
        } else {
            draft.interests.insert(interest)
        }
    }

    /// Saves the preferences when the form is complete.
    @discardableResult
    func save(into store: RecommendationStore) -> Bool {
        guard isValid else { return false }
        store.save(draft)
        return true
    }
}

/// The assistant's text field. Suggested prompts fill it; they are never sent automatically.
@MainActor
@Observable
final class AssistantComposerViewModel {
    var text = ""

    var canSend: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func fill(with prompt: String) { text = prompt }

    /// Sends the current text through the store and clears the field.
    func send(using store: RecommendationStore, context: Recommendation?) async {
        let message = text
        guard canSend else { return }
        text = ""
        await store.send(message, context: context)
    }
}
