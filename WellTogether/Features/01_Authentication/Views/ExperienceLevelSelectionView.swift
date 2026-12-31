import SwiftUI

// Experience Level Selection — Feature 1
// OWNER: Ali Hussain
// Design: Figma "Experience Level Selection" and "(select a level)" (step 2 of 2).
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 23):
//   Step 2 of 2. The member selects a training experience level before the
//   dashboard opens. No health or performance guarantees are implied. A static
//   alternate state shows the "Select a level" validation message.
//
// UI elements → what they do:
//   • Header / Back — Returns to step 1 → Fitness Goal Onboarding.
//   • Step indicator (2 of 2) — Shows progress through onboarding.
//   • Training experience — Choose Beginner, Intermediate or Advanced to adapt
//     workout suggestions.
//   • Your starting plan — Reviews the goal, weekly target and wellness
//     priorities from step 1.
//   • summary Complete Setup button — Saves onboarding preferences and opens
//     the member Home tab → Home Dashboard.
//   • Change fitness goal link — Returns to step 1 while keeping selections →
//     Fitness Goal Onboarding.
//   • Feature: Workout Tracking —

/// The second onboarding screen.
struct ExperienceLevelSelectionView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router
    @State private var vm = ExperienceLevelViewModel(selected: nil)
    @State private var didLoad = false

    var body: some View {
        let draft = session.onboardingDraft

        WTScreen(title: "Your Level", subtitle: "Choose the level closest to your current experience.") {
            VStack(alignment: .leading, spacing: WTSpace.l) {
                if vm.levelError != nil {
                    InlineMessage(text: ExperienceLevelViewModel.selectLevelMessage, kind: .error)
                }
                if let error = vm.saveError {
                    InlineMessage(text: error, kind: .error)
                }
                if let goalError = vm.missingGoalError(session: session) {
                    InlineMessage(text: goalError, kind: .warning)
                }

                StepIndicator(step: 2, total: 2)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Training experience").wtSectionLabel()
                    ForEach(ExperienceLevel.allCases) { level in
                        ChoiceRow(title: level.title,
                                  detail: ExperienceLevelViewModel.detail(for: level),
                                  isSelected: vm.selected == level) {
                            vm.select(level, session: session)
                        }
                    }
                    if let error = vm.levelError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your starting plan").wtSectionLabel()
                        Text(ExperienceLevelViewModel.planLine(draft))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(WTColor.textPrimary)
                        Text(ExperienceLevelViewModel.prioritiesLine(draft)).wtSecondaryText()
                        if let level = vm.selected {
                            Text("\(level.title) level").wtSecondaryText()
                        }
                        Text("Suggestions adapt to your level. No health or performance results are guaranteed.")
                            .font(.caption).foregroundStyle(WTColor.textMuted)
                            .padding(.top, 2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: vm.isSaving ? "Saving…" : "Complete Setup", isEnabled: !vm.isSaving) {
                    let wasSignedIn = session.isSignedIn   // only when opened from the Developer menu
                    Task {
                        if await vm.complete(session: session, profile: profile), wasSignedIn {
                            router.popToRoot()
                        }
                    }
                    // Otherwise RootView switches to the member Home tab.
                }
                LinkButton(title: "Change fitness goal") { router.pop() }
            }
        }
        .wtBackPill("Fitness Goal Onboarding")
        .onAppear {
            if !didLoad {
                vm = ExperienceLevelViewModel(selected: session.onboardingDraft.experience)
                didLoad = true
            }
        }
    }
}
