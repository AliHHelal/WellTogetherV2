import SwiftUI

// Create Post — Feature 7
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 51):
//   A text composer with an optional image placeholder and saved-workout
//   attachment. Group and challenge entry points pre-fill the context but use
//   this same screen.
//
// UI elements → what they do:
//   • Header / Back — Returns to the source screen → Social Feed.
//   • Audience selector — Chooses who can see the post; Group opens a joined-
//     group selector in place.
//   • Post text — The update text; text or one attachment is required.
//   • Optional image — An image placeholder only; no uploaded media in the
//     wireframe.
//   • Add / Remove Image — Adds or removes the image attachment in place.
//   • Attached workout — Chooses or removes a saved workout; private wellness
//     notes are never included.
//   • Publish Post button — Validates and publishes to the chosen audience →
//     Social Feed.
//   • Cancel button — Returns without publishing; confirms discard if edited →
//     Social Feed / Group Feed / Challenge Results.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct CreatePostView: View {
    let draft: PostDraft

    var body: some View {
        ScreenPlaceholder(title: "Create Post", feature: "Feature 7", owner: "Sayed Hadi",
                          summary: "A text composer with an optional image placeholder and saved-workout attachment. Group and challenge entry points pre-fill the context but use this same screen.")
    }
}
