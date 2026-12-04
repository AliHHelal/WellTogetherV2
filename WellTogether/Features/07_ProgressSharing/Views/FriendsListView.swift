import SwiftUI

// Friends List — Feature 7
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 54):
//   Searchable accepted friendships with routes to people search and pending
//   requests.
//
// UI elements → what they do:
//   • Header / Back — Returns to the feed → Social Feed.
//   • Search friends field — Filters accepted friends locally.
//   • Friend rows — Open that friend's public profile → Public User Profile.
//   • Find People button — Searches members who are not yet friends → Search
//     Users.
//   • Friend Requests (2) button — Reviews, accepts, declines or cancels
//     requests → Friend Requests.
//   • Invite Friends to a Challenge button — Chooses or creates a challenge
//     before sending invites → Challenges Dashboard.
//   • Feature: Achievement Badges —
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct FriendsListView: View {

    var body: some View {
        ScreenPlaceholder(title: "Friends List", feature: "Feature 7", owner: "Sayed Hadi",
                          summary: "Searchable accepted friendships with routes to people search and pending requests.")
    }
}
