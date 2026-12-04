import SwiftUI

// Sign Up — Feature 1
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 20):
//   Stacked registration inputs, a visible consent checkbox and one clear next
//   step. Public registration only ever creates a Member account. A static
//   alternate state shows the "passwords do not match" validation message.
//
// UI elements → what they do:
//   • Header / Back — Returns to Welcome without saving → Welcome.
//   • Display name — The public name shown on posts and leaderboards.
//   • Email — Used for authentication and password reset.
//   • Password — Creates the password (at least 8 characters).
//   • Confirm password — Re-enter the password; it must match.
//   • Account consent checkbox — Required agreement to the terms and privacy
//     notice.
//   • Create Member Account button — Validates inputs and consent, then starts
//     onboarding → Fitness Goal Onboarding.
//   • Already have an account? — Returns to sign-in → Login.
//   • Login link —
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct SignUpView: View {

    var body: some View {
        ScreenPlaceholder(title: "Sign Up", feature: "Feature 1", owner: "Sayed Hadi",
                          summary: "Stacked registration inputs, a visible consent checkbox and one clear next step. Public registration only ever creates a Member account. A static alternate state shows the 'passwords do not match' validation message.")
    }
}
