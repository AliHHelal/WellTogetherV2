import SwiftUI

// Admin Dashboard — Feature 11 · OWNER: Hussain
// Design: Figma "Admin Dashboard" (24:3194) · design document page 68.
//
// SPEC (design document, page 68):
//   A moderation overview. Counts describe the same queue shown in Reported
//   Content; decisions need a reason and are audited. Admins have no member
//   bottom tabs.
//
// UI elements → what they do:
//   • Header / Back — Returns to Login → Login.
//   • Admin workspace header — Shows moderation access.
//   • Current queue — Shows open and high-priority reports and registered
//     users.
//   • Review Reported Content button — Opens the moderation queue → Reported
//     Content.
//   • User Management button — Opens administrative user search → User
//     Management.
//   • Moderation History button — Opens the audit trail → Moderation History.
//   • Log Out button — Ends the admin session → Login.
//
// Shown by StaffRootView (no tab bar), so there is no back pill. Admin role only (`.adminOnly()`).
// Every count comes from ModerationStore, the same data the queue uses.

/// The admin's first screen.
struct AdminDashboardView: View {
    @Environment(ModerationStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @State private var showLogoutConfirm = false

    var body: some View {
        WTScreen(title: "Admin Dashboard") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                workspaceHeader
                queueCard
                InlineMessage(text: "Admin tools never show private workout, nutrition or wellness data.", kind: .info)
                navigationRows
                newestReports
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Review Reported Content", systemImage: "flag.fill") {
                    router.push(.admin(.reportedContent))
                }
                LinkButton(title: "Log Out", systemImage: "rectangle.portrait.and.arrow.right") {
                    withAnimation(.easeOut(duration: 0.15)) { showLogoutConfirm = true }
                }
            }
        }
        .overlay {
            if showLogoutConfirm {
                WTConfirmDialog(
                    title: "Log out?",
                    message: "You will need to sign in again to review reports.",
                    confirmTitle: "Confirm Log Out",
                    onConfirm: {
                        showLogoutConfirm = false
                        session.signOut()          // RootView then shows Login
                    },
                    onCancel: { withAnimation(.easeOut(duration: 0.15)) { showLogoutConfirm = false } })
            }
        }
        .adminOnly()
    }

    // MARK: Pieces

    /// Reminds the admin what this area is for.
    private var workspaceHeader: some View {
        WTCard {
            HStack(spacing: 14) {
                IconTile(systemName: "checkmark.shield.fill", tint: WTColor.orange, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel("Admin workspace")
                    Text("Moderation access").wtHeading()
                    Text("Every decision needs a reason and is recorded.").wtSecondaryText()
                    HStack(spacing: 8) {
                        StatusPill(text: "Admin", tint: WTColor.textSecondary)
                        StatusPill(text: "Moderation only", tint: WTColor.textSecondary)
                    }
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Open reports, reports resolved today and suspended users.
    private var queueCard: some View {
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Current queue")
            WTCard {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 16, alignment: .topLeading)], alignment: .leading, spacing: 16) {
                    StatBlock(label: "Open reports", value: "\(store.openReports.count)", tint: WTColor.orangeText)
                    StatBlock(label: "Resolved today", value: "\(store.resolvedTodayCount)")
                    StatBlock(label: "Suspended users", value: "\(store.suspendedAccountCount)")
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// The links to the other admin screens.
    private var navigationRows: some View {
        VStack(spacing: WTSpace.s) {
            NavRow(systemImage: "person.2.badge.gearshape.fill", tint: WTColor.blue, title: "User Management",
                   subtitle: "Search accounts, suspend or lift a suspension") {
                router.push(.admin(.userManagement))
            }
            NavRow(systemImage: "clock.arrow.circlepath", tint: WTColor.textSecondary, title: "Moderation History",
                   subtitle: "Read-only record of every decision") {
                router.push(.admin(.moderationHistory))
            }
        }
    }

    /// The three newest open reports.
    @ViewBuilder
    private var newestReports: some View {
        let newest = store.newestReports(3, status: .open)
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Newest open reports")
            if newest.isEmpty {
                EmptyStateView(systemImage: "checkmark.circle", title: "Queue is clear",
                               message: "There are no open reports right now.")
            } else {
                ForEach(newest) { report in
                    ReportRowCard(report: report)
                }
            }
        }
    }
}
