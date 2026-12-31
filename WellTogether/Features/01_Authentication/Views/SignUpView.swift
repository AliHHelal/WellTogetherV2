import SwiftUI

// Sign Up — Feature 1
// OWNER: Ali Hussain
// Design: Figma "Sign Up" and "Sign Up (passwords do not match)".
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

/// The sign-up screen.
struct SignUpView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var vm = SignUpViewModel()

    var body: some View {
        WTScreen(title: "Sign Up", subtitle: "Create your member account.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if let banner = vm.bannerError {
                    InlineMessage(text: banner, kind: .error)
                }

                WTTextField(title: "Display name", text: $vm.displayName, prompt: "Alex Morgan",
                            capitalization: .words, error: vm.nameError)
                    .textContentType(.name)

                WTTextField(title: "Email", text: $vm.email, prompt: "you@example.com",
                            keyboard: .emailAddress, capitalization: .never, error: vm.emailError)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                    .onChange(of: vm.email) { _, _ in vm.emailChanged() }

                WTSecureField(title: "Password", text: $vm.password, prompt: "At least 8 characters",
                              error: vm.passwordError)
                    .textContentType(.newPassword)
                Text(AuthValidation.passwordHint).font(.footnote).foregroundStyle(WTColor.textSecondary)

                WTSecureField(title: "Confirm password", text: $vm.confirmPassword, prompt: "Re-enter your password",
                              error: vm.confirmError)
                    .textContentType(.newPassword)

                WTCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        CheckRow(title: "I accept the terms and privacy notice", isChecked: vm.acceptedTerms) {
                            vm.toggleConsent()
                        }
                        .accessibilityLabel("I accept the terms and privacy notice")
                        .accessibilityValue(vm.acceptedTerms ? "Checked" : "Not checked")
                        if let consent = vm.consentError {
                            Text(consent).font(.footnote).foregroundStyle(WTColor.error)
                        }
                    }
                }

                Text("Public sign-up always creates a member account. Coach, advisor and admin access is assigned by the WellTogether team.")
                    .font(.footnote)
                    .foregroundStyle(WTColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: vm.isSubmitting ? "Creating account…" : "Create Member Account", isEnabled: !vm.isSubmitting) {
                    Task {
                        if await vm.submit(session: session) {
                            router.push(.auth(.fitnessGoalOnboarding))
                        }
                    }
                }
                LinkButton(title: "Already have an account? Login") {
                    router.popTo(.auth(.login))
                }
            }
        }
        .wtBackPill("Welcome")
    }
}
