import SwiftUI

// Exercise Library — Feature 2
// OWNER: Amjad Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 25):
//   A searchable list of exercises with muscle-group filters and visible
//   selection checkboxes. Search and filter changes update the list in place.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Workout Dashboard → Workout Dashboard.
//   • Search exercises field — Filters the list by name; clearing restores all
//     exercises.
//   • Muscle group filter — Filters results by primary muscle group.
//   • Exercise rows with checkboxes — The checkbox selects or deselects the
//     exercise; the name opens its instructions → Exercise Details.
//   • Use Selected Exercises (3) — Creates a session from the chosen exercises
//     → Active Workout.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ExerciseLibraryView: View {

    var body: some View {
        ScreenPlaceholder(title: "Exercise Library", feature: "Feature 2", owner: "Amjad Hussain",
                          summary: "A searchable list of exercises with muscle-group filters and visible selection checkboxes. Search and filter changes update the list in place.")
    }
}
