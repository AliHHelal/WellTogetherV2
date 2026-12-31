import Foundation
import Observation

// ┌─────────────────────────────────────────────────────────────────────────┐
// │ WorkoutStore — exercise library + saved workout sessions.               │
// │ OWNER: Amjad Hussain (Feature 2).                                       │
// └─────────────────────────────────────────────────────────────────────────┘

/// The part of the body an exercise trains.
enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Hashable {
    case chest = "Chest"
    case back = "Back"
    case legs = "Legs"
    case shoulders = "Shoulders"
    case arms = "Arms"
    case core = "Core"
    case fullBody = "Full body"

    var id: String { rawValue }

    /// Shown when an exercise has no picture.
    var symbol: String {
        switch self {
        case .chest, .shoulders: return "figure.strengthtraining.traditional"
        case .back: return "figure.rower"
        case .legs: return "figure.run"
        case .arms: return "dumbbell.fill"
        case .core: return "figure.core.training"
        case .fullBody: return "figure.mixed.cardio"
        }
    }
}

/// What is needed to do an exercise.
enum Equipment: String, Codable, CaseIterable, Identifiable, Hashable {
    case bodyweight = "Bodyweight"
    case dumbbells = "Dumbbells"
    case barbell = "Barbell"
    case machines = "Machines"
    case bands = "Resistance bands"
    case kettlebell = "Kettlebell"

    var id: String { rawValue }
    var title: String { rawValue }
}

/// One exercise, either built-in or from the online library.
struct Exercise: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let muscleGroup: MuscleGroup
    let equipment: Equipment
    let level: ExperienceLevel
    let steps: [String]
    /// A photo or drawing of the movement. nil = show the muscle group symbol.
    var imageURL: URL? = nil
    /// Who made an online exercise and its licence. Always shown with the exercise.
    var credit: String? = nil

    static let onlinePrefix = "wger-"
    var isOnline: Bool { id.hasPrefix(Self.onlinePrefix) }

    /// "Legs · Barbell · Beginner". The online library doesn't rate how hard an exercise is.
    var summary: String {
        ([muscleGroup.rawValue, equipment.title] + (isOnline ? [] : [level.title])).joined(separator: " · ")
    }
}

/// One set: weight, repetitions and whether it is done.
struct WorkoutSet: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var loadKg: Double
    var reps: Int
    var completed: Bool = true
}

/// An exercise inside a workout, with its sets.
struct LoggedExercise: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var exerciseID: String
    var sets: [WorkoutSet]
}

/// One workout with its exercises, time and note.
struct WorkoutSession: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var date: Date
    var durationMinutes: Int
    var exercises: [LoggedExercise]
    var note: String = ""

    private var completedSets: [WorkoutSet] { exercises.flatMap { $0.sets }.filter { $0.completed } }

    var totalSets: Int { completedSets.count }
    var totalReps: Int { completedSets.reduce(0) { $0 + $1.reps } }
    /// sets × repetitions × load, summed over completed sets (design doc definition).
    var volumeKg: Double { completedSets.reduce(0) { $0 + Double($1.reps) * $1.loadKg } }
}

/// A set beats another when it is heavier, or has more repetitions at the same weight.
extension WorkoutSet {
    func beats(_ other: WorkoutSet) -> Bool {
        loadKg == other.loadKg ? reps > other.reps : loadKg > other.loadKg
    }
}

/// The heaviest set of one exercise.
struct BestLift: Identifiable, Hashable {
    let exerciseID: String
    let set: WorkoutSet
    let date: Date
    var id: String { exerciseID }
}

/// Keeps the saved workouts, the workout in progress and the exercise list.
@Observable
final class WorkoutStore {
    private static let storageKey = "workout.sessions"

    let exercises: [Exercise] = WorkoutSeed.exercises
    private(set) var sessions: [WorkoutSession]

    /// Set by Recommendations → "Use This Workout". The Exercise Library shows these as ticked
    /// when it opens, then calls `clearPreselection()`.
    var preselectedExerciseIDs: [String] = []

    /// The planned workout (`PlanStore.schedule`) the draft was started from, if any.
    private(set) var draftScheduledID: String?

    /// In-progress or pending-review workout session (never added to `sessions` until `save(_:)`).
    var draftSession: WorkoutSession?

    /// Exercises the member added from the online library, so workouts that use them always have a name and steps.
    private(set) var savedExercises: [Exercise]
    private static let savedExercisesKey = "workout.savedExercises"

    /// Online: sends the change to the database (WorkoutCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    /// Loads the saved workouts. Demo mode starts with sample ones.
    init() {
        let saved: [WorkoutSession] = Persistence.load([WorkoutSession].self, key: Self.storageKey) ?? []
        sessions = saved.isEmpty && Persistence.usesDemoData ? WorkoutSeed.sessions() : saved
        savedExercises = Persistence.load([Exercise].self, key: Self.savedExercisesKey) ?? []
    }

