import SwiftUI

// Recommendation Details — Feature 9 · OWNER: Ali Hussain
// Design: Figma "Recommendation Details" (19:3008) · design document page 60.
//
// Explains a suggestion and lets the member choose whether to use it.
// A suggestion is NEVER added to workout history automatically.

/// The screen of one suggestion.
struct RecommendationDetailsView: View {
    let recommendationID: String

    @Environment(RecommendationStore.self) private var recommendations
    @Environment(WorkoutStore.self) private var workouts
    @Environment(Router.self) private var router

    var body: some View {
        Group {
            if let suggestion = recommendations.recommendation(id: recommendationID, exercises: workouts.exercises) {
                content(for: suggestion)
            } else {
                WTScreen(title: "Suggestion") {
                    EmptyStateView(systemImage: "sparkles", title: "Suggestion not available",
                                   message: "Your preferences changed. Go back to see the latest suggestions.")
                }
            }
        }
        .wtBackPill("Recommendations Dashboard")
    }

    /// The exercises or tips, and the buttons.
    private func content(for suggestion: Recommendation) -> some View {
        let equipment = recommendations.preferences.equipment.map(\.title).sorted().first

        return WTScreen(title: suggestion.title) {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if suggestion.kind == .workout {
                    FlowLayout(spacing: 8) {
                        if let minutes = suggestion.minutes {
                            StatusPill(text: "\(minutes) min", tint: WTColor.violet)
                        }
                        StatusPill(text: "\(suggestion.exerciseIDs.count) exercises")
                        if let equipment { StatusPill(text: equipment, tint: WTColor.blue) }
                    }
                } else {
                    Text(suggestion.summary).wtSecondaryText()
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel("Why this suggestion?")
                        ForEach(suggestion.reasons, id: \.self) { reason in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•").foregroundStyle(WTColor.violet)
                                Text(reason).font(.body).foregroundStyle(WTColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel("Suggested approach")
                        ForEach(suggestion.approach, id: \.self) { step in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•").foregroundStyle(WTColor.textMuted)
                                Text(step).font(.body).foregroundStyle(WTColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Text("General guidance only — never a diagnosis or treatment plan.")
                            .font(.footnote).foregroundStyle(WTColor.textMuted).padding(.top, 4)
                    }
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("Was this helpful?")
                        HStack(spacing: 8) {
                            SelectableChip(title: "Helpful", systemImage: "hand.thumbsup",
                                           isSelected: recommendations.ratings[suggestion.id] == .helpful) {
                                recommendations.rate(suggestion.id, .helpful)
                            }
                            SelectableChip(title: "Not helpful", systemImage: "hand.thumbsdown",
                                           isSelected: recommendations.ratings[suggestion.id] == .notHelpful) {
                                recommendations.rate(suggestion.id, .notHelpful)
                            }
                        }
                        Text("Helpful suggestions move to the top of your list.").wtSecondaryText()
                        LinkButton(title: "Hide This Suggestion", systemImage: "eye.slash") {
                            router.pop()
                            recommendations.hide(suggestion.id)
                        }
                    }
                }

                InlineMessage(text: "Suggestions are never added to your history automatically.", kind: .info)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if suggestion.kind == .workout {
                    PrimaryButton(title: "Use This Workout") {
                        // Pre-selects the exercises; nothing is saved until the member finishes a workout.
                        workouts.preselectedExerciseIDs = suggestion.exerciseIDs
                        router.push(.workout(.exerciseLibrary))
                    }
                    SecondaryButton(title: "Ask About This Suggestion") {
                        router.push(.recommendations(.assistant(contextID: suggestion.id)))
                    }
                } else {
                    PrimaryButton(title: "Ask About This Suggestion") {
                        router.push(.recommendations(.assistant(contextID: suggestion.id)))
                    }
                }
                LinkButton(title: "Not Relevant / Change Preferences") {
                    router.push(.recommendations(.questionnaire))
                }
            }
        }
    }
}
