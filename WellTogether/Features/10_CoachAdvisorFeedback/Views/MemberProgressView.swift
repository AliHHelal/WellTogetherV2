import SwiftUI

// Member Progress — Feature 10
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 64):
//   A shared, role-aware layout. The main view is the coach's training
//   context; the advisor alternate is a mutually exclusive variant, not an
//   extra screen or an access toggle.
//
// UI elements → what they do:
//   • Header / Back — Returns to the assigned role dashboard → Fitness Coach
//     Dashboard / Advisor Dashboard.
//   • Member header — Shows the member name and the role context (Coach view:
//     training data only).
//   • Review period filter — Filters permitted records in place.
//   • Weekly workouts — Shows sessions, minutes and total volume.
//   • summary Latest and previous sessions — Show completed training;
//     nutrition and wellness data are not rendered in coach context.
//   • Write Training Feedback — Carries member and training context into the
//     form → Feedback Form.
//   • button Back to My Dashboard link — Returns to the role dashboard.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct MemberProgressView: View {
    let memberID: String
    let context: StaffContext

    var body: some View {
        ScreenPlaceholder(title: "Member Progress", feature: "Feature 10", owner: "Sayed Hadi",
                          summary: "A shared, role-aware layout. The main view is the coach's training context; the advisor alternate is a mutually exclusive variant, not an extra screen or an access toggle.")
    }
}
