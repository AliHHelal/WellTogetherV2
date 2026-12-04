import SwiftUI

// Nutrition Dashboard — Feature 4
// OWNER: Amjad Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 34):
//   The daily nutrition overview with calories and macros against member-set
//   targets. Targets are illustrative values, not dietary prescriptions.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Date header — Shows the day and notes that targets can be reviewed with
//     an assigned advisor.
//   • Calories (1,220 / 2,000 — Shows calories consumed and remaining.
//   • kcal) Macros summary — Shows protein, carbohydrate and fat consumed
//     against targets.
//   • Add Food button — Finds a food to add to a meal → Food Search.
//   • Meal Diary button — Shows today's entries by meal → Meal Diary.
//   • Nutrition History button — Browses previous daily totals → Nutrition
//     History.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct NutritionDashboardView: View {

    var body: some View {
        ScreenPlaceholder(title: "Nutrition Dashboard", feature: "Feature 4", owner: "Amjad Hussain",
                          summary: "The daily nutrition overview with calories and macros against member-set targets. Targets are illustrative values, not dietary prescriptions.")
    }
}
