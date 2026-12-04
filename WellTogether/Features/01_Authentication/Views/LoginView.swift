import SwiftUI

// Login — Feature 1
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 19):
//   Email and password sign-in with a routing preview of the assigned role. A
//   first-time member completes onboarding before reaching Home. A static
//   alternate state shows the "incorrect email or password" error.
//
// UI elements → what they do:
//   • Header / Back — Returns to Welcome; no data is submitted → Welcome.
//   • Email field — Enter the registered email address; the format is
//     validated.
//   • Password field — Enter the password; masked by default.
//   • Assigned role (routing preview) — Shows the role assigned to the
//     account; it does not grant or change permissions.
//   • Login button — Authenticates, then routes to the assigned dashboard. A
//     first-time member goes to Fitness Goal Onboarding first → Home Dashboard /
//     Coach / Advisor / Admin dashboard.
//   • Forgot Password? link — Starts the password reset → Forgot Password.
//   • New here? Sign Up link — Opens new-member registration → Sign Up.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct LoginView: View {

    var body: some View {
        ScreenPlaceholder(title: "Login", feature: "Feature 1", owner: "Sayed Hadi",
                          summary: "Email and password sign-in with a routing preview of the assigned role. A first-time member completes onboarding before reaching Home. A static alternate state shows the 'incorrect email or password' error.")
    }
}
