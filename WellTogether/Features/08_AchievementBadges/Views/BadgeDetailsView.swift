import SwiftUI

// Badge Details — Feature 8
// OWNER: Ali Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 56):
//   An unlocked badge with its condition, earned date and a share route. A
//   locked badge shows how incomplete conditions appear.
//
// UI elements → what they do:
//   • Header / Back — Returns to Achievements.
//   • How to earn — The exact rule for the badge.
//   • Condition status — Earned date, or progress toward the condition when
//     locked.
//   • Share Achievement button — Pre-fills a post → Create Post (Feature
//     7).
//   • View Earned History button → Achievement History.
//   • Back to Achievements button → Achievements Dashboard.
//   • Badge not found state — Shown when badgeID does not match a badge.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct BadgeDetailsView: View {
    let badgeID: String

    var body: some View {
        ScreenPlaceholder(title: "Badge Details", feature: "Feature 8", owner: "Ali Hussain",
                          summary: "An unlocked badge with its condition, earned date and a share route. A locked badge shows how incomplete conditions appear.")
    }
}
