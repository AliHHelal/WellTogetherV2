import SwiftUI

// Routines & Schedule — Workout Tracking (Sprint 4)
// OWNER: Amjad Hussain
// Saved workouts the member can start, plan for a day, edit or delete.
// Routines from a coach or the AI assistant show where they came from.

/// The screen with the routines and the planned days.
struct RoutinesView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(WorkoutStore.self) private var workouts
    @Environment(Router.self) private var router

    @State private var planningID: String?
    @State private var planDay = Date()
    @State private var message: (text: String, kind: InlineMessage.Kind)?
    @State private var pendingDelete: WorkoutRoutine?
    @State private var pendingStart: WorkoutRoutine?

    var body: some View {
        WTScreen(title: "Routines", subtitle: "Reuse a workout and plan your week") {
            if let message {
                InlineMessage(text: message.text, kind: message.kind)
            }

            if !plans.upcoming.isEmpty {
                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Planned")
                    ForEach(plans.upcoming) { item in plannedRow(item) }
                }
            }

            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel("My routines")
                if plans.routines.isEmpty {
                    EmptyStateView(systemImage: "list.bullet.clipboard", title: "No routines yet",
                                   message: "Create one here, or open a saved workout and choose Save as routine.")
                } else {
                    ForEach(plans.sortedRoutines) { routine in card(routine) }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Create Routine", systemImage: "plus") {
                    router.push(.workout(.routineEditor(routineID: nil)))
                }
            }
        }
        .overlay { dialogs }
        .wtBackPill("Workout")
    }

    /// One planned day.
    private func plannedRow(_ item: ScheduledWorkout) -> some View {
        WTCard(padding: 12) {
            HStack(spacing: WTSpace.m) {
                IconTile(systemName: "calendar", tint: WTColor.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(plans.routine(id: item.routineID)?.name ?? "Routine")
                        .font(.headline).foregroundStyle(WTColor.textPrimary)
                    Text(item.day.isSameDay(as: Date()) ? "Today" : item.day.shortDay).wtSecondaryText()
                }
                Spacer(minLength: 8)
                RowActionButton(title: "Remove") { plans.unschedule(id: item.id) }
            }
        }
    }

    /// One routine with its exercises and buttons.
    private func card(_ routine: WorkoutRoutine) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.name).font(.headline).foregroundStyle(WTColor.textPrimary)
                    StatusPill(text: routine.source.label,
                               tint: routine.source == .member ? WTColor.textSecondary : WTColor.violet)
                    Text(routine.exercises.compactMap { item in
                        workouts.exercise(id: item.exerciseID).map { "\($0.name) \(item.sets)×\(item.reps)" }
                    }.joined(separator: " · "))
                    .wtSecondaryText()
                    .fixedSize(horizontal: false, vertical: true)
                    if !routine.note.isEmpty {
                        Text(routine.note).font(.footnote).foregroundStyle(WTColor.textMuted)
                    }
                }

                if planningID == routine.id {
                    DatePicker("Day", selection: $planDay, in: Date().startOfDay..., displayedComponents: .date)
                        .tint(WTColor.orange)
                    HStack(spacing: WTSpace.s) {
                        CompactButton(title: "Add to Plan", style: .filled) { plan(routine) }
                        CompactButton(title: "Cancel") { planningID = nil }
                    }
                } else {
                    HStack(spacing: WTSpace.s) {
                        CompactButton(title: "Start", style: .filled) {
                            if workouts.draftSession == nil { start(routine) } else { pendingStart = routine }
                        }
                        CompactButton(title: "Plan") {
                            message = nil
                            planDay = Date()
                            planningID = routine.id
                        }
                    }
                    HStack(spacing: WTSpace.s) {
                        CompactButton(title: "Edit") { router.push(.workout(.routineEditor(routineID: routine.id))) }
                        CompactButton(title: "Delete", style: .destructive) { pendingDelete = routine }
                    }
                }
            }
        }
    }

    /// The question shown before a routine is deleted.
    @ViewBuilder
    private var dialogs: some View {
        if let routine = pendingDelete {
            WTConfirmDialog(title: "Delete routine?",
                            message: "\(routine.name) and its planned days will be removed. Workouts you already saved stay in your history.",
                            confirmTitle: "Delete",
                            onConfirm: {
                                plans.deleteRoutine(id: routine.id)
                                pendingDelete = nil
                            },
                            onCancel: { pendingDelete = nil })
        } else if let routine = pendingStart {
            ReplaceWorkoutDialog(onConfirm: {
                pendingStart = nil
                start(routine)
            }, onCancel: { pendingStart = nil })
        }
    }

    /// Plans the routine for the chosen day, and says so if it was already planned.
    private func plan(_ routine: WorkoutRoutine) {
        if plans.plan(routineID: routine.id, on: planDay) {
            message = ("\(routine.name) is planned for \(planDay.shortDay).", .success)
            planningID = nil
        } else {
            message = ("\(routine.name) is already planned for \(planDay.shortDay). Choose another day.", .error)
        }
    }

    /// Starts a workout from the routine.
    private func start(_ routine: WorkoutRoutine) {
        // Starting a routine that is planned for today completes that plan when it is saved.
        let planned = plans.scheduled(on: Date()).first { $0.routineID == routine.id && !$0.isCompleted }
        workouts.startDraft(routine: routine, scheduledID: planned?.id)
        router.push(.workout(.activeWorkout))
    }
}

/// Asked before a new workout replaces one that is still in progress.
struct ReplaceWorkoutDialog: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        WTConfirmDialog(title: "Replace your workout?",
                        message: "You have a workout in progress. Starting a new one discards its sets.",
                        confirmTitle: "Start New",
                        cancelTitle: "Keep Current",
                        onConfirm: onConfirm, onCancel: onCancel)
    }
}
