import SwiftUI

// Challenge Results — Feature 5
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 44):
//   The completed state of a challenge with final standings and the member's
//   result.
//
// UI elements → what they do:
//   • Header / Back — Returns to the challenge → Challenge Details.
//   • Completed header — Shows the name, final dates and "Completed" status.
//   • Final standings — Lists the final rank and total for each participant.
//   • Your final progress — Shows whether the target was met and the member's
//     rank.
//   • Participation result — Summarises how many participants reached the
//     target.
//   • Share Results button — Pre-fills a result post → Create Post.
//   • Back to Challenges button — Returns to the list with this challenge
//     under Completed → Challenges Dashboard.
//   • Feature: Community Groups —
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ChallengeResultsView: View {
    let challengeID: String

    var body: some View {
        ScreenPlaceholder(title: "Challenge Results", feature: "Feature 5", owner: "Hussain",
                          summary: "The completed state of a challenge with final standings and the member's result.")
    }
}
