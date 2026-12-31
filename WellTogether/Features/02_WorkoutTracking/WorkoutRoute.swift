import SwiftUI

/// Feature 2 · Amjad Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum WorkoutRoute: FeatureRoute {
    case dashboard
    case exerciseLibrary
    case exerciseDetails(exerciseID: String)
    case activeWorkout
    case workoutSummary(sessionID: String?)
    case workoutHistory
    case editWorkout(sessionID: String)
    case routines
    case routineEditor(routineID: String?)
    case activityLog

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .dashboard: WorkoutDashboardView()
        case .exerciseLibrary: ExerciseLibraryView()
        case .exerciseDetails(let exerciseID): ExerciseDetailsView(exerciseID: exerciseID)
        case .activeWorkout: ActiveWorkoutView()
        case .workoutSummary(let sessionID): WorkoutSummaryView(sessionID: sessionID)
        case .workoutHistory: WorkoutHistoryView()
        case .editWorkout(let sessionID): EditWorkoutView(sessionID: sessionID)
        case .routines: RoutinesView()
        case .routineEditor(let routineID): RoutineEditorView(routineID: routineID)
        case .activityLog: ActivityLogView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [WorkoutRoute] {
        [
            .dashboard,
            .exerciseLibrary,
            .exerciseDetails(exerciseID: "ex-pushup"),
            .activeWorkout,
            .workoutSummary(sessionID: "ws-1"),
            .workoutHistory,
            .editWorkout(sessionID: "ws-1"),
            .routines,
            .routineEditor(routineID: nil),
            .activityLog,
        ]
    }
}
