import Foundation
import Observation

/// One set as short text.
extension WorkoutSet {
    /// "12 kg × 10" or "15 reps" for bodyweight.
    func shortText(settings: SettingsStore) -> String {
        loadKg > 0 ? "\(settings.weightText(loadKg)) × \(reps)" : "\(reps) reps"
    }
}

/// Makes a routine from a workout the member already did.
extension WorkoutRoutine {
    /// Builds a routine from a saved session: the number of completed sets and the last completed set of each exercise.
    init(session: WorkoutSession) {
        self.init(name: String(session.name.prefix(PlanStore.maxNameLength)),
                  exercises: session.exercises.compactMap { logged in
                      let done = logged.sets.filter(\.completed)
                      guard let last = done.last else { return nil }
                      return RoutineExercise(exerciseID: logged.exerciseID, sets: done.count, reps: last.reps, loadKg: last.loadKg)
                  })
    }
}

/// Form state for creating or editing a routine.
@Observable
@MainActor
final class RoutineEditorViewModel {
    var name = ""
    var note = ""
    private(set) var items: [RoutineExercise] = []
    /// Load fields in the member's unit, keyed by item id.
    var loadTexts: [String: String] = [:]
    private(set) var showErrors = false

    private var original: WorkoutRoutine?
    private var loaded = false
    private var changedList = false

    /// Fills the form when an existing routine is edited. Runs only once.
    func load(routineID: String?, plans: PlanStore, unit: WeightUnit) {
        guard !loaded else { return }
        loaded = true
        guard let routineID, let routine = plans.routine(id: routineID) else { return }
        original = routine
        name = routine.name
        note = routine.note
        items = routine.exercises
        for item in items { loadTexts[item.id] = FieldText.number(unit.fromKG(item.loadKg), decimals: 1) }
    }

    /// True when leaving would lose something.
    var hasChanges: Bool {
        changedList || name != (original?.name ?? "") || note != (original?.note ?? "")
    }

    /// Adds an exercise. Bodyweight exercises start at 0 kg and the others at 10 kg.
    func add(_ exercise: Exercise, unit: WeightUnit) {
        let item = RoutineExercise(exerciseID: exercise.id, loadKg: exercise.equipment == .bodyweight ? 0 : 10)
        items.append(item)
        loadTexts[item.id] = FieldText.number(unit.fromKG(item.loadKg), decimals: 1)
        changedList = true
    }

    /// Removes an exercise from the routine.
    func remove(id: String) {
        items.removeAll { $0.id == id }
        loadTexts[id] = nil
        changedList = true
    }

    func setSets(_ value: Int, id: String) { update(id) { $0.sets = value } }
    func setReps(_ value: Int, id: String) { update(id) { $0.reps = value } }
    /// Keeps the weight exactly as it is typed.
    func setLoadText(_ text: String, id: String) {
        guard loadTexts[id] != text else { return }
        loadTexts[id] = text
        changedList = true
    }

    /// Changes one exercise in the list.
    private func update(_ id: String, _ change: (inout RoutineExercise) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
        changedList = true
    }

    // MARK: Validation

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The message under the name field.
    var nameError: String? {
        guard showErrors else { return nil }
        if trimmedName.isEmpty { return "Give your routine a name." }
        return trimmedName.count > PlanStore.maxNameLength ? "Use \(PlanStore.maxNameLength) characters or fewer." : nil
    }

    var listError: String? {
        showErrors && items.isEmpty ? "Add at least one exercise." : nil
    }

    /// The message under a weight field.
    func loadError(id: String) -> String? {
        guard showErrors else { return nil }
        return parsedLoad(id) == nil ? "Enter 0 or more." : nil
    }

    /// Reads the weight. nil when it is not a number from 0 to 1,000.
    private func parsedLoad(_ id: String) -> Double? {
        guard let value = Format.parse(loadTexts[id] ?? ""), value >= 0, value <= 1_000 else { return nil }
        return value
    }

    /// Validates and saves. Returns true when the routine was stored.
    func save(into plans: PlanStore, workouts: WorkoutStore, unit: WeightUnit) -> Bool {
        showErrors = true
        var exercises = items
        for index in exercises.indices {
            guard let load = parsedLoad(exercises[index].id) else { return false }
            exercises[index].loadKg = unit.toKG(load)
        }
        var routine = original ?? WorkoutRoutine(name: trimmedName, exercises: exercises)
        routine.name = trimmedName
        routine.exercises = exercises
        routine.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard PlanStore.isValid(routine) else { return false }
        for exercise in exercises { workouts.saveIfOnline(exercise.exerciseID) }
        return plans.saveRoutine(routine)
    }
}

