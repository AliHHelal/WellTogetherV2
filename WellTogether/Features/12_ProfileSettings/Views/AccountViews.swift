import SwiftUI

// Account, Change Email, Change Password, Delete Account — Account, Profile & Analytics (Sprint 4)
// OWNER: Ali Hussain

/// The screen with the account options.
struct AccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router

    var body: some View {
        WTScreen(title: "Account") {
            WTCard {
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel("Signed in as")
                    Text(session.currentEmail ?? profile.profile.email)
                        .font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    Text("You stay logged in on this device until you log out.").wtSecondaryText()
                }
            }
            if session.canManageAccount {
                NavRow(systemImage: "envelope.fill", tint: WTColor.blue, title: "Change Email",
                       subtitle: "You log in with this address") { router.push(.shared(.changeEmail)) }
                NavRow(systemImage: "key.fill", tint: WTColor.violet, title: "Change Password",
                       subtitle: AuthValidation.passwordHint) { router.push(.shared(.changePassword)) }
                NavRow(systemImage: "trash.fill", tint: WTColor.error, title: "Delete Account",
                       subtitle: "Removes your account and logs") { router.push(.shared(.deleteAccount)) }
            } else {
                InlineMessage(text: "This is a shared demo account, so its email and password can't be changed and it can't be deleted. Sign up for your own account to use these settings.", kind: .info)
            }
            LinkButton(title: "Forgot your password?") { router.push(.auth(.forgotPassword)) }
        }
        .wtBackPill("Settings")
    }
}

/// The screen for changing the email.
struct ChangeEmailView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router
    @State private var vm = ChangeEmailViewModel()

    var body: some View {
        WTScreen(title: "Change Email") {
            if let message = vm.doneMessage {
                InlineMessage(text: message, kind: .success)
            } else {
                if let error = vm.error { InlineMessage(text: error, kind: .error) }
                WTTextField(title: "New email", text: $vm.newEmail, prompt: "you@example.com",
                            keyboard: .emailAddress, capitalization: .never)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                WTSecureField(title: "Current password", text: $vm.password, prompt: "Your password")
                    .textContentType(.password)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if vm.isDone {
                    PrimaryButton(title: "Done") { router.pop() }
                } else {
                    PrimaryButton(title: vm.isSaving ? "Saving…" : "Save Email",
                                  isEnabled: !vm.isSaving && !vm.newEmail.isEmpty && !vm.password.isEmpty) {
                        Task { await vm.save(session: session, profile: profile) }
                    }
                    LinkButton(title: "Cancel") { router.pop() }
                }
            }
        }
        .wtBackPill("Account")
    }
}

/// The screen for changing the password.
struct ChangePasswordView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var vm = ChangePasswordViewModel()

    var body: some View {
        WTScreen(title: "Change Password") {
            if vm.isDone {
                InlineMessage(text: "Your password was changed.", kind: .success)
            } else {
                if let error = vm.error { InlineMessage(text: error, kind: .error) }
                WTSecureField(title: "Current password", text: $vm.current, prompt: "Your password")
                    .textContentType(.password)
                WTSecureField(title: "New password", text: $vm.new, prompt: "At least 8 characters")
                    .textContentType(.newPassword)
                Text(AuthValidation.passwordHint).font(.footnote).foregroundStyle(WTColor.textSecondary)
                WTSecureField(title: "Confirm new password", text: $vm.confirm, prompt: "Re-enter the new password")
                    .textContentType(.newPassword)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if vm.isDone {
                    PrimaryButton(title: "Done") { router.pop() }
                } else {
                    PrimaryButton(title: vm.isSaving ? "Saving…" : "Save Password",
                                  isEnabled: !vm.isSaving && !vm.current.isEmpty && !vm.new.isEmpty && !vm.confirm.isEmpty) {
                        Task { await vm.save(session: session) }
                    }
                    LinkButton(title: "Cancel") { router.pop() }
                }
            }
        }
        .wtBackPill("Account")
    }
}

/// The screen for deleting the account.
struct DeleteAccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var vm = DeleteAccountViewModel()

    var body: some View {
        WTScreen(title: "Delete Account") {
            InlineMessage(text: "This deletes your account and everything saved in it: workouts, meals, goals, check-ins, posts, friends, challenges, badges and settings. It can't be undone.", kind: .warning)
            Text("Records of moderation decisions are kept so that suspensions still apply.").wtSecondaryText()
            if let error = vm.error { InlineMessage(text: error, kind: .error) }
            if vm.isWorking { ProgressView("Please wait…").frame(maxWidth: .infinity) }
            WTSecureField(title: "Current password", text: $vm.password, prompt: "Your password")
                .textContentType(.password)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                DestructiveButton(title: "Delete My Account", systemImage: "trash") {
                    Task { await vm.review(session: session) }
                }
                .disabled(vm.isWorking)
                LinkButton(title: "Keep My Account") { router.pop() }
            }
        }
        .overlay {
            if vm.isConfirming {
                WTConfirmDialog(title: "Delete your account?",
                                message: "Your account and all your logs are deleted now. This can't be undone.",
                                confirmTitle: "Delete Forever",
                                cancelTitle: "Keep My Account",
                                onConfirm: { Task { await vm.delete(session: session) } },
                                onCancel: { vm.cancel() })
            }
        }
        .wtBackPill("Account")
    }
}
