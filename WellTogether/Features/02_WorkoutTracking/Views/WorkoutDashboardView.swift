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

/// The first screen of the Workout tab.
struct WorkoutDashboardView: View {
    @Environment(WorkoutStore.self) private var workouts
    @Environment(ProfileStore.self) private var profile
    @Environment(SettingsStore.self) private var settings
    @Environment(PlanStore.self) private var plans
    @Environment(ActivityStore.self) private var activity
    @Environment(Router.self) private var router
    @State private var showDiscardConfirm = false

    private var weeklyCount: Int { workouts.sessionsThisWeek.count }
    private var weeklyTarget: Int { max(profile.profile.weeklyTarget, 1) }

    var body: some View {
        WTScreen(title: "Workout", subtitle: "Strength & activity tracking") {
            todayCard

            NavRow(systemImage: "list.bullet.clipboard.fill", tint: WTColor.orange, title: "Routines & schedule",
                   subtitle: plans.routines.isEmpty ? "Save a workout you can reuse" : nextPlannedText) {
                router.push(.workout(.routines))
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

            activityCard

            if !workouts.bestLifts.isEmpty {
                WTCard {
                    VStack(alignment: .leading, spacing: WTSpace.s) {
                        SectionLabel("Best Lifts")
                        ForEach(workouts.bestLifts.prefix(3)) { best in
                            HStack {
                                Text(workouts.exercise(id: best.exerciseID)?.name ?? "Exercise")
                                    .font(.body)
                                    .foregroundStyle(WTColor.textPrimary)
                                Spacer(minLength: 8)
                                Text(best.set.shortText(settings: settings))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(WTColor.limeText)
                            }
                            .accessibilityElement(children: .combine)
                        }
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
        .overlay {
            if showDiscardConfirm {
                WTConfirmDialog(title: "Discard workout?",
                                message: "Your current sets will not be saved to history.",
                                confirmTitle: "Discard",
                                onConfirm: {
                                    workouts.clearDraft()
                                    showDiscardConfirm = false
                                },
                                onCancel: { showDiscardConfirm = false })
            }
        }
    }

    // MARK: Today

    /// The first routine planned for today that is not done yet.
    private var plannedToday: (item: ScheduledWorkout, routine: WorkoutRoutine)? {
        for item in plans.scheduled(on: Date()) where !item.isCompleted {
            if let routine = plans.routine(id: item.routineID) { return (item, routine) }
        }
        return nil
    }

    /// The text under "Routines & schedule".
    private var nextPlannedText: String {
        guard let next = plans.upcoming.first, let routine = plans.routine(id: next.routineID) else {
            return "\(plans.routines.count) saved · nothing planned"
        }
        return "Next: \(routine.name) · \(next.day.shortDay)"
    }

    /// Today's card: continue a workout, start the planned one, or start a new one.
    @ViewBuilder
    private var todayCard: some View {
        WTCard(tint: WTColor.orange.opacity(0.06)) {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if let draft = workouts.draftSession {
                    planHeader(pill: "In Progress", title: draft.name, detail: "\(draft.exercises.count) exercises · not saved yet")
                    PrimaryButton(title: "Resume Workout", systemImage: "play.fill") {
                        router.push(.workout(.activeWorkout))
                    }
                    LinkButton(title: "Discard Workout") { showDiscardConfirm = true }
                } else if let planned = plannedToday {
                    planHeader(pill: "Today's Plan", title: planned.routine.name,
                               detail: "\(planned.routine.exercises.count) exercises · \(planned.routine.source.label)")
                    PrimaryButton(title: "Start Workout", systemImage: "play.fill") {
                        workouts.startDraft(routine: planned.routine, scheduledID: planned.item.id)
                        router.push(.workout(.activeWorkout))
                    }
                } else {
                    planHeader(pill: "Nothing Planned", title: "Start a workout", detail: "Choose exercises, or plan a routine for today")
                    PrimaryButton(title: "Start Workout", systemImage: "play.fill") {
                        router.push(.workout(.exerciseLibrary))
                    }
                }
            }
        }
    }

    /// The icon, status and title at the top of today's card.
    private func planHeader(pill: String, title: String, detail: String) -> some View {
        HStack(spacing: WTSpace.m) {
            IconTile(systemName: "figure.strengthtraining.traditional", tint: WTColor.orange, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                StatusPill(text: pill, tint: WTColor.orangeText)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(WTColor.textPrimary)
                Text(detail)
                    .wtSecondaryText()
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Steps

    /// Today's steps and active minutes.
    private var activityCard: some View {
        let today = activity.day(Date())
        return WTCard {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                HStack {
                    StatBlock(label: "Steps Today", value: Format.number(Double(today.steps)), tint: WTColor.limeText)
                    Spacer()
                    StatBlock(label: "Active Minutes", value: "\(today.activeMinutes)", unit: "min")
                }
                SecondaryButton(title: "Log Steps & Minutes", systemImage: "figure.walk") {
                    router.push(.workout(.activityLog))
                }
            }
        }
    }
}