/// Edits a copy of a saved session and writes it back only on Save.
@Observable
@MainActor
final class EditWorkoutViewModel {
    var draft: WorkoutSession?
    var durationText = ""
    private(set) var error: String?
    /// Fields that currently hold something that isn't a valid number.
    private var invalidFields: Set<String> = []

    /// Copies the saved workout into the form. Runs only once.
    func load(sessionID: String, from store: WorkoutStore) {
        guard draft == nil, let session = store.session(id: sessionID) else { return }
        draft = session
        durationText = "\(session.durationMinutes)"
    }

    /// Checks the typed weight and saves it in kg.
    func updateLoad(setID: String, text: String, unit: WeightUnit) {
        let value = Format.parse(text)
        let isValid = value.map { $0 >= 0 && $0 <= 2_500 } ?? false
        mark("load-" + setID, valid: isValid)
        if isValid, let value { change(setID) { $0.loadKg = unit.toKG(value) } }
    }

    /// Checks the typed repetitions and saves them.
    func updateReps(setID: String, text: String) {
        let value = Int(text.trimmingCharacters(in: .whitespaces))
        let isValid = value.map { $0 > 0 && $0 <= 1_000 } ?? false
        mark("reps-" + setID, valid: isValid)
        if isValid, let value { change(setID) { $0.reps = value } }
    }

    func toggle(setID: String) { change(setID) { $0.completed.toggle() } }

    private func mark(_ field: String, valid: Bool) {
        if valid { invalidFields.remove(field) } else { invalidFields.insert(field) }
    }

    /// Finds one set in any exercise and changes it.
    private func change(_ setID: String, _ edit: (inout WorkoutSet) -> Void) {
        guard var session = draft else { return }
        for e in session.exercises.indices {
            if let s = session.exercises[e].sets.firstIndex(where: { $0.id == setID }) {
                edit(&session.exercises[e].sets[s])
            }
        }
        draft = session
    }

    /// Checks everything, then replaces the saved workout.
    func save(into store: WorkoutStore) -> Bool {
        guard var session = draft else { return false }
        let name = session.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { error = "Give the workout a name."; return false }
        guard let minutes = Int(durationText.trimmingCharacters(in: .whitespaces)), (1...1_440).contains(minutes) else {
            error = "Enter a duration between 1 and 1,440 minutes."; return false
        }
        guard invalidFields.isEmpty else { error = "Check the sets: every load and repetition needs a number."; return false }
        guard session.totalSets > 0 else {
            error = "Keep at least one completed set, or delete the workout instead."; return false
        }
        session.name = name
        session.durationMinutes = minutes
        store.save(session)
        return true
    }
}

/// The form for a day's steps and active minutes.
@Observable
@MainActor
final class ActivityLogViewModel {
    private(set) var date = Date().startOfDay
    var stepsText = ""
    var minutesText = ""
    private(set) var showErrors = false
    private(set) var savedMessage: String?

    /// Shows what was saved for the chosen day.
    func load(_ day: Date, from store: ActivityStore) {
        date = day.startOfDay
        let entry = store.day(date)
        stepsText = entry.steps > 0 ? "\(entry.steps)" : ""
        minutesText = entry.activeMinutes > 0 ? "\(entry.activeMinutes)" : ""
        showErrors = false
        savedMessage = nil
    }

    /// Reads a whole number. An empty field counts as 0.
    private func parsed(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? 0 : Int(trimmed)
    }

    /// The message under the steps field.
    var stepsError: String? {
        guard showErrors else { return nil }
        guard let value = parsed(stepsText), (0...ActivityStore.maxSteps).contains(value) else {
            return "Enter a whole number up to 100,000."
        }
        return nil
    }

    /// The message under the minutes field.
    var minutesError: String? {
        guard showErrors else { return nil }
        guard let value = parsed(minutesText), (0...ActivityStore.maxActiveMinutes).contains(value) else {
            return "Enter whole minutes, up to 1,440."
        }
        return nil
    }

    /// Checks both numbers and saves them.
    func save(into store: ActivityStore) -> Bool {
        showErrors = true
        savedMessage = nil
        guard let steps = parsed(stepsText), let minutes = parsed(minutesText),
              store.save(steps: steps, activeMinutes: minutes, on: date) else { return false }
        savedMessage = "Saved for \(date.shortDay)."
        return true
    }

    /// Deletes the day's entry and empties the form.
    func remove(from store: ActivityStore) {
        store.remove(on: date)
        load(date, from: store)
    }
}
