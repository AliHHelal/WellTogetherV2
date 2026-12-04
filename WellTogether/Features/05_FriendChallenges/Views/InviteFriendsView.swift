import SwiftUI

// Invite Friends — Feature 5
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 41):
//   A friend picker for the challenge draft. Invited friends must accept
//   before they appear as participants.
//
// UI elements → what they do:
//   • Header / Back — Returns to the draft → Create Challenge.
//   • Draft summary — Shows the challenge name, target, dates and host.
//   • Search friends field — Filters existing friends by display name.
//   • Friend rows with — Toggle invitation recipients in place.
//   • checkboxes Selected count — Explains that friends must accept to join.
//   • Create & Send Invites — Publishes the challenge and sends invitations →
//     Challenge Details.
//   • button Cancel button — Discards the draft and unsent invitations →
//     Challenges Dashboard.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct InviteFriendsView: View {
    let challengeID: String?

    var body: some View {
        ScreenPlaceholder(title: "Invite Friends", feature: "Feature 5", owner: "Hussain",
                          summary: "A friend picker for the challenge draft. Invited friends must accept before they appear as participants.")
    }
}
