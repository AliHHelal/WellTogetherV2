import SwiftUI

// Public User Profile — Feature 7
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 53):
//   Another member's public profile. Only public achievements and posts are
//   shown; private workout logs, meal diaries and check-ins are never exposed.
//
// UI elements → what they do:
//   • Header / Back — Returns to the screen that opened it → Social Feed /
//     Challenge Leaderboard / Group Members / Friends List / Search Users.
//   • Avatar — An image placeholder only.
//   • Name and bio — Shows the display name, short biography and public post
//     count.
//   • Connection status button — Follow toggles in place; Add Friend sends a
//     request (pending state); unfriending needs confirmation.
//   • View Shared Posts button — Opens the feed filtered to this member →
//     Social Feed (filtered).
//   • Public achievement — Inspects a public badge without exposing private
//     goal data → Badge Details.
//   • Report User button — Opens a reason dialog in place; Submit → report-
//     sent state, Cancel → profile.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct PublicProfileView: View {
    let userID: String

    var body: some View {
        ScreenPlaceholder(title: "Public User Profile", feature: "Feature 7", owner: "Sayed Hadi",
                          summary: "Another member's public profile. Only public achievements and posts are shown; private workout logs, meal diaries and check-ins are never exposed.")
    }
}
