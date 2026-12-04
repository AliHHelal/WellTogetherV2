import SwiftUI

// Challenge Leaderboard — Feature 5
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 43):
//   Transparent rankings based on cumulative totals, with the current member
//   identified.
//
// UI elements → what they do:
//   • Header / Back — Returns to the challenge → Challenge Details.
//   • Snapshot header — Shows the date, challenge day and participant count.
//   • Leaderboard rows — Show rank, name and total; selecting a name opens
//     that member → Public User Profile (own row → My Profile).
//   • Ranking rule note — Explains that the highest total ranks first and ties
//     share a rank.
//   • Back to Challenge button — Returns to the overview → Challenge Details.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ChallengeLeaderboardView: View {
    let challengeID: String

    var body: some View {
        ScreenPlaceholder(title: "Challenge Leaderboard", feature: "Feature 5", owner: "Hussain",
                          summary: "Transparent rankings based on cumulative totals, with the current member identified.")
    }
}
