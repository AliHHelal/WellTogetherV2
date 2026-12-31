import SwiftUI

// Achievements Dashboard — Feature 8 · OWNER: Hussain Ibrahim
// Design: Figma "Achievements Dashboard" (17:4130) · design document page 55.
//
// A readable list that separates unlocked badges from progress toward locked ones.
// Badges are rule-based (see AchievementModels.swift) and always say exactly how they are earned.

/// The screen with all badges.
struct AchievementsDashboardView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(AchievementStore.self) private var achievements
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var store = achievements
        let statuses = achievements.statuses(inputs: env.badgeInputs)
        let unlocked = statuses.filter { $0.isEarned }
            .sorted { ($0.earnedDate ?? .distantPast) > ($1.earnedDate ?? .distantPast) }
        let locked = statuses.filter { !$0.isEarned }.sorted { $0.fraction > $1.fraction }
        let filter = achievements.dashboardFilter

        WTScreen(title: "Achievements") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                LevelCard(points: achievements.points(inputs: env.badgeInputs)) { router.push(.achievements(.levels)) }

                FilterChips(options: BadgeFilter.allCases, selection: $store.dashboardFilter) { $0.rawValue }

                if filter != .locked {
                    SectionLabel("Unlocked (\(unlocked.count))")
                    if unlocked.isEmpty {
                        EmptyStateView(systemImage: "medal", title: "No badges yet",
                                       message: "Log a workout or a check-in to earn your first one.")
                    }
                    ForEach(unlocked) { status in
                        BadgeRow(status: status) { open(status) }
                    }
                }

                if filter != .unlocked {
                    SectionLabel("Locked (\(locked.count))").padding(.top, filter == .all ? WTSpace.xs : 0)
                    if locked.isEmpty {
                        InlineMessage(text: "You've unlocked every badge. Nice work!", kind: .success)
                    }
                    ForEach(locked) { status in
                        BadgeRow(status: status) { open(status) }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Achievement History") { router.push(.achievements(.history)) }
            }
        }
        .wtBackPill("Home Dashboard")
        .task { env.refreshBadges() }
    }

    private func open(_ status: BadgeStatus) {
        router.push(.achievements(.badgeDetails(badgeID: status.badge.id)))
    }
}

// MARK: - Row

/// One badge in a list: unlocked = lime medal + check; locked = lock + progress bar.
struct BadgeRow: View {
    let status: BadgeStatus
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            WTCard(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        IconTile(systemName: status.isEarned ? status.badge.symbol : "lock.fill",
                                 tint: status.isEarned ? WTColor.lime : WTColor.textMuted)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(status.badge.title).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            Text(status.isEarned ? status.badge.summary : status.progressText).wtSecondaryText()
                        }
                        Spacer(minLength: 8)
                        Image(systemName: status.isEarned ? "checkmark" : "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(status.isEarned ? WTColor.success : WTColor.textMuted)
                    }
                    if !status.isEarned {
                        WTProgressBar(value: status.fraction, tint: WTColor.lime, height: 6)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(status.badge.title), \(status.isEarned ? "unlocked" : "locked, \(status.progressText)")")
        .accessibilityHint("Opens badge details")
    }
}
