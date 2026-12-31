import SwiftUI

// User Management — Feature 11 · OWNER: Hussain
// Design: Figma "User Management" (24:3481) and "(suspend confirm)" (24:3508) · design document page 71.
//
// SPEC (design document, page 71):
//   Administrative account search with role and account status. Suspension is
//   a separate, confirmed decision and not a side effect of removing a post.
//
// UI elements → what they do:
//   • Header / Back — Returns to the dashboard → Admin Dashboard.
//   • Search users — Searches account records by name or email.
//   • Account filter — Filters accounts by status.
//   • Account card — Shows name, role, status, join date and open reports.
//   • Related report link — Opens the related report and evidence → Report
//     Details.
//   • Suspend Account button — Requires a duration and reason; Confirm →
//     Moderation History, Cancel → User Management.
//   • View User Audit History button — Filters admin actions to this account →
//     Moderation History.
//
// MVVM: UserManagementViewModel holds the filters and the suspend form; ModerationStore applies the
// suspension and writes the audit entry. Only member accounts can be suspended.

/// The screen with all accounts.
struct UserManagementView: View {
    /// Opens with this account searched (from Report Details → View Reported User).
    var focusUserID: String? = nil

    @Environment(ModerationStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(NotificationStore.self) private var notifications
    @State private var viewModel = UserManagementViewModel()
    @State private var didApplyFocus = false

    var body: some View {
        @Bindable var vm = viewModel
        let results = vm.filtered(store)

        WTScreen(title: "User Management") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTSearchField(text: $vm.search, prompt: "Search by name or email")
                FilterChips(options: UserManagementViewModel.StatusFilter.allCases, selection: $vm.status) { $0.rawValue }

                if results.isEmpty {
                    EmptyStateView(systemImage: "person.crop.circle.badge.questionmark",
                                   title: "No accounts found", message: "Try a different name, email or filter.")
                } else {
                    ForEach(results) { account in
                        AccountCard(account: account, viewModel: viewModel)
                    }
                }
            }
        }
        .overlay {
            if vm.isSuspendDialogOpen, let id = vm.suspendTargetID, let account = store.account(id: id) {
                SuspendDialog(account: account, viewModel: viewModel) {
                    if vm.confirmSuspend(into: store, notifications: notifications) {
                        router.confirm("Account suspended")
                        router.push(.admin(.moderationHistory))
                    }
                }
            }
            if let id = vm.liftTargetID, let account = store.account(id: id) {
                LiftSuspensionDialog(account: account, viewModel: viewModel) {
                    withAnimation(.easeOut(duration: 0.15)) { vm.confirmLift(into: store, notifications: notifications) }
                }
            }
        }
        .wtBackPill("Admin Dashboard")
        .task {
            if !didApplyFocus, let focusUserID {
                didApplyFocus = true
                viewModel.search = store.name(of: focusUserID)
            }
        }
        .adminOnly()
    }
}

// MARK: - Account card

/// One account with its status and button.
private struct AccountCard: View {
    let account: ManagedAccount
    let viewModel: UserManagementViewModel

    @Environment(ModerationStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        let openReports = store.reports(about: account.id).filter { $0.status == .open }

        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    AdminAvatar(account: account)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.name).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                        Text(account.email).font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                    Spacer(minLength: 8)
                }
                HStack(spacing: 8) {
                    StatusPill(text: account.role.title, tint: WTColor.blue)
                    StatusPill(text: account.statusText, tint: account.isSuspended ? WTColor.error : WTColor.success)
                }
                HStack {
                    Text("Joined \(account.joinedDate.mediumDate)").font(.footnote).foregroundStyle(WTColor.textSecondary)
                    Spacer()
                    Text("\(openReports.count) open report\(openReports.count == 1 ? "" : "s")")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(openReports.isEmpty ? WTColor.textSecondary : WTColor.orangeText)
                }

                if let related = openReports.first {
                    Button {
                        router.push(.admin(.reportDetails(reportID: related.id)))
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "flag.fill")
                            Text("Open \(related.displayID): \(related.reason)")
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WTColor.orangeText)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                WTDivider()

                if account.role == .member {
                    if let end = account.suspendedUntil, account.isSuspended {
                        Text("Suspended until \(end.mediumDate)")
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.error)
                    }
                    RowActionButton(title: account.isSuspended ? "Lift Suspension" : "Suspend Account") {
                        withAnimation(.easeOut(duration: 0.15)) {
                            if account.isSuspended { viewModel.openLift(for: account) } else { viewModel.openSuspend(for: account) }
                        }
                    }
                } else {
                    Text("Staff accounts cannot be suspended here.")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                }
                RowActionButton(title: "View User Audit History") {
                    router.push(.admin(.userHistory(userID: account.id)))
                }
            }
        }
    }
}

// MARK: - Suspend confirmation (duration + reason + confirm)

/// The window for suspending an account.
private struct SuspendDialog: View {
    let account: ManagedAccount
    let viewModel: UserManagementViewModel
    let onConfirm: () -> Void

    var body: some View {
        @Bindable var vm = viewModel

        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { vm.cancelSuspend() }

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Suspend \(account.name)?")
                        .font(.system(.title2, weight: .heavy)).fontWidth(.condensed)
                        .foregroundStyle(WTColor.textPrimary)
                    Text("The account is blocked for the chosen time. Posts are not removed. The decision and your reason are saved to Moderation History and cannot be edited.")
                        .wtSecondaryText()
                        .fixedSize(horizontal: false, vertical: true)

                    SectionLabel("Suspension length")
                    HStack(spacing: 8) {
                        ForEach(SuspensionDuration.allCases) { option in
                            SelectableChip(title: option.title, isSelected: vm.duration == option) {
                                vm.duration = option
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        WTTextArea(title: "Reason", text: $vm.reasonText,
                                   prompt: "Why is this account being suspended?", lines: 3...5)
                        if let error = vm.reasonError {
                            Text(error).font(.footnote).foregroundStyle(WTColor.error)
                        }
                    }

                    PrimaryButton(title: "Confirm Suspension", action: onConfirm)
                        .padding(.top, 4)
                    SecondaryButton(title: "Cancel") { vm.cancelSuspend() }
                }
                .padding(20)
                .frame(maxWidth: 420)
                .wtGlass(radius: 26)
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Lift suspension dialog

/// The window for ending a suspension early.
private struct LiftSuspensionDialog: View {
    let account: ManagedAccount
    let viewModel: UserManagementViewModel
    let onConfirm: () -> Void

    var body: some View {
        @Bindable var vm = viewModel

        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { vm.cancelLift() }

            VStack(alignment: .leading, spacing: 12) {
                Text("Lift \(account.name)'s suspension?")
                    .font(.system(.title2, weight: .heavy)).fontWidth(.condensed)
                    .foregroundStyle(WTColor.textPrimary)
                Text("They can use WellTogether again straight away. Your reason is saved to Moderation History.")
                    .wtSecondaryText()
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 6) {
                    WTTextArea(title: "Reason", text: $vm.reasonText, prompt: "Why is the suspension ending early?", lines: 3...5)
                    if let error = vm.reasonError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                }
                PrimaryButton(title: "Lift Suspension", action: onConfirm).padding(.top, 4)
                SecondaryButton(title: "Cancel") { vm.cancelLift() }
            }
            .padding(20)
            .frame(maxWidth: 420)
            .wtGlass(radius: 26)
            .padding(.horizontal, 28)
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }
}
