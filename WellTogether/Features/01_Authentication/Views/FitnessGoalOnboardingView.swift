import SwiftUI

// Fitness Goal Onboarding — Feature 1
// OWNER: Ali Hussain
// Design: Figma "Fitness Goal Onboarding" (step 1 of 2).
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 22):
//   Step 1 of 2 of onboarding. The member chooses a primary goal, a weekly
//   workout target and optional wellness priorities. Selected choices use
//   grayscale emphasis.
//
// UI elements → what they do:
//   • Header / Back — Returns to Sign Up → Sign Up.
//   • Step indicator (1 of 2) — Shows progress through onboarding.
//   • Primary fitness goal — Choose one: Build strength, Improve fitness, Stay
//     active or Support wellbeing.
//   • Weekly workout target — Sets the number of sessions per week, used on
//     Home and the Workout Dashboard.
//   • Wellness priorities — Optional interests: Hydration, Sleep, Mood.
//   • Continue button — Keeps the choices and opens step 2 → Experience Level
//     Selection.
//   • Cancel setup link — Leaves onboarding without completing setup →
//     Welcome.

/// The first onboarding screen.
struct FitnessGoalOnboardingView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var vm = FitnessGoalOnboardingViewModel(draft: OnboardingDraft())
    @State private var didLoad = false

    var body: some View {
        WTScreen(title: "Your Goal",
                 subtitle: "Choose what you want to work toward. You can change this later in your profile.") {
            VStack(alignment: .leading, spacing: WTSpace.l) {
                StepIndicator(step: 1, total: 2)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Primary fitness goal").wtSectionLabel()
                    ForEach(FitnessGoal.allCases) { goal in
                        ChoiceRow(title: goal.title, isSelected: vm.draft.goal == goal) {
                            vm.selectGoal(goal, session: session)
                        }
                    }
                    if let error = vm.goalError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly workout target").wtSectionLabel()
                    FormRow(title: "\(vm.draft.weeklyTarget) per week") {
                        Stepper("Weekly workout target",
                                value: Binding(get: { vm.draft.weeklyTarget },
                                               set: { vm.setWeeklyTarget($0, session: session) }),
                                in: FitnessGoalOnboardingViewModel.minTarget...FitnessGoalOnboardingViewModel.maxTarget)
                            .labelsHidden()
                            .accessibilityLabel("Weekly workout target")
                            .accessibilityValue("\(vm.draft.weeklyTarget) workouts per week")
                    }
                    Text("Used on Home and the Workout Dashboard. At least 1 session a week.")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Wellness priorities (optional)").wtSectionLabel()
                    WTCard(padding: 10) {
                        VStack(spacing: 0) {
                            ForEach(WellnessPriority.allCases) { priority in
                                CheckRow(title: priority.title, isChecked: vm.draft.priorities.contains(priority)) {
                                    vm.togglePriority(priority, session: session)
                                }
                            }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Continue") {
                    if vm.continueTapped(session: session) {
                        router.push(.auth(.experienceLevelSelection))
                    }
                }
                LinkButton(title: "Cancel setup") {
                    session.cancelOnboarding()
                    router.popToRoot()   // back to Welcome
                }
            }
        }
        .wtBackPill(router.authPath.contains(.auth(.signUp)) ? "Sign Up" : "Login")
        .onAppear {
            // Keep step 1's choices when coming back from step 2 (they live on the session).
            if !didLoad || vm.draft != session.onboardingDraft {
                vm.reload(from: session)
                didLoad = true
            }
        }
    }
}