    func exercise(id: String) -> Exercise? {
        exercises.first { $0.id == id } ?? savedExercises.first { $0.id == id } ?? found[id]
    }

    /// Built-in exercises first, then the online ones the member used before.
    var allExercises: [Exercise] { exercises + savedExercises }

    /// Online exercises seen since the app was opened. Only the ones that are used are saved.
    private var found: [String: Exercise] = [:]

    /// Makes search results (or another member's exercises) available by id.
    func show(_ results: [Exercise]) {
        for exercise in results { found[exercise.id] = exercise }
    }

    /// Keeps an online exercise once it is used in a workout or a routine.
    func saveIfOnline(_ exerciseID: String) {
        guard let exercise = found[exerciseID], !allExercises.contains(where: { $0.id == exerciseID }) else { return }
        savedExercises.append(exercise)
        persist()
    }

    /// Saves on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(sessions, key: Self.storageKey)
        Persistence.save(savedExercises, key: Self.savedExercisesKey)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(sessions remote: [WorkoutSession]) { sessions = remote }
    func apply(savedExercises remote: [Exercise]) { savedExercises = remote }

    func session(id: String) -> WorkoutSession? { sessions.first { $0.id == id } }

    var sortedSessions: [WorkoutSession] { sessions.sorted { $0.date > $1.date } }
    var latestSession: WorkoutSession? { sortedSessions.first }

    /// The workouts of the current week.
    var sessionsThisWeek: [WorkoutSession] {
        let week = Date().weekInterval
        return sessions.filter { week.contains($0.date) }
    }

    /// The workouts of the last days, with today included.
    func sessions(inLast days: Int) -> [WorkoutSession] {
        let start = Date().startOfDay.daysAgo(max(days - 1, 0))
        return sessions.filter { $0.date >= start }
    }

    /// Starts a new workout. Each exercise begins with three empty sets.
    func startDraft(name: String = "Custom Workout", exerciseIDs: [String]) {
        let logged = exerciseIDs.compactMap { id -> LoggedExercise? in
            guard let ex = exercise(id: id) else { return nil }
            saveIfOnline(id)
            let defaultLoad: Double = ex.equipment == .bodyweight ? 0 : 10
            let defaultSets = (0..<3).map { _ in WorkoutSet(loadKg: defaultLoad, reps: 10, completed: false) }
            return LoggedExercise(exerciseID: id, sets: defaultSets)
        }
        draftSession = WorkoutSession(
            id: UUID().uuidString,
            name: name,
            date: Date(),
            durationMinutes: 0,
            exercises: logged
        )
        draftScheduledID = nil
        clearPreselection()
    }

    /// Starts a draft from a saved routine. Every set starts unticked.
    func startDraft(routine: WorkoutRoutine, scheduledID: String?) {
        let logged = routine.exercises.filter { exercise(id: $0.exerciseID) != nil }.map { item -> LoggedExercise in
            saveIfOnline(item.exerciseID)
            return LoggedExercise(exerciseID: item.exerciseID, sets: (0..<max(item.sets, 1)).map { _ in
                WorkoutSet(loadKg: item.loadKg, reps: item.reps, completed: false)
            })
        }
        draftSession = WorkoutSession(id: UUID().uuidString, name: routine.name, date: Date(),
                                      durationMinutes: 0, exercises: logged)
        draftScheduledID = scheduledID
        clearPreselection()
    }

    /// Adds an exercise to the workout in progress, or starts a new one.
    func addExerciseToDraft(_ exerciseID: String, sets: [WorkoutSet]) {
        saveIfOnline(exerciseID)
        let cleanSets = sets.isEmpty ? [WorkoutSet(loadKg: 0, reps: 10, completed: false)] : sets
        if var draft = draftSession {
            if let idx = draft.exercises.firstIndex(where: { $0.exerciseID == exerciseID }) {
                draft.exercises[idx].sets.append(contentsOf: cleanSets)
            } else {
                draft.exercises.append(LoggedExercise(exerciseID: exerciseID, sets: cleanSets))
            }
            draftSession = draft
        } else {
            let exName = exercise(id: exerciseID)?.name ?? "Workout"
            draftSession = WorkoutSession(
                id: UUID().uuidString,
                name: exName,
                date: Date(),
                durationMinutes: 0,
                exercises: [LoggedExercise(exerciseID: exerciseID, sets: cleanSets)]
            )
        }
    }

    func updateDraft(_ session: WorkoutSession) {
        draftSession = session
    }

    /// Removes the workout in progress.
    func clearDraft() {
        draftSession = nil
        draftScheduledID = nil
    }

