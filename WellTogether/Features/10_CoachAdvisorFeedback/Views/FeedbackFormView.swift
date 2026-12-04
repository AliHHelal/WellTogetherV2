import SwiftUI

// Feedback Form — Feature 10
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 65):
//   A context-preserving feedback composer. The advisor variant replaces both
//   the category and the content and never widens the coach's access.
//
// UI elements → what they do:
//   • Header / Back — Returns to the member's progress → Member Progress.
//   • To / From header — Shows the recipient member and the sending role.
//   • Context line — Shows the data type and date the feedback is about.
//   • Feedback category — Coach categories only; the advisor context offers
//     nutrition, hydration and sleep categories.
//   • Subject — A clear feedback title.
//   • Guidance — Role-appropriate guidance; no nutrition or medical advice in
//     coach context.
//   • Visible to member note — Explains the recipient and visibility before
//     sending.
//   • Send Feedback button — Saves the role-tagged message and shows a sent
//     confirmation → Feedback Form (sent state).
//   • Cancel button — Discards the unsent message → Member Progress.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct FeedbackFormView: View {
    let memberID: String
    let context: StaffContext

    var body: some View {
        ScreenPlaceholder(title: "Feedback Form", feature: "Feature 10", owner: "Sayed Hadi",
                          summary: "A context-preserving feedback composer. The advisor variant replaces both the category and the content and never widens the coach's access.")
    }
}
