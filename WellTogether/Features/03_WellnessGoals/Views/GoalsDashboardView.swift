import SwiftUI

// Goals Dashboard — Feature 3
// OWNER: Ali Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 30):
//   Daily wellness targets with measurable progress and an entry to the
//   daily check-in. Water, sleep and mood are separate categories, not
//   medical scores.
//
// UI elements → what they do:
//   • Header / Back — Returns to the previous screen.
//   • Today summary — Shows how many active goals are complete today (done
//     / total).
//   • Goal cards (water, sleep, custom) — Each shows today's progress
//     toward its daily target → Goal Progress.
//   • Mood card — Shows the latest self-reported mood, or 'No mood logged
//     yet'.
//   • Starting soon — Lists goals whose start date is in the future.
//   • Daily Wellness Check-In button — Logs today's water, sleep and mood →
//     Daily Check-In.
//   • Create Goal button — Adds a member-defined daily goal → Create Goal.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct GoalsDashboardView: View {

    var body: some View {
        ScreenPlaceholder(title: "Goals Dashboard", feature: "Feature 3", owner: "Ali Hussain",
                          summary: "Daily wellness targets with measurable progress and an entry to the daily check-in. Water, sleep and mood are separate categories, not medical scores.")
    }
}
