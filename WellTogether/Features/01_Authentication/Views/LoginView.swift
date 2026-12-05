import SwiftUI

// Login — Feature 1
// OWNER: Sayed Hadi
// Design: Figma "Login", "Login (Fitness Coach / Advisor / Admin)" and "Login (error)".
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

struct LoginView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router
    @State private var vm = LoginViewModel()

    var body: some View {
        WTScreen(title: "Login", subtitle: "Welcome back. Sign in to continue.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if let error = vm.credentialsError {
                    InlineMessage(text: error, kind: .error)
                        .accessibilityAddTraits(.isStaticText)
                }

                WTTextField(title: "Email", text: $vm.email, prompt: "you@example.com",
                            keyboard: .emailAddress, capitalization: .never, error: vm.emailError)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                    .submitLabel(.next)

                WTSecureField(title: "Password", text: $vm.password, prompt: "Your password", error: vm.passwordError)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit { submit() }

                rolePreview
            }
            .onChange(of: vm.email) { _, _ in vm.fieldsChanged() }
            .onChange(of: vm.password) { _, _ in vm.fieldsChanged() }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: vm.isSubmitting ? "Signing in…" : "Login", isEnabled: !vm.isSubmitting) { submit() }
                HStack(spacing: 0) {
                    LinkButton(title: "Forgot Password?") { router.push(.auth(.forgotPassword)) }
                    LinkButton(title: "New here? Sign Up") { router.push(.auth(.signUp)) }
                }
            }
        }
        .wtBackPill("Welcome")
    }

    // MARK: Role preview

    private var rolePreview: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Assigned role (routing preview)").wtSectionLabel()
                FlowLayout(spacing: 8) {
                    ForEach(UserRole.allCases) { role in
                        SelectableChip(title: shortTitle(role), isSelected: vm.previewRole == role) {
                            vm.pickDemoRole(role)
                        }
                        .accessibilityHint("Fills in the \(role.title.lowercased()) demo email")
                    }
                }
                Text(description(of: vm.previewRole))
                    .font(.footnote)
                    .foregroundStyle(WTColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("The preview never grants access. Your role always comes from your account.")
                    .font(.caption)
                    .foregroundStyle(WTColor.textMuted)
            }
        }
    }

    private func shortTitle(_ role: UserRole) -> String {
        role == .advisor ? "Advisor" : role.title
    }

    private func description(of role: UserRole) -> String {
        switch role {
        case .member: return "Member: track workouts, wellness and meals."
        case .fitnessCoach: return "Fitness Coach: assigned members' training data only."
        case .advisor: return "Advisor: assigned members' nutrition and wellness only."
        case .admin: return "Admin: moderation, accounts and audit history."
        }
    }

    // MARK: Submit

    private func submit() {
        guard !vm.isSubmitting else { return }
        Task {
            let outcome = await vm.submit(session: session, profile: profile)
            // `.signedIn`: RootView switches to the role's dashboard. nil: the errors stay on screen.
            if outcome == .needsOnboarding {
                router.push(.auth(.fitnessGoalOnboarding))
            }
        }
    }
}
