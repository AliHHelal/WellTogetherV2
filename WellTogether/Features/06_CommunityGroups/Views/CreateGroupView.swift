import SwiftUI

// Create Group — Feature 6
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 48):
//   A new-community form with an explicit privacy choice and guidelines. The
//   creator becomes the group host but gets no platform moderation powers.
//
// UI elements → what they do:
//   • Header / Back — Returns to discovery → Community Discovery.
//   • Group name — A unique, meaningful name.
//   • Description — The purpose of the community.
//   • Category — The discovery category.
//   • Privacy — Public allows immediate joining; private requires host
//     approval.
//   • Group guidelines — Member-facing discussion rules.
//   • Create Group button — Saves the group with the creator as host → Group
//     Details (new group).
//   • Cancel button — Discards the form → Community Discovery.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct CreateGroupView: View {

    var body: some View {
        ScreenPlaceholder(title: "Create Group", feature: "Feature 6", owner: "Hussain",
                          summary: "A new-community form with an explicit privacy choice and guidelines. The creator becomes the group host but gets no platform moderation powers.")
    }
}
