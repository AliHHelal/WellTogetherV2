import SwiftUI

// Challenge Details — Feature 5
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 42):
//   An active challenge snapshot showing the member's own progress and the
//   overall participant list.
//
// UI elements → what they do:
//   • Header / Back — Returns to the list → Challenges Dashboard.
//   • Challenge header — Shows the name, type, dates, day count and per-person
//     target.
//   • Your progress — Shows the member's total against the target and the
//     amount remaining.
//   • Participants list — Shows accepted participants; pending invitations do
//     not enter rankings.
//   • View Leaderboard button — Compares totals and rank → Challenge
//     Leaderboard.
//   • Invite More Friends — Reopens the picker for the existing challenge →
//     Invite Friends.
//   • button View Results (completed — Opens the later completed state →
//     Challenge Results.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ChallengeDetailsView: View {
    let challengeID: String

    var body: some View {
        ScreenPlaceholder(title: "Challenge Details", feature: "Feature 5", owner: "Hussain",
                          summary: "An active challenge snapshot showing the member's own progress and the overall participant list.")
    }
}
