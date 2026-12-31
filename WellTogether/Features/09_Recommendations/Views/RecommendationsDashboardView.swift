import SwiftUI

// Recommendations Dashboard — Feature 9 · OWNER: Ali Hussain
// Design: Figma "Recommendations Dashboard" (19:2676) · design document page 58.
//
// Illustrative recommendations based on saved preferences — NOT a medical assessment.
// This is the proposed advanced feature; AI content is illustrative and non-medical.

/// The screen with all suggestions.
struct RecommendationsDashboardView: View {
    @Environment(RecommendationStore.self) private var recommendations
    @Environment(WorkoutStore.self) private var workouts
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router

    var body: some View {
        let prefs = recommendations.preferences
        let suggestions = recommendations.visibleRecommendations(exercises: workouts.exercises)

        WTScreen(title: "For You",
                 subtitle: "Illustrative, non-medical suggestions based on your saved preferences.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("Your preferences")
                        FlowLayout(spacing: 8) {
                            StatusPill(text: prefs.goal.title, tint: WTColor.orange)
                            StatusPill(text: prefs.experience.title, tint: WTColor.lime)
                            StatusPill(text: "\(profile.profile.weeklyTarget) / week", tint: WTColor.blue)
                        }
                    }
                }

                NavRow(systemImage: "calendar.badge.checkmark", tint: WTColor.violet, title: "Your Week",
                       subtitle: "A summary of your logs and a workout plan") {
                    router.push(.recommendations(.weeklyReview))
                }

                if suggestions.isEmpty {
                    EmptyStateView(systemImage: "sparkles", title: "No suggestions left",
                                   message: "You hid them all. Show them again or change your preferences.")
                }

                ForEach(suggestions) { suggestion in
                    Button {
                        router.push(.recommendations(.details(recommendationID: suggestion.id)))
                    } label: {
                        WTCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 12) {
                                    IconTile(systemName: suggestion.symbol, tint: WTColor.violet)
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(suggestion.title).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                                        Text(subtitle(for: suggestion)).wtSecondaryText()
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                                        .foregroundStyle(WTColor.textMuted)
                                }
                                if suggestion.kind == .workout, let why = suggestion.reasons.first {
                                    Text("Suggested because: \(why)")
                                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Shows why this was suggested")
                }

                if !recommendations.hiddenIDs.isEmpty {
                    LinkButton(title: "Show Hidden Suggestions", systemImage: "eye") {
                        withAnimation(.snappy) { recommendations.showHidden() }
                    }
                }

                InlineMessage(text: "Not medical advice. Talk to a qualified professional about health concerns.",
                              kind: .info)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Ask AI Wellness Assistant") {
                    router.push(.recommendations(.assistant(contextID: nil)))
                }
                SecondaryButton(title: "Update Preferences") {
                    router.push(.recommendations(.questionnaire))
                }
            }
        }
        .wtBackPill("Home Dashboard")
    }

    /// The line under the suggestion's title.
    private func subtitle(for suggestion: Recommendation) -> String {
        if suggestion.kind == .workout, let minutes = suggestion.minutes {
            return "\(minutes) min · \(suggestion.exerciseIDs.count) exercises"
        }
        return "General habit suggestion"
    }
}
