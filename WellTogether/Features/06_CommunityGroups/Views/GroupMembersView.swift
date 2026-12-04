import SwiftUI

// Group Members — Feature 6
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 49):
//   The member list of a group. Host and member labels make authority clear.
//
// UI elements → what they do:
//   • Header / Back — Returns to the feed → Group Feed.
//   • Group header — Shows the name, member count and privacy.
//   • Search members field — Filters the member list in place.
//   • Member rows — Show name and role label (Host or member); opening one →
//     Public User Profile (own row → My Profile).
//   • Return to Discussion — Returns to the feed → Group Feed.
//   • Feature: Progress Sharing — & Friends
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct GroupMembersView: View {
    let groupID: String

    var body: some View {
        ScreenPlaceholder(title: "Group Members", feature: "Feature 6", owner: "Hussain",
                          summary: "The member list of a group. Host and member labels make authority clear.")
    }
}
