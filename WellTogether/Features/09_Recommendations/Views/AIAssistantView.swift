import SwiftUI

// AI Wellness Assistant — Feature 9
// OWNER: Ali Hussain & Amjad Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 61):
//   A chat-style screen with general, non-medical guidance. It is wired to
//   AssistantService (RecommendationModels.swift); the prototype uses
//   MockAssistantService, so NO live AI service, key or cost is involved.
//
// UI elements → what they do:
//   • Header / Back — Returns to Recommendations.
//   • Message list — User and assistant bubbles; a typing indicator while
//     thinking.
//   • Message field — 'Ask a general question (no health details)'.
//   • Send button — Sends the message to AssistantService.
//   • Back to Recommendations button → Recommendations Dashboard.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct AIAssistantView: View {
    let contextID: String?

    var body: some View {
        ScreenPlaceholder(title: "AI Wellness Assistant", feature: "Feature 9", owner: "Ali Hussain & Amjad Hussain",
                          summary: "A chat-style screen with general, non-medical guidance. It is wired to AssistantService (RecommendationModels.swift); the prototype uses MockAssistantService, so NO live AI service, key or cost is involved.")
    }
}
