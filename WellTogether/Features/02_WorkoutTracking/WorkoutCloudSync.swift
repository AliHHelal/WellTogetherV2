import Foundation

/// Workouts, saved online exercises, routines, planned days and daily activity, online.
/// OWNER: Amjad Hussain (Workout Tracking)
final class WorkoutCloudSync: FeatureSync {
    private let env: AppEnvironment
    private let context: CloudContext

    private let sessions: SyncedCollection<WorkoutSession>
    private let exercises: SyncedCollection<Exercise>
    private let routines: SyncedCollection<WorkoutRoutine>
    private let schedule: SyncedCollection<ScheduledWorkout>
    private let activity: SyncedCollection<ActivityDay>

    /// Connects each list with the member's own collection in Firestore.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
        sessions = SyncedCollection(context.mine("workouts"), context: context)
        exercises = SyncedCollection(context.mine("exercises"), context: context)
        routines = SyncedCollection(context.mine("routines"), context: context)
        schedule = SyncedCollection(context.mine("schedule"), context: context)
        activity = SyncedCollection(context.mine("activity"), context: context)
    }

    /// Loads the member's data, then sends every later change to Firestore.
    func start() {
        guard context.role == .member else { return }
        sessions.start { [weak self] in self?.env.workouts.apply(sessions: Array($0.values)) }
        exercises.start { [weak self] in self?.env.workouts.apply(savedExercises: $0.values.sorted { $0.name < $1.name }) }
        routines.start { [weak self] in
            self?.env.workouts.show($0.values.flatMap(\.onlineExercises))   // from the coach
            self?.env.plans.apply(routines: Array($0.values))
        }
        schedule.start { [weak self] in self?.env.plans.apply(schedule: Array($0.values)) }
        activity.start { [weak self] in self?.env.activity.apply($0) }

        env.workouts.onChange = { [weak self] in
            guard let self else { return }
            sessions.push(env.workouts.sessions, id: \.id)
            exercises.push(env.workouts.savedExercises, id: \.id)
        }
        env.plans.onChange = { [weak self] in
            guard let self else { return }
            routines.push(env.plans.routines, id: \.id)
            schedule.push(env.plans.schedule, id: \.id)
        }
        env.activity.onChange = { [weak self] in
            guard let self else { return }
            activity.push(env.activity.days)
        }
    }

    /// Stops listening for changes.
    func stop() {
        sessions.stop()
        exercises.stop()
        routines.stop()
        schedule.stop()
        activity.stop()
    }

    func writesToDeleteEverything() async throws -> [CloudWrite] {
        try await context.deletesForMine(["workouts", "exercises", "routines", "schedule", "activity"])
    }
}
