import SwiftUI

// Challenges Dashboard — Feature 5
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 39):
//   Active, invited and completed friend challenges in one list.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Challenge view filter — Filters challenges; selecting an invite opens it
//     with Accept / Decline.
//   • Active challenge card (Day — Shows the active challenge and participant
//     progress → Challenge Details.
//   • 4 of 7) Invitation card — Inspect an invitation before accepting or
//     declining → Challenge Details (invitation).
//   • Create Challenge button — Sets up a new challenge → Create Challenge.
//   • Completed challenge card — Opens the final standings → Challenge
//     Results.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ChallengesDashboardView: View {

    var body: some View {
        ScreenPlaceholder(title: "Challenges Dashboard", feature: "Feature 5", owner: "Hussain",
                          summary: "Active, invited and completed friend challenges in one list.")
    }
}
