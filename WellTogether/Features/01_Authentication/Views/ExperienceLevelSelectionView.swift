import SwiftUI

// Experience Level Selection — Feature 1
// OWNER: Sayed Hadi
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
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ExperienceLevelSelectionView: View {

    var body: some View {
        ScreenPlaceholder(title: "Experience Level Selection", feature: "Feature 1", owner: "Sayed Hadi",
                          summary: "Step 2 of 2. The member selects a training experience level before the dashboard opens. No health or performance guarantees are implied. A static alternate state shows the 'Select a level' validation message.")
    }
}
