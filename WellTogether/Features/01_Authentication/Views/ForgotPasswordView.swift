import SwiftUI

// Forgot Password — Feature 1
// OWNER: Ali Hussain
// Design: Figma "Forgot Password" and "Forgot Password (sent)".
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

/// The forgot password screen.
struct ForgotPasswordView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var vm = ForgotPasswordViewModel()

    /// Account → "Forgot your password?" also opens this screen for a signed-in member.
    private var backTitle: String { session.isSignedIn ? "Account" : "Login" }

    var body: some View {
        WTScreen(title: "Forgot Password") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if let email = vm.sentTo {
                    ConfirmationHeader(
                        systemImage: "envelope.fill",
                        title: "Check your email",
                        message: "If an account exists for \(email), we have sent reset instructions. For your privacy we never confirm whether an address is registered.")
                    LinkButton(title: "Use a different email") { vm.reset() }
                } else {
                    if let error = vm.submitError { InlineMessage(text: error, kind: .error) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Reset your password").wtHeading()
                        Text("Enter your email. If an account exists, we will send reset instructions.")
                            .wtSecondaryText()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    WTTextField(title: "Email address", text: $vm.email, prompt: "you@example.com",
                                keyboard: .emailAddress, capitalization: .never, error: vm.emailError)
                        .textContentType(.username)
                        .autocorrectionDisabled()
                        .submitLabel(.send)
                        .onSubmit { Task { await vm.submit(session: session) } }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if vm.sentTo == nil {
                    PrimaryButton(title: vm.isSubmitting ? "Sending…" : "Send Reset Instructions",
                                  isEnabled: !vm.isSubmitting) {
                        Task { await vm.submit(session: session) }
                    }
                    SecondaryButton(title: session.isSignedIn ? "Back to Account" : "Return to Login") { returnBack() }
                } else {
                    PrimaryButton(title: session.isSignedIn ? "Back to Account" : "Return to Login") { returnBack() }
                }
            }
        }
        .wtBackPill(backTitle)
    }

    /// Returns to Settings for a signed-in user, and to Login for everyone else.
    private func returnBack() {
        if session.isSignedIn {
            router.pop()
        } else {
            router.popTo(.auth(.login))
        }
    }
}
