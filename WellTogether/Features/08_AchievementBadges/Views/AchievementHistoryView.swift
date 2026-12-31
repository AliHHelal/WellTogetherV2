import SwiftUI

// Achievement History — Feature 8 · OWNER: Hussain Ibrahim
// Design: Figma "Achievement History" (17:4426) · design document page 57.
//
// A chronological list of earned badges. Incomplete badges stay on the dashboard.

/// The time filter of the badge history.
private enum HistoryPeriod: Hashable, CaseIterable {
    case days30, days90, all

    /// The text on the filter.
    var label: String {
        switch self {
        case .days30: return "30 days"
        case .days90: return "90 days"
        case .all: return "All"
        }
    }

    /// The number of days, or nil for all.
    var days: Int? {
        switch self {
        case .days30: return 30
        case .days90: return 90
        case .all: return nil
        }
    }
}

/// The screen with the earned badges by date.
struct AchievementHistoryView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(AchievementStore.self) private var achievements
    @Environment(Router.self) private var router
    @State private var period: HistoryPeriod = .days30

    var body: some View {
        let earned = achievements.earned(inputs: env.badgeInputs).filter { status in
            guard let days = period.days, let date = status.earnedDate else { return true }
            return date >= Date().startOfDay.daysAgo(days)
        }

        WTScreen(title: "Earned History") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: HistoryPeriod.allCases, selection: $period) { $0.label }

                WTCard {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            SectionLabel("Earned")
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(earned.count)")
                                    .font(.system(size: 34, weight: .black)).fontWidth(.condensed)
                                    .foregroundStyle(WTColor.limeText)
                                Text(earned.count == 1 ? "badge" : "badges").wtSecondaryText()
                            }
                        }
                        Spacer(minLength: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            SectionLabel("Most recent")
                            Text(earned.first?.badge.title ?? "None yet")
                                .font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                        }
                        .frame(maxWidth: 170, alignment: .leading)
                    }
                }
                .accessibilityElement(children: .combine)

                if earned.isEmpty {
                    EmptyStateView(systemImage: "calendar", title: "Nothing earned in this period",
                                   message: "Try a longer period, or keep going — your next badge is close.")
                }

                ForEach(earned) { status in
                    Button {
                        router.push(.achievements(.badgeDetails(badgeID: status.badge.id)))
                    } label: {
                        WTCard(padding: 14) {
                            HStack(spacing: 12) {
                                IconTile(systemName: status.badge.symbol, tint: WTColor.lime)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(status.badge.title).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                                    Text(status.earnedDate?.dayMonth ?? "").wtSecondaryText()
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Browse Locked Badges") {
                    achievements.dashboardFilter = .locked
                    router.popTo(.achievements(.dashboard))
                }
            }
        }
        .wtBackPill("Achievements Dashboard")
    }
}
