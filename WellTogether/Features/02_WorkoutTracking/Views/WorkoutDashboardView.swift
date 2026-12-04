import SwiftUI

// Workout Dashboard — Feature 2
// OWNER: Amjad Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 24):
//   The entry point to workout tracking. It shows today's scheduled session,
//   weekly progress towards the target and quick routes to the exercise
//   library and history.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Today card — Shows the scheduled beginner strength session for the day.
//   • Start Workout button — Starts building today's session → Exercise
//     Library.
//   • Weekly activity (1 / 3 — Tracks progress towards the weekly target of
//     three sessions.
//   • sessions) Recent session row — Opens a previous session in read-only
//     mode → Workout Summary (saved session).
//   • View all history link — Opens the workout log → Workout History.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct WorkoutDashboardView: View {

    var body: some View {
        ScreenPlaceholder(title: "Workout Dashboard", feature: "Feature 2", owner: "Amjad Hussain",
                          summary: "The entry point to workout tracking. It shows today's scheduled session, weekly progress towards the target and quick routes to the exercise library and history.")
    }
}
