import SwiftUI

// Create Challenge — Feature 5
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 40):
//   A new challenge draft form. The create and invite screens come before the
//   active challenge.
//
// UI elements → what they do:
//   • Header / Back — Returns to the list → Challenges Dashboard.
//   • Challenge name — The visible name of the challenge.
//   • Challenge type — The measured activity (for example total steps).
//   • Target per participant — A positive total for the whole period.
//   • Start / end dates — The challenge duration; the end must follow the
//     start.
//   • Visibility — Restricts who can discover and join.
//   • Next: Invite Friends — Keeps the draft and chooses participants → Invite
//     Friends.
//   • button Cancel button — Discards the draft → Challenges Dashboard.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct CreateChallengeView: View {

    var body: some View {
        ScreenPlaceholder(title: "Create Challenge", feature: "Feature 5", owner: "Hussain",
                          summary: "A new challenge draft form. The create and invite screens come before the active challenge.")
    }
}
