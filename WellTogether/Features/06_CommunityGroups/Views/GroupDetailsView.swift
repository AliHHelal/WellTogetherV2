import SwiftUI

// Group Details — Feature 6
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 46):
//   Pre-join information. About, privacy, guidelines and member count appear
//   before the join action.
//
// UI elements → what they do:
//   • Header / Back — Returns to discovery → Community Discovery.
//   • Group header — Shows the name, privacy, category and member count.
//   • About this group — Describes the purpose of the community.
//   • Community guidelines — Participation expectations to read before
//     joining.
//   • Members list link — Browses the public member list → Group Members.
//   • Join Group button — Joins a public group and opens its discussion →
//     Group Feed.
//   • Back to Discovery link — Leaves without joining → Community Discovery.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct GroupDetailsView: View {
    let groupID: String

    var body: some View {
        ScreenPlaceholder(title: "Group Details", feature: "Feature 6", owner: "Hussain",
                          summary: "Pre-join information. About, privacy, guidelines and member count appear before the join action.")
    }
}
