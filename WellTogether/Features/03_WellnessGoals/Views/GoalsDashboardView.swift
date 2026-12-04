import SwiftUI

// Goals Dashboard — Feature 3 · OWNER: Ali Hussain
// Design: Figma "Goals Dashboard" (14:642) · design document page 30.
//
// Daily wellness targets with measurable progress and an entry to the daily check-in.
// Water, sleep and mood are separate categories, not medical scores.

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

    private var moodCard: some View {
        WTCard {
            HStack(spacing: 12) {
                IconTile(systemName: "face.smiling", tint: WTColor.blue)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mood").font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    if let latest = wellness.latestMood {
                        Text("Latest: \(latest.mood.title) (self-reported)").wtSecondaryText()
                    } else {
                        Text("No mood logged yet").wtSecondaryText()
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One goal card (Water / Sleep / custom)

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
