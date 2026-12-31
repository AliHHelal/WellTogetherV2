import SwiftUI

// Levels — Challenges & Badges (Sprint 4)
// OWNER: Hussain Ibrahim
// Badges give points and points decide the level.

/// The member's level, points and the way to the next level.
struct LevelCard: View {
    let points: Int
    let action: () -> Void

    var body: some View {
        let level = AchievementLevel.current(points: points)

        Button(action: action) {
            WTCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        IconTile(systemName: "star.fill", tint: WTColor.lime)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Level \(level.number) · \(level.title)").font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            Text("\(points) points").wtSecondaryText()
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
                    }
                    if let next = AchievementLevel.next(points: points) {
                        WTProgressBar(value: Double(points - level.minPoints) / Double(next.minPoints - level.minPoints), tint: WTColor.lime)
                        Text("\(next.minPoints - points) points to \(next.title)")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    } else {
                        Text("You reached the top level.").font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows all levels")
    }
}

/// The screen that explains the levels.
struct AchievementLevelsView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(AchievementStore.self) private var achievements
    @Environment(Router.self) private var router

    var body: some View {
        let points = achievements.points(inputs: env.badgeInputs)
        let current = AchievementLevel.current(points: points)

        WTScreen(title: "Levels", subtitle: "You have \(points) points from your badges.") {
            ForEach(AchievementLevel.all) { level in
                WTCard(padding: 14) {
                    HStack(spacing: 12) {
                        IconTile(systemName: level.number <= current.number ? "star.fill" : "lock.fill",
                                 tint: level.number <= current.number ? WTColor.lime : WTColor.textMuted)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Level \(level.number) · \(level.title)").font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            Text(level.minPoints == 0 ? "Everyone starts here" : "From \(level.minPoints) points").wtSecondaryText()
                        }
                        Spacer(minLength: 8)
                        if level == current { StatusPill(text: "You", tint: WTColor.limeText) }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text("Each badge shows how many points it is worth. Harder badges give more.")
                .font(.footnote).foregroundStyle(WTColor.textSecondary)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Share My Level", systemImage: "square.and.arrow.up") {
                    router.push(.social(.createPost(draft: PostDraft(
                        text: "I'm level \(current.number) (\(current.title)) on WellTogether with \(points) points from badges!"))))
                }
            }
        }
        .wtBackPill("Achievements Dashboard")
    }
}
