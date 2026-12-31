import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ PlanStore — saved routines and the workouts planned for each day.        │
// │ SHARED (Sprint 4). Who uses it:                                          │
// │  • Workout Tracking (Amjad)  — create, edit, schedule, start a routine   │
// │  • Coach Feedback (Sayed)    — a coach adds a routine for the member     │
// │  • Recommendations (Ali)     — saves an AI plan the member accepted      │
// │ Nothing here writes to workout history. Only WorkoutStore.save does.     │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the member's routines and the days they are planned for.
@Observable
final class PlanStore {
    static let maxNameLength = 40

    private(set) var routines: [WorkoutRoutine]
    private(set) var schedule: [ScheduledWorkout]

    /// Online: sends the change to the database (WorkoutCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "plans.v1"

    /// What is saved on the device.
    private struct Snapshot: Codable {
        var routines: [WorkoutRoutine]
        var schedule: [ScheduledWorkout]
    }

    /// Loads the saved routines and planned days.
    init() {
        let saved = Persistence.load(Snapshot.self, key: Self.key)
        routines = saved?.routines ?? []
        schedule = saved?.schedule ?? []
    }

    // MARK: Routines

    func routine(id: String) -> WorkoutRoutine? { routines.first { $0.id == id } }

    /// Newest first.
    var sortedRoutines: [WorkoutRoutine] { routines.sorted { $0.createdAt > $1.createdAt } }

    /// A routine needs a name and at least one exercise with at least one set and one repetition.
    static func isValid(_ routine: WorkoutRoutine) -> Bool {
        let name = routine.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && name.count <= maxNameLength
            && !routine.exercises.isEmpty
            && routine.exercises.allSatisfy { $0.sets > 0 && $0.reps > 0 && $0.loadKg >= 0 }
    }

    /// Adds the routine, or replaces the one with the same id. Returns false (and changes nothing) if it is not valid.
    @discardableResult
    func saveRoutine(_ routine: WorkoutRoutine) -> Bool {
        guard Self.isValid(routine) else { return false }
        var clean = routine
        clean.name = routine.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = routines.firstIndex(where: { $0.id == clean.id }) {
            routines[index] = clean
        } else {
            routines.append(clean)
        }
        persist()
        return true
    }

    /// Deletes a routine and everything still planned with it. Saved workouts are not touched.
    /// Ask for confirmation first (`WTConfirmDialog`).
    func deleteRoutine(id: String) {
        routines.removeAll { $0.id == id }
        schedule.removeAll { $0.routineID == id }
        persist()
    }

    // MARK: Schedule

    func scheduled(on date: Date) -> [ScheduledWorkout] {
        schedule.filter { $0.day.isSameDay(as: date) }
    }

    /// Today and later, not completed yet, soonest first.
    var upcoming: [ScheduledWorkout] {
        let today = Date().startOfDay
        return schedule.filter { !$0.isCompleted && $0.day >= today }.sorted { $0.day < $1.day }
    }

    /// Plans a routine for a day. Returns false for a past day, an unknown routine, or the same routine twice in a day.
    @discardableResult
    func plan(routineID: String, on date: Date) -> Bool {
        let day = date.startOfDay
        guard day >= Date().startOfDay, routine(id: routineID) != nil,
              !scheduled(on: day).contains(where: { $0.routineID == routineID }) else { return false }
        schedule.append(ScheduledWorkout(routineID: routineID, day: day))
        persist()
        return true
    }

    /// Removes one planned day. The routine itself stays.
    func unschedule(id: String) {
        schedule.removeAll { $0.id == id }
        persist()
    }

    /// Call after `WorkoutStore.save` when the session was started from a planned workout.
    func markCompleted(scheduledID: String, sessionID: String) {
        guard let index = schedule.firstIndex(where: { $0.id == scheduledID }) else { return }
        schedule[index].completedSessionID = sessionID
        persist()
    }

    /// Call after a workout is deleted, so its planned day goes back to "to do".
    func sessionDeleted(_ sessionID: String) {
        guard schedule.contains(where: { $0.completedSessionID == sessionID }) else { return }
        for index in schedule.indices where schedule[index].completedSessionID == sessionID {
            schedule[index].completedSessionID = nil
        }
        persist()
    }

    /// Saves on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(Snapshot(routines: routines, schedule: schedule), key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(routines remote: [WorkoutRoutine]) { routines = remote }
    func apply(schedule remote: [ScheduledWorkout]) { schedule = remote }
}
