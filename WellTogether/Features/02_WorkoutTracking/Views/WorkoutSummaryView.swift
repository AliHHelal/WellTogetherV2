import SwiftUI

// Workout Summary — Feature 2
// OWNER: Amjad Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 28):
//   A review screen before saving. Session volume is the sum of completed sets
//   (sets × repetitions × load).
//
// UI elements → what they do:
//   • Header / Back — Returns to the active session → Active Workout.
//   • Session header — Shows the workout name, date and duration.
//   • Completed totals — Shows exercises, sets, repetitions and total volume
//     in kg.
//   • Per-exercise breakdown — Lists sets, repetitions, load and volume for
//     each exercise.
//   • Session note (optional) — Adds a private note before saving.
//   • Save Workout button — Saves the session once; weekly sessions update and
//     it appears in history → Workout History.
//   • Edit Sets link — Returns to the set entries without saving → Active
//     Workout.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct WorkoutSummaryView: View {
    let sessionID: String?

    var body: some View {
        ScreenPlaceholder(title: "Workout Summary", feature: "Feature 2", owner: "Amjad Hussain",
                          summary: "A review screen before saving. Session volume is the sum of completed sets (sets × repetitions × load).")
    }
}
