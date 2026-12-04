import SwiftUI

// Forgot Password — Feature 1
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 21):
//   A focused recovery request. A neutral success message avoids revealing
//   whether an email address belongs to an account.
//
// UI elements → what they do:
//   • Header / Back — Returns to Login → Login.
//   • Reset your password text — Explains that reset instructions are sent if
//     the account exists.
//   • Email address field — Enter a valid email address for the reset request.
//   • Send Reset Instructions button — Shows the "Check your email"
//     confirmation state → Forgot Password (sent state).
//   • Return to Login button — Goes back to sign-in → Login.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ForgotPasswordView: View {

    var body: some View {
        ScreenPlaceholder(title: "Forgot Password", feature: "Feature 1", owner: "Sayed Hadi",
                          summary: "A focused recovery request. A neutral success message avoids revealing whether an email address belongs to an account.")
    }
}
