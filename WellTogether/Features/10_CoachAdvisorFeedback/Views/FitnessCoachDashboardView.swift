import SwiftUI

// Fitness Coach Dashboard — Feature 10
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 62):
//   An overview of assigned members' training. Coaches see workout progress
//   and training feedback only, never meal diaries or private wellness check-
//   ins.
//
// UI elements → what they do:
//   • Header / Back — Returns to Login → Login.
//   • Workspace header — Shows the role, "Assigned members only" and training
//     context.
//   • Today's overview — Shows assigned members and training reviews due.
//   • Search assigned members — Filters only members assigned to this coach.
//   • Member rows — Open the member's permitted training data → Member
//     Progress (coach context).
//   • Review Training button — Reviews workout adherence before sending
//     guidance → Member Progress (coach context).
//   • Log Out button — Ends the role session → Login.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct FitnessCoachDashboardView: View {

    var body: some View {
        ScreenPlaceholder(title: "Fitness Coach Dashboard", feature: "Feature 10", owner: "Sayed Hadi",
                          summary: "An overview of assigned members' training. Coaches see workout progress and training feedback only, never meal diaries or private wellness check-ins.")
    }
}
