import SwiftUI

// Create Goal — Feature 3
// OWNER: Ali Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 31):
//   A focused form for a member-defined daily goal. State and validation
//   live in CreateGoalViewModel.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Goals Dashboard; nothing is saved.
//   • Goal name field — Required name for the goal.
//   • Category picker — Chooses the goal category.
//   • Daily target + Unit — Numeric daily target and its unit; validated as
//     a positive number.
//   • Start date — The day the goal starts counting.
//   • Daily reminder toggle — Schedules a local notification (see
//     ReminderScheduler).
//   • Save Goal button — Validates and saves the goal → Goals Dashboard.
//   • Cancel button — Discards the form → Goals Dashboard.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct CreateGoalView: View {

    var body: some View {
        ScreenPlaceholder(title: "Create Goal", feature: "Feature 3", owner: "Ali Hussain",
                          summary: "A focused form for a member-defined daily goal. State and validation live in CreateGoalViewModel.")
    }
}
