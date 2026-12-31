import SwiftUI

// Welcome — Feature 1
// OWNER: Ali Hussain
// Design: Figma "Welcome_Sayed_202401416".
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

/// The first screen for someone who is not signed in.
struct WelcomeView: View {
    @Environment(Router.self) private var router

    var body: some View {
        WTScreen(title: "WellTogether", subtitle: "Social Fitness & Wellness Platform") {
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
        } content: {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                Text("Build healthier habits together")
                    .wtHeading()
                    .padding(.top, WTSpace.s)

                valueStatement(symbol: "flame.fill", tint: WTColor.orange,
                               title: "Build healthier habits together",
                               text: "Track workouts, everyday wellness and meals. Connect with friends and qualified support.")
                valueStatement(symbol: "target", tint: WTColor.lime,
                               title: "One place for your progress",
                               text: "Workout logging • Wellness goals • Nutrition diary • Social support")

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(WTColor.violet)
                        .accessibilityHidden(true)
                    Text("Coach, advisor and admin access is assigned. New public accounts are always members.")
                        .font(.footnote)
                        .foregroundStyle(WTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, WTSpace.s)
                .accessibilityElement(children: .combine)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Login") { router.push(.auth(.login)) }
                    .accessibilityHint("Sign in to an existing account")
                SecondaryButton(title: "Sign Up") { router.push(.auth(.signUp)) }
                    .accessibilityHint("Create a new member account")
            }
        }
        .wtBackPillIfPushed("Back", route: .auth(.welcome))
    }

    /// One card that explains a benefit of the app.
    private func valueStatement(symbol: String, tint: Color, title: String, text: String) -> some View {
        WTCard {
            HStack(alignment: .top, spacing: 14) {
                IconTile(systemName: symbol, tint: tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                    Text(text).wtSecondaryText().fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
