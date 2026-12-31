import SwiftUI

// Personalization Questionnaire — Feature 9 · OWNER: Ali Hussain
// Design: Figma "Personalization Questionnaire" (19:2923) · design document page 59.
//
// Editable preferences that drive suggestions. Sensitive medical information is deliberately not requested.

/// The screen for the member's preferences.
struct PersonalizationQuestionnaireView: View {
    @Environment(RecommendationStore.self) private var recommendations
    @Environment(Router.self) private var router
    @State private var viewModel: PersonalizationViewModel?

    var body: some View {
        Group {
            if let viewModel {
                form(viewModel)
            } else {
                WTBackground()
            }
        }
        .task {
            if viewModel == nil {
                viewModel = PersonalizationViewModel(current: recommendations.preferences)
            }
        }
        .wtBackPill("Recommendations Dashboard")
    }

    /// The questions of the form.
    @ViewBuilder
    private func form(_ vm: PersonalizationViewModel) -> some View {
        @Bindable var vm = vm

        WTScreen(title: "Preferences", subtitle: "We never ask for medical information.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {

                SectionLabel("Primary goal")
                FlowLayout(spacing: 8) {
                    ForEach(FitnessGoal.allCases) { goal in
                        SelectableChip(title: goal.shortTitle, isSelected: vm.draft.goal == goal) {
                            vm.draft.goal = goal
                        }
                    }
                }

                SectionLabel("Experience").padding(.top, WTSpace.xs)
                FilterChips(options: ExperienceLevel.allCases, selection: $vm.draft.experience) { $0.title }

                SectionLabel("Time per workout").padding(.top, WTSpace.xs)
                FilterChips(options: RecommendationPreferences.sessionLengths, selection: $vm.draft.sessionMinutes) {
                    "\($0) min"
                }

                SectionLabel("Available equipment").padding(.top, WTSpace.xs)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .leading)], spacing: 0) {
                    ForEach(Equipment.allCases) { item in
                        CheckRow(title: item.title, isChecked: vm.draft.equipment.contains(item)) {
                            vm.toggle(item)
                        }
                    }
                }
                if !vm.isValid {
                    Text("Pick at least one so we can build a workout.")
                        .font(.footnote).foregroundStyle(WTColor.error)
                }

                SectionLabel("Wellness interests").padding(.top, WTSpace.xs)
                FlowLayout(spacing: 8) {
                    ForEach(WellnessInterest.allCases) { interest in
                        SelectableChip(title: interest.title, isSelected: vm.draft.interests.contains(interest)) {
                            vm.toggle(interest)
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Preferences", isEnabled: vm.isValid) {
                    if vm.save(into: recommendations) {
                        router.confirm("Preferences saved")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel") { router.pop() }
            }
        }
    }
}