    /// Saves a finished session (once). Call `env.refreshBadges()` afterwards.
    func save(_ session: WorkoutSession) {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
        } else {
            sessions.append(session)
        }
        if draftSession?.id == session.id {
            draftSession = nil
            draftScheduledID = nil
        }
        persist()
    }

    /// Deletes a saved session for good. Ask first, and call `plans.sessionDeleted(id)` afterwards.
    func delete(id: String) {
        sessions.removeAll { $0.id == id }
        persist()
    }

    // MARK: Best lifts

    /// The heaviest completed set of an exercise. The same load is decided by repetitions, so
    /// bodyweight exercises (0 kg) rank by repetitions.
    func bestLift(exerciseID: String, before date: Date = .distantFuture, excluding sessionID: String? = nil) -> BestLift? {
        var best: BestLift?
        for session in sessions where session.id != sessionID && session.date < date {
            for logged in session.exercises where logged.exerciseID == exerciseID {
                for set in logged.sets where set.completed {
                    if best == nil || set.beats(best!.set) {
                        best = BestLift(exerciseID: exerciseID, set: set, date: session.date)
                    }
                }
            }
        }
        return best
    }

    /// Best lift of every exercise done so far, most recent first.
    var bestLifts: [BestLift] {
        let ids = Set(sessions.flatMap { $0.exercises.map(\.exerciseID) })
        return ids.compactMap { bestLift(exerciseID: $0) }
            .sorted { $0.date == $1.date ? $0.exerciseID < $1.exerciseID : $0.date > $1.date }
    }

    /// Exercises in this session that beat every earlier session. A first attempt is not a record.
    func newBestExerciseIDs(in session: WorkoutSession) -> [String] {
        session.exercises.compactMap { logged in
            guard let previous = bestLift(exerciseID: logged.exerciseID, before: session.date, excluding: session.id),
                  logged.sets.contains(where: { $0.completed && $0.beats(previous.set) }) else { return nil }
            return logged.exerciseID
        }
    }

    func clearPreselection() { preselectedExerciseIDs = [] }
}

// MARK: - Seed data

/// Sample exercises and workouts.
enum WorkoutSeed {
    /// Public-domain photos from github.com/yuhonas/free-exercise-db.
    private static func picture(_ name: String) -> URL? {
        URL(string: "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/\(name)/0.jpg")
    }

