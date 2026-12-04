import SwiftUI

// Achievements — Feature 8
// OWNER: Ali Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 55):
//   A readable list that separates unlocked badges from progress toward
//   locked ones. Badges are rule-based (see AchievementModels.swift) and
//   always say exactly how they are earned.
//
// UI elements → what they do:
//   • Header / Back — Returns to the previous screen.
//   • Unlocked section — Earned badges with their count → Badge Details.
//   • Locked section — Badges not yet earned with progress toward the
//     condition → Badge Details.
//   • Achievement History button → Achievement History.
//   • Empty state — 'No badges yet' when nothing is earned.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct AchievementsDashboardView: View {

    var body: some View {
        ScreenPlaceholder(title: "Achievements", feature: "Feature 8", owner: "Ali Hussain",
                          summary: "A readable list that separates unlocked badges from progress toward locked ones. Badges are rule-based (see AchievementModels.swift) and always say exactly how they are earned.")
    }
}
