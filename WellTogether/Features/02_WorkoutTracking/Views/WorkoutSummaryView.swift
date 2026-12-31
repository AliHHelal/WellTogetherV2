import SwiftUI

// Workout Summary — Feature 2
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 28):
//   A review screen before saving. Session volume is the sum of completed sets
//   (sets × repetitions × load).
//
// UI elements → what they do:
//   • Header / Back — Returns to the active session → Active Workout.
//   • Session header — Shows the workout name, date and duration.
//   • Completed totals — Shows exercises, sets, repetitions and total volume.
//   • Per-exercise breakdown — Lists sets, repetitions, load and volume for
//     each exercise.
//   • Session note (optional) — Adds a private note before saving.
//   • Save Workout button — Saves the session once; weekly sessions update and
//     it appears in history → Workout History.
//   • Edit Sets link — Returns to the set entries without saving → Active
//     Workout.

/// The screen shown after a workout, and when a saved workout is opened.
struct WorkoutSummaryView: View {
    let sessionID: String?
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(PlanStore.self) private var plans
    @State private var vm = WorkoutSummaryViewModel()
    @State private var showDeleteConfirm = false
    @State private var savedRoutineName: String?

    /// The saved workout that this screen was opened with.
    private var savedSession: WorkoutSession? {
        guard let sessionID else { return nil }
        return workouts.session(id: sessionID)
    }

    /// The workout to show: the one just saved, the one opened, or the unsaved draft.
    private var activeSession: WorkoutSession? {
        if let savedID = vm.savedSessionID, let saved = workouts.session(id: savedID) { return saved }
        return savedSession ?? workouts.draftSession
    }

    private var isAlreadySaved: Bool {
        savedSession != nil || vm.isSaved
    }

    var body: some View {
        WTScreen(
            title: isAlreadySaved ? "Workout Saved" : "Workout Summary",
            subtitle: activeSession.map { "\($0.name) · \($0.date.mediumDate)" }
        ) {
            if let session = activeSession {
                if isAlreadySaved {
                    InlineMessage(
                        text: "This workout is saved in your history and counts toward your weekly target.",
                        kind: .success
                    )
                }

                if let savedRoutineName {
                    InlineMessage(text: "\(savedRoutineName) is saved in Routines.", kind: .success)
                }

                let newBests = workouts.newBestExerciseIDs(in: session)
                if !newBests.isEmpty {
                    InlineMessage(
                        text: "New best: " + newBests.compactMap { workouts.exercise(id: $0)?.name }.joined(separator: ", "),
                        kind: .success
                    )
                }

                WTCard(tint: WTColor.lime.opacity(0.08)) {
                    HStack {
                        StatBlock(label: "Duration", value: "\(session.durationMinutes)", unit: "min")
                        Spacer()
                        StatBlock(label: "Sets", value: "\(session.totalSets)", tint: WTColor.limeText)
                        Spacer()
                        StatBlock(label: "Reps", value: "\(session.totalReps)")
                        Spacer()
                        StatBlock(label: "Volume", value: settings.weightText(session.volumeKg), tint: WTColor.orangeText)
                    }
                }

                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Exercise Breakdown")
                    ForEach(session.exercises) { logged in
                        let name = workouts.exercise(id: logged.exerciseID)?.name ?? "Exercise"
                        let completed = logged.sets.filter(\.completed)
                        let vol = completed.reduce(0.0) { $0 + Double($1.reps) * $1.loadKg }
                        WTCard {
                            HStack {
                                Text(name)
                                    .font(.headline)
                                    .foregroundStyle(WTColor.textPrimary)
                                Spacer()
                                StatusPill(text: "\(completed.count) sets", tint: WTColor.limeText)
                            }
                            Text("Volume: \(settings.weightText(vol))")
                                .wtSecondaryText()
                        }
                    }
                }

                if isAlreadySaved {
                    if !session.note.isEmpty {
                        WTCard {
                            SectionLabel("Private Note")
                            Text(session.note)
                                .font(.body)
                                .foregroundStyle(WTColor.textPrimary)
                        }
                    }

                    VStack(spacing: WTSpace.s) {
                        NavRow(systemImage: "pencil", tint: WTColor.blue, title: "Edit workout",
                               subtitle: "Fix sets, date or duration") {
                            router.push(.workout(.editWorkout(sessionID: session.id)))
                        }
                        NavRow(systemImage: "list.bullet.clipboard.fill", tint: WTColor.orange, title: "Save as routine",
                               subtitle: "Reuse these exercises next time") {
                            let routine = WorkoutRoutine(session: session)
                            if plans.saveRoutine(routine) { savedRoutineName = routine.name }
                        }
                        .disabled(savedRoutineName != nil)
                        DestructiveButton(title: "Delete Workout", systemImage: "trash") { showDeleteConfirm = true }
                    }
                } else {
                    WTTextArea(
                        title: "Session Note (optional)",
                        text: $vm.noteText,
                        prompt: "How did the session feel?"
                    )
                }
            } else {
                EmptyStateView(
                    systemImage: "figure.walk",
                    title: "No workout to review",
                    message: "Start a workout from the Workout Dashboard first."
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let session = activeSession {
                WTBottomBar {
                    if isAlreadySaved {
                        PrimaryButton(title: "Share Progress", systemImage: "square.and.arrow.up") {
                            let summary = "Completed \(session.name): \(session.totalSets) sets, \(settings.weightText(session.volumeKg)) volume!"
                            router.push(.social(.createPost(draft: PostDraft(text: summary, attachedWorkoutID: session.id))))
                        }
                        SecondaryButton(title: "View Workout History") {
                            router.push(.workout(.workoutHistory))
                        }
                    } else {
                        PrimaryButton(title: "Save Workout", systemImage: "checkmark.circle.fill") {
                            vm.save(session: session, into: workouts, env: env)
                            router.confirm("Workout saved")
                        }
                        LinkButton(title: "Edit Sets") {
                            router.pop()
                        }
                    }
                }
            }
        }
        .overlay {
            if showDeleteConfirm, let session = activeSession {
                WTConfirmDialog(title: "Delete workout?",
                                message: "\(session.name) from \(session.date.mediumDate) will be removed from your history. This can't be undone. Badges you already earned stay.",
                                confirmTitle: "Delete",
                                onConfirm: {
                                    showDeleteConfirm = false
                                    workouts.delete(id: session.id)
                                    plans.sessionDeleted(session.id)
                                    router.confirm("Workout deleted")
                                    if sessionID == nil { router.popToRoot() } else { router.pop() }
                                },
                                onCancel: { showDeleteConfirm = false })
            }
        }
        .wtBackPill(sessionID == nil ? "Active Workout" : "Workout")
    }
}
