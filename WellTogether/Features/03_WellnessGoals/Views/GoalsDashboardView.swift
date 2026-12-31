import SwiftUI

// Goals Dashboard — Feature 3 · OWNER: Amjad Hussain
// Design: Figma "Goals Dashboard" (14:642) · design document page 30.
//
// Daily wellness targets with measurable progress and an entry to the daily check-in.
// Water, sleep and mood are separate categories, not medical scores.

/// The screen with all goals.
struct GoalsDashboardView: View {
    @Environment(WellnessStore.self) private var wellness
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router

    var body: some View {
        WTScreen(title: "Wellness Goals") {
            VStack(spacing: WTSpace.m) {
                summaryCard

                ForEach(wellness.activeGoals) { goal in
                    GoalSummaryCard(goal: goal)
                }

                moodCard

                if !wellness.pausedGoals.isEmpty {
                    VStack(alignment: .leading, spacing: WTSpace.s) {
                        SectionLabel("Paused").padding(.top, WTSpace.s)
                        ForEach(wellness.pausedGoals) { goal in
                            NavRow(systemImage: "pause.fill", tint: WTColor.textSecondary, title: goal.name,
                                   subtitle: "Open to resume") {
                                router.push(.wellness(.goalProgress(goalID: goal.id)))
                            }
                        }
                    }
                }

                if !wellness.upcomingGoals.isEmpty {
                    VStack(alignment: .leading, spacing: WTSpace.s) {
                        SectionLabel("Starting soon").padding(.top, WTSpace.s)
                        ForEach(wellness.upcomingGoals) { goal in
                            GoalSummaryCard(goal: goal)
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Daily Wellness Check-In") { router.push(.wellness(.dailyCheckIn)) }
                SecondaryButton(title: "Create Goal") { router.push(.wellness(.createGoal)) }
            }
        }
        .wtBackPill("Home Dashboard")
    }

    // MARK: Pieces

    /// How many of today's goals are complete.
    private var summaryCard: some View {
        let total = wellness.activeTargetCount
        let done = wellness.completedTodayCount
        return WTCard {
            HStack(spacing: 16) {
                RingProgress(fraction: total > 0 ? Double(done) / Double(total) : 0,
                             label: "\(done)/\(total)", tint: WTColor.lime, size: 72)
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel("Today summary")
                    Text("\(total) active \(total == 1 ? "target" : "targets")").wtHeading()
                    Text("\(done) complete today").wtSecondaryText()
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The latest mood from the check-in.
    private var moodCard: some View {
        WTCard {
            HStack(spacing: 12) {
                IconTile(systemName: "face.smiling", tint: WTColor.blue)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mood check-in").font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    if let latest = wellness.latestMood {
                        Text("Latest: \(latest.mood.title) (self-reported)").wtSecondaryText()
                    } else {
                        Text("No mood logged yet").wtSecondaryText()
                    }
                    Text("Target: log how you feel once a day").font(.footnote).foregroundStyle(WTColor.textMuted)
                }
                Spacer(minLength: 0)
                if wellness.todayCheckIn?.mood != nil {
                    Image(systemName: "checkmark").font(.headline).foregroundStyle(WTColor.success)
                        .accessibilityLabel("Logged today")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One goal card (Water / Sleep / custom)

/// One goal with today's progress.
private struct GoalSummaryCard: View {
    let goal: WellnessGoal
    @Environment(WellnessStore.self) private var wellness
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router

    var body: some View {
        let hasStarted = goal.startDate.startOfDay <= Date().startOfDay
        let value = wellness.value(for: goal, on: Date())
        let fraction = wellness.fraction(for: goal, on: Date())
        let met = wellness.isMet(goal, on: Date())
        let streak = hasStarted ? wellness.currentStreak(for: goal) : 0

        Button {
            router.push(.wellness(.goalProgress(goalID: goal.id)))
        } label: {
            WTCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        IconTile(systemName: goal.category.symbol, tint: goal.category.tint)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(goal.name).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            Text(hasStarted
                                 ? goal.progressText(value: value, settings: settings)
                                 : "Starts \(goal.startDate.shortDay) · target \(goal.targetText(settings: settings))")
                                .wtSecondaryText()
                            if streak > 1 {
                                Text("\(streak)-day streak").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.limeText)
                            }
                        }
                        Spacer(minLength: 8)
                        if hasStarted {
                            if met {
                                Image(systemName: "checkmark").font(.headline).foregroundStyle(WTColor.success)
                            } else {
                                Text(Format.percent(fraction))
                                    .font(.system(.title3, weight: .heavy)).fontWidth(.condensed)
                                    .foregroundStyle(goal.category.tint)
                            }
                        }
                    }
                    if hasStarted {
                        WTProgressBar(value: fraction, tint: goal.category.tint)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the goal history")
    }
}