    static let exercises: [Exercise] = [
        Exercise(id: "ex-pushup", name: "Push-up", muscleGroup: .chest, equipment: .bodyweight, level: .beginner,
                 steps: ["Start in a high plank with hands under shoulders.", "Lower your chest toward the floor with a straight body.", "Press back up without letting your hips sag."],
                 imageURL: picture("Pushups")),
        Exercise(id: "ex-goblet-squat", name: "Goblet Squat", muscleGroup: .legs, equipment: .dumbbells, level: .beginner,
                 steps: ["Hold one dumbbell at your chest.", "Sit your hips back and down, keeping your chest tall.", "Drive through your heels to stand."],
                 imageURL: picture("Goblet_Squat")),
        Exercise(id: "ex-bodyweight-squat", name: "Bodyweight Squat", muscleGroup: .legs, equipment: .bodyweight, level: .beginner,
                 steps: ["Stand with feet shoulder-width apart.", "Sit your hips back and down.", "Stand up tall."],
                 imageURL: picture("Bodyweight_Squat")),
        Exercise(id: "ex-db-row", name: "Dumbbell Row", muscleGroup: .back, equipment: .dumbbells, level: .beginner,
                 steps: ["Hinge forward with one hand on a bench.", "Pull the dumbbell toward your hip.", "Lower with control."],
                 imageURL: picture("One-Arm_Dumbbell_Row")),
        Exercise(id: "ex-band-pullapart", name: "Band Pull-Apart", muscleGroup: .back, equipment: .bands, level: .beginner,
                 steps: ["Hold a band at chest height with straight arms.", "Pull it apart by squeezing your shoulder blades.", "Return slowly."],
                 imageURL: picture("Band_Pull_Apart")),
        Exercise(id: "ex-shoulder-press", name: "Dumbbell Shoulder Press", muscleGroup: .shoulders, equipment: .dumbbells, level: .beginner,
                 steps: ["Hold dumbbells at shoulder height.", "Press overhead until arms are straight.", "Lower back to shoulders."],
                 imageURL: picture("Dumbbell_Shoulder_Press")),
        Exercise(id: "ex-glute-bridge", name: "Glute Bridge", muscleGroup: .legs, equipment: .bodyweight, level: .beginner,
                 steps: ["Lie on your back with knees bent.", "Push through your heels to lift your hips.", "Lower with control."],
                 imageURL: picture("Butt_Lift_Bridge")),
        Exercise(id: "ex-plank", name: "Plank", muscleGroup: .core, equipment: .bodyweight, level: .beginner,
                 steps: ["Rest on forearms and toes with a straight body.", "Brace your core and breathe steadily.", "Hold, then rest."],
                 imageURL: picture("Plank")),
        Exercise(id: "ex-bird-dog", name: "Bird Dog", muscleGroup: .core, equipment: .bodyweight, level: .beginner,
                 steps: ["Start on hands and knees.", "Extend opposite arm and leg.", "Return and switch sides."]),
        Exercise(id: "ex-curl", name: "Dumbbell Curl", muscleGroup: .arms, equipment: .dumbbells, level: .beginner,
                 steps: ["Stand holding dumbbells at your sides.", "Curl them toward your shoulders.", "Lower slowly."],
                 imageURL: picture("Dumbbell_Bicep_Curl")),
        Exercise(id: "ex-lunge", name: "Reverse Lunge", muscleGroup: .legs, equipment: .bodyweight, level: .intermediate,
                 steps: ["Step one foot back and lower your knee.", "Keep your front knee over your ankle.", "Push through the front foot to stand."],
                 imageURL: picture("Dumbbell_Rear_Lunge")),
        Exercise(id: "ex-bench-press", name: "Barbell Bench Press", muscleGroup: .chest, equipment: .barbell, level: .intermediate,
                 steps: ["Lie on a bench with feet flat.", "Lower the bar to mid-chest.", "Press up until arms are straight."],
                 imageURL: picture("Barbell_Bench_Press_-_Medium_Grip")),
        Exercise(id: "ex-deadlift", name: "Romanian Deadlift", muscleGroup: .back, equipment: .barbell, level: .intermediate,
                 steps: ["Hold the bar at hip height.", "Push your hips back with a flat back.", "Squeeze your glutes to stand tall."],
                 imageURL: picture("Romanian_Deadlift")),
        Exercise(id: "ex-kb-swing", name: "Kettlebell Swing", muscleGroup: .fullBody, equipment: .kettlebell, level: .intermediate,
                 steps: ["Hinge and swing the bell back between your legs.", "Snap your hips forward.", "Let the bell float to chest height."],
                 imageURL: picture("One-Arm_Kettlebell_Swings")),
        Exercise(id: "ex-lat-pulldown", name: "Lat Pulldown", muscleGroup: .back, equipment: .machines, level: .beginner,
                 steps: ["Grip the bar slightly wider than shoulders.", "Pull it to your upper chest.", "Return with control."],
                 imageURL: picture("Wide-Grip_Lat_Pulldown")),
        Exercise(id: "ex-leg-press", name: "Leg Press", muscleGroup: .legs, equipment: .machines, level: .beginner,
                 steps: ["Place feet shoulder-width on the platform.", "Lower until knees are at about 90°.", "Press back without locking out."],
                 imageURL: picture("Leg_Press")),
    ]

    /// Four sessions in the last two weeks; exactly one falls in the current week so Home shows "1 / 3".
    static func sessions() -> [WorkoutSession] {
        let now = Date()
        /// Builds one sample workout from short values.
        func session(_ id: String, _ name: String, daysAgo: Int, minutes: Int, _ items: [(String, [(Double, Int)])]) -> WorkoutSession {
            WorkoutSession(
                id: id, name: name, date: now.daysAgo(daysAgo), durationMinutes: minutes,
                exercises: items.map { item in
                    LoggedExercise(exerciseID: item.0, sets: item.1.map { WorkoutSet(loadKg: $0.0, reps: $0.1) })
                }
            )
        }

        let weekStart = now.weekInterval.start
        let daysIntoWeek = Calendar.current.dateComponents([.day], from: weekStart, to: now.startOfDay).day ?? 0
        let thisWeek = max(0, daysIntoWeek)

        return [
            session("ws-1", "Beginner Strength A", daysAgo: thisWeek, minutes: 42,
                    [("ex-goblet-squat", [(12, 10), (12, 10), (12, 8)]), ("ex-pushup", [(0, 10), (0, 8), (0, 8)]), ("ex-db-row", [(10, 10), (10, 10)])]),
            session("ws-2", "Beginner Strength B", daysAgo: thisWeek + 3, minutes: 38,
                    [("ex-shoulder-press", [(8, 10), (8, 10)]), ("ex-glute-bridge", [(0, 15), (0, 15)]), ("ex-plank", [(0, 1), (0, 1)])]),
            session("ws-3", "Full-Body Basics", daysAgo: thisWeek + 6, minutes: 45,
                    [("ex-goblet-squat", [(10, 10), (10, 10)]), ("ex-db-row", [(8, 12), (8, 12)]), ("ex-pushup", [(0, 8), (0, 8)])]),
            session("ws-4", "Core & Legs", daysAgo: thisWeek + 10, minutes: 30,
                    [("ex-bodyweight-squat", [(0, 15), (0, 15)]), ("ex-bird-dog", [(0, 10), (0, 10)])]),
        ]
    }
}
