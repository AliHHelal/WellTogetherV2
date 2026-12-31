import SwiftUI

// Settings — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Settings" (24:4146) and "(logout confirm)" (24:4173) · design document page 76.
//
// Account preferences in labelled groups. Inline controls keep privacy and notification choices on this screen.
// Private health logs stay private whatever the visibility setting is.

/// The Settings screen.
struct SettingsView: View {
    @Environment(SettingsStore.self) private var settingsStore
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var viewModel: SettingsViewModel?
    @State private var showLogoutConfirm = false

    var body: some View {
        Group {
            if let viewModel {
                content(viewModel)
            } else {
                WTBackground()
            }
        }
        .task {
            if viewModel == nil { viewModel = SettingsViewModel(settings: settingsStore.settings) }
        }
        .wtBackPill("My Profile")
    }

    /// The units, privacy, notifications and account options.
    @ViewBuilder
    private func content(_ vm: SettingsViewModel) -> some View {
        @Bindable var vm = vm

        WTScreen(title: "Settings") {
            VStack(alignment: .leading, spacing: WTSpace.m) {

                SectionLabel("Profile visibility")
                FilterChips(options: ProfileVisibility.allCases, selection: $vm.draft.visibility) { $0.label }
                Text("Private health logs (meals, check-ins, notes) stay private whatever you choose.")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)

                SectionLabel("Notifications").padding(.top, WTSpace.xs)
                toggleCard("Workout reminders", "Daily at \(ReminderScheduler.reminderTimeText)", $vm.draft.notifyWorkoutReminders)
                toggleCard("Friend requests", "When someone adds you", $vm.draft.notifyFriendRequests)
                toggleCard("Challenge updates", "Invites and results", $vm.draft.notifyChallenges)
                toggleCard("Coach & advisor feedback", "New training or wellness feedback", $vm.draft.notifyFeedback)
                toggleCard("Group activity", "Posts and replies in your groups", $vm.draft.notifyGroups)
                toggleCard("Likes and comments", "Activity on your posts", $vm.draft.notifyPosts)
                toggleCard("Badges earned", "When you unlock an achievement", $vm.draft.notifyBadges)

                SectionLabel("Units").padding(.top, WTSpace.xs)
                FilterChips(options: [false, true], selection: $vm.isImperial) { $0 ? "Imperial" : "Metric" }
                Text(vm.isImperial ? "Fluid ounces and pounds" : "Millilitres and kilograms")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)

                NavRow(systemImage: "bell.fill", tint: WTColor.orange, title: "Notification Centre",
                       subtitle: "View all notifications") { router.push(.shared(.notifications)) }
                    .padding(.top, WTSpace.xs)
                NavRow(systemImage: "key.fill", tint: WTColor.violet, title: "Account & Password",
                       subtitle: "Email, password, delete account") { router.push(.shared(.account)) }

                if AppConfig.showDeveloperTools {
                    NavRow(systemImage: "wrench.and.screwdriver.fill", tint: WTColor.textSecondary,
                           title: "Developer tools", subtitle: "Switch role, jump to a screen, reset demo data") {
                        router.push(.shared(.devMenu))
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Preferences") {
                    vm.save(into: settingsStore)
                    router.confirm("Settings saved")
                    router.pop()
                }
                SecondaryButton(title: "Log Out") { withAnimation(.easeOut(duration: 0.15)) { showLogoutConfirm = true } }
            }
        }
        .overlay {
            if showLogoutConfirm {
                WTConfirmDialog(
                    title: "Log out?",
                    message: "You will need to sign in again to see your workouts, goals and friends.",
                    confirmTitle: "Confirm Log Out",
                    onConfirm: {
                        showLogoutConfirm = false
                        session.signOut()          // RootView then shows Login
                    },
                    onCancel: { withAnimation(.easeOut(duration: 0.15)) { showLogoutConfirm = false } })
            }
        }
    }

    /// One switch in a card.
    private func toggleCard(_ title: String, _ subtitle: String, _ isOn: Binding<Bool>) -> some View {
        WTCard(padding: 14) {
            ToggleRow(title: title, subtitle: subtitle, isOn: isOn)
        }
    }
}
