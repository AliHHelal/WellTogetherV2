import Foundation

// Models shared by several Sprint 4 features. They live in Core so no feature owns another one's data.

/// Who created a plan or set a target. Shown to the member ("Set by your coach").
enum PlanSource: String, Codable, Hashable {
    case member
    case coach
    case advisor
    case assistant

    /// Tells the member who made the routine.
    var label: String {
        switch self {
        case .member: return "Created by you"
        case .coach: return "From your coach"
        case .advisor: return "From your advisor"
        case .assistant: return "Suggested by the assistant"
        }
    }
}

/// One exercise inside a routine. `exerciseID` is an id from `WorkoutStore`.
struct RoutineExercise: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var exerciseID: String
    var sets: Int = 3
    var reps: Int = 10
    var loadKg: Double = 0
    /// The whole exercise when a coach picked it from the online library, so the member gets its name and steps too.
    var online: Exercise? = nil
}

/// A reusable workout. Starting one creates a workout draft; it is never added to history by itself.
struct WorkoutRoutine: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var exercises: [RoutineExercise]
    var source: PlanSource = .member
    var note: String = ""
    var createdAt: Date = Date()

    var onlineExercises: [Exercise] { exercises.compactMap(\.online) }
}

/// A routine planned for one day.
struct ScheduledWorkout: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var routineID: String
    /// Always the start of the day.
    var day: Date
    /// The saved session that completed it. nil = still to do.
    var completedSessionID: String? = nil

    var isCompleted: Bool { completedSessionID != nil }
}

/// Steps and active minutes for one day, typed in by the member.
struct ActivityDay: Identifiable, Codable, Hashable {
    /// Start of the day this entry is for.
    var date: Date
    var steps: Int = 0
    var activeMinutes: Int = 0

    var id: String { date.dayKey }
}
