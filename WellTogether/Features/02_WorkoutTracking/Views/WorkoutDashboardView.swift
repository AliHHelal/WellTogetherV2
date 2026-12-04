import SwiftUI

// Workout Dashboard — Feature 2
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 24):
//   The entry point to workout tracking. It shows today's scheduled session,
//   weekly progress towards the target and quick routes to the exercise
//   library and history.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Today card — Shows the scheduled beginner strength session for the day.
//   • Start Workout button — Starts building today's session → Exercise
//     Library.
//   • Weekly activity (1 / 3 sessions) — Tracks progress towards the weekly
//     target of three sessions.
//   • Recent session row — Opens a previous session in read-only mode →
//     Workout Summary (saved session).
//   • View all history link — Opens the workout log → Workout History.

struct WorkoutDashboardView: View {
    @Environment(WorkoutStore.self) private var workouts
    @Environment(ProfileStore.self) private var profile
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router

    private var weeklyCount: Int { workouts.sessionsThisWeek.count }
    private var weeklyTarget: Int { max(profile.profile.weeklyTarget, 1) }

    var body: some View {
        WTScreen(title: "Workout", subtitle: "Strength & activity tracking") {
            WTCard(tint: WTColor.orange.opacity(0.06)) {
                HStack(spacing: WTSpace.m) {
                    IconTile(systemName: "figure.strengthtraining.traditional", tint: WTColor.orange, size: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        StatusPill(text: "Today's Plan", tint: WTColor.orangeText)
                        Text("Beginner Strength")
                            .font(.headline)
                            .foregroundStyle(WTColor.textPrimary)
                        Text("3 exercises · ~35 min")
                            .wtSecondaryText()
                    }
                    Spacer()
                }
                PrimaryButton(title: "Start Workout", systemImage: "play.fill") {
                    router.push(.workout(.exerciseLibrary))
                }
            }

            WTCard {
                HStack(spacing: WTSpace.l) {
                    RingProgress(
                        fraction: Double(weeklyCount) / Double(weeklyTarget),
                        label: "\(weeklyCount)/\(weeklyTarget)",
                        tint: WTColor.lime
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Weekly activity")
                            .font(.headline)
                            .foregroundStyle(WTColor.textPrimary)
                        Text("\(weeklyCount) / \(weeklyTarget) sessions this week")
                            .wtSecondaryText()
                        WTProgressBar(value: Double(weeklyCount) / Double(weeklyTarget), tint: WTColor.lime)
                    }
                }
            }

            VStack(alignment: .leading, spacing: WTSpace.s) {
                HStack {
                    SectionLabel("Recent Sessions")
                    Spacer()
                    LinkButton(title: "View all history", systemImage: "clock.arrow.circlepath") {
                        router.push(.workout(.workoutHistory))
                    }
                }

                if let latest = workouts.latestSession {
                    NavRow(
                        systemImage: "checkmark.circle.fill",
                        tint: WTColor.limeText,
                        title: latest.name,
                        subtitle: "\(latest.date.relativeText) · \(latest.durationMinutes) min · \(settings.weightText(latest.volumeKg))",
                        badge: "\(latest.totalSets) sets"
                    ) {
                        router.push(.workout(.workoutSummary(sessionID: latest.id)))
                    }
                } else {
                    EmptyStateView(
                        systemImage: "dumbbell",
                        title: "No workouts logged yet",
                        message: "Start a session from the Exercise Library to see your history here."
                    )
                }
            }

            SecondaryButton(title: "Browse Exercise Library", systemImage: "list.bullet.rectangle") {
                router.push(.workout(.exerciseLibrary))
            }
        }
    }
}
