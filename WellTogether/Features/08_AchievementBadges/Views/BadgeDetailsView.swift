import SwiftUI

// Badge Details — Feature 8 · OWNER: Hussain Ibrahim
// Design: Figma "Badge Details" (17:4211) and "(locked)" (17:4288) · design document page 56.
//
// An unlocked badge with its condition, earned date and a share route.
// A locked badge shows how incomplete conditions appear.

/// The screen of one badge.
struct BadgeDetailsView: View {
    let badgeID: String

    @Environment(AppEnvironment.self) private var env
    @Environment(AchievementStore.self) private var achievements
    @Environment(Router.self) private var router

    var body: some View {
        Group {
            if let status = achievements.status(forID: badgeID, inputs: env.badgeInputs) {
                content(for: status)
            } else {
                WTScreen(title: "Badge") {
                    EmptyStateView(systemImage: "medal", title: "Badge not found")
                }
            }
        }
        .wtBackPill("Achievements Dashboard")
    }

    /// The badge, its progress and the share button.
    private func content(for status: BadgeStatus) -> some View {
        let badge = status.badge

        return WTScreen(title: badge.title) {
            VStack(spacing: WTSpace.m) {
                // Badge placeholder + state
                VStack(spacing: 12) {
                    ZStack {
                        Circle().fill(status.isEarned ? WTColor.lime.opacity(0.14) : WTColor.surface2.opacity(0.6))
                        Circle().strokeBorder(status.isEarned ? WTColor.lime : WTColor.border, lineWidth: 2)
                        Image(systemName: status.isEarned ? badge.symbol : "lock.fill")
                            .font(.system(size: 46, weight: .semibold))
                            .foregroundStyle(status.isEarned ? WTColor.lime : WTColor.textSecondary)
                    }
                    .frame(width: 112, height: 112)
                    .accessibilityHidden(true)

                    StatusPill(text: status.isEarned ? "Unlocked" : "Locked",
                               tint: status.isEarned ? WTColor.lime : WTColor.textSecondary)
                }
                .frame(maxWidth: .infinity)

                WTCard {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionLabel("How to earn")
                        Text(badge.howToEarn).font(.body).foregroundStyle(WTColor.textPrimary)
                        Text("Worth \(badge.points) points").wtSecondaryText()
                    }
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel("Condition status")
                        if status.isEarned, let date = status.earnedDate {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark").foregroundStyle(WTColor.success)
                                Text("Condition met on \(date.dayMonth)")
                                    .font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            }
                            Text("You earned this badge \(whenText(date)).").wtSecondaryText()
                        } else {
                            WTProgressBar(value: status.fraction, tint: WTColor.lime)
                            Text(status.progressText).wtSecondaryText()
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if status.isEarned {
                    PrimaryButton(title: "Share Achievement") { share(badge) }
                    LinkButton(title: "View Earned History") { router.push(.achievements(.history)) }
                    LinkButton(title: "Back to Achievements") { router.popTo(.achievements(.dashboard)) }
                } else {
                    SecondaryButton(title: "Back to Achievements") { router.popTo(.achievements(.dashboard)) }
                }
            }
        }
    }

    /// Opens Create Post with the badge attached. Publishing is the member's choice there.
    private func share(_ badge: BadgeDefinition) {
        let draft = PostDraft(text: "I just earned the \(badge.title) badge on WellTogether!",
                              attachedBadgeID: badge.id)
        router.push(.social(.createPost(draft: draft)))
    }

    private func whenText(_ date: Date) -> String {
        date.isSameDay(as: Date()) ? "today" : date.relativeText
    }
}
