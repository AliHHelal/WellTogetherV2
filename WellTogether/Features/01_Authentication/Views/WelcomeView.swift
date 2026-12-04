import SwiftUI

// Welcome — Feature 1
// OWNER: Sayed Hadi
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 18):
//   The public entry screen. It shows the app name, a short value statement
//   and two clear paths: Login for existing members and Sign Up for new
//   members. Text-led layout with no clutter.
//
// UI elements → what they do:
//   • Header — Entry point of the app, so there is no back destination.
//   • WellTogether title and — Shows the app name and its promise: "Build
//     healthier habits together".
//   • tagline Value statement — Summarises what the app offers: workout
//     logging, wellness goals, nutrition diary and social support.
//   • Login button — Opens the sign-in form for existing accounts → Login.
//   • Sign Up button — Opens new-member registration → Sign Up.
//   • Role-based access note — Explains that coach, advisor and admin access
//     is assigned and that new public accounts are always members.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct WelcomeView: View {

    var body: some View {
        ScreenPlaceholder(title: "Welcome", feature: "Feature 1", owner: "Sayed Hadi",
                          summary: "The public entry screen. It shows the app name, a short value statement and two clear paths: Login for existing members and Sign Up for new members. Text-led layout with no clutter.")
    }
}
