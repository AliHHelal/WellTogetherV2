import SwiftUI

// Fitness Goal Onboarding — Feature 1
// OWNER: Sayed Hadi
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
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct FitnessGoalOnboardingView: View {

    var body: some View {
        ScreenPlaceholder(title: "Fitness Goal Onboarding", feature: "Feature 1", owner: "Sayed Hadi",
                          summary: "Step 1 of 2 of onboarding. The member chooses a primary goal, a weekly workout target and optional wellness priorities. Selected choices use grayscale emphasis.")
    }
}
