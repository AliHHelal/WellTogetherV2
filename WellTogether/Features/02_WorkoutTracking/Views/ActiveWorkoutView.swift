import SwiftUI

// Active Workout — Feature 2
// OWNER: Amjad Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 27):
//   The session logging screen. Each numbered set has editable load and
//   repetition fields and a completion checkbox. Totals are the sum of
//   completed sets.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Workout Dashboard; no data is submitted →
//     Workout Dashboard.
//   • Session header (30:00 — Shows the workout name, date, number of
//     exercises and elapsed time.
//   • elapsed) Exercise set rows — Edit kg and repetitions for each set and
//     tick completion.
//   • Add Set button — Adds a numbered set to the exercise; totals update only
//     for completed sets.
//   • Rest timer — Timer controls run in place with no change of screen.
//   • Finish Workout button — Reviews duration, sets and volume before saving
//     → Workout Summary.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ActiveWorkoutView: View {

    var body: some View {
        ScreenPlaceholder(title: "Active Workout", feature: "Feature 2", owner: "Amjad Hussain",
                          summary: "The session logging screen. Each numbered set has editable load and repetition fields and a completion checkbox. Totals are the sum of completed sets.")
    }
}
