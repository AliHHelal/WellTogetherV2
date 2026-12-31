import Foundation
import Observation

/// The exercise library: search, filters and chosen exercises.
@Observable
@MainActor
final class ExerciseLibraryViewModel {
    var searchText: String = ""
    var selectedMuscleGroup: MuscleGroup? = nil
    var selectedEquipment: Equipment? = nil
    var selectedIDs: Set<String> = []
    var showReplaceConfirm = false
    let online = OnlineSearch<Exercise>()
    private let library: ExerciseSearching
    private var loadedPreselection = false

    init(library: ExerciseSearching = WgerExerciseService()) {
        self.library = library
    }

    /// Marks the exercises that another screen already chose.
    func loadPreselectionIfNeeded(from store: WorkoutStore) {
        guard !loadedPreselection else { return }
        loadedPreselection = true
        if !store.preselectedExerciseIDs.isEmpty {
            selectedIDs = Set(store.preselectedExerciseIDs)
            store.clearPreselection()
        }
    }

    /// The built-in exercises that match the search and both filters.
    func filteredExercises(from store: WorkoutStore) -> [Exercise] {
        store.allExercises.filter { ex in
            let matchesSearch = trimmedSearch.isEmpty || ex.name.localizedCaseInsensitiveContains(trimmedSearch)
            let matchesMuscle = selectedMuscleGroup == nil || ex.muscleGroup == selectedMuscleGroup
            let matchesEquip = selectedEquipment == nil || ex.equipment == selectedEquipment
            return matchesSearch && matchesMuscle && matchesEquip
        }
    }

    private var trimmedSearch: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Online library

    /// The online library has almost 1,000 exercises, so it needs a word or a muscle group first.
    var searchesOnline: Bool { trimmedSearch.count >= 3 || (trimmedSearch.isEmpty && selectedMuscleGroup != nil) }

    /// Changes whenever the online search must run again.
    var onlineKey: String { "\(trimmedSearch.lowercased())|\(selectedMuscleGroup?.rawValue ?? "")|\(online.attempt)" }

    /// Searches online and lets the store know the results.
    func searchOnline(store: WorkoutStore) async {
        await online.run(isWanted: searchesOnline) { [library, trimmedSearch, selectedMuscleGroup] in
            try await library.search(trimmedSearch, muscleGroup: selectedMuscleGroup)
        }
        if case .results(let exercises) = online.phase { store.show(exercises) }
    }

    /// Online results that fit the equipment filter and are not already in the list above them.
    func onlineExercises(from exercises: [Exercise], store: WorkoutStore) -> [Exercise] {
        let known = Set(store.allExercises.map(\.id))
        return exercises.filter { !known.contains($0.id) && (selectedEquipment == nil || $0.equipment == selectedEquipment) }
    }

    /// Chooses an exercise, or removes it if it was already chosen.
    func toggle(_ id: String) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }

    /// Built-in ones in list order, then the new online ones.
    func selectedExercises(from store: WorkoutStore) -> [Exercise] {
        let listed = store.allExercises.map(\.id).filter { selectedIDs.contains($0) }
        return (listed + selectedIDs.subtracting(listed).sorted()).compactMap(store.exercise(id:))
    }

    /// Starts a workout with the chosen exercises.
    func startWorkout(into store: WorkoutStore, router: Router) {
        let selected = selectedExercises(from: store)
        guard !selected.isEmpty else { return }
        store.startDraft(name: "Strength Session", exerciseIDs: selected.map(\.id))
        router.push(.workout(.activeWorkout))
    }

    /// Forgets the choice and goes back.
    func cancelAndBack(store: WorkoutStore, router: Router) {
        store.clearPreselection()
        router.pop()
    }
}

/// The planned sets on the exercise screen.
@Observable
@MainActor
final class ExerciseDetailsViewModel {
    var plannedSets: [WorkoutSet] = []
    private var loaded = false

    /// Begins with three sets of 10 repetitions.
    func loadIfNeeded(exercise: Exercise?) {
        guard !loaded, let exercise else { return }
        loaded = true
        let defaultLoad: Double = exercise.equipment == .bodyweight ? 0 : 10
        plannedSets = (0..<3).map { _ in WorkoutSet(loadKg: defaultLoad, reps: 10, completed: false) }
    }

    func addSet(defaultLoad: Double) {
        plannedSets.append(WorkoutSet(loadKg: defaultLoad, reps: 10, completed: false))
    }

    /// Removes the last set. One set always stays.
    func removeLastSet() {
        if plannedSets.count > 1 {
            plannedSets.removeLast()
        }
    }

    /// `loadText` is in the user's chosen unit; it is stored in kg.
    func updateSet(id: String, loadText: String, repsText: String, unit: WeightUnit = .kg) {
        guard let idx = plannedSets.firstIndex(where: { $0.id == id }) else { return }
        if let load = Format.parse(loadText), load >= 0 {
            plannedSets[idx].loadKg = unit.toKG(load)
        }
        if let reps = Int(repsText.trimmingCharacters(in: .whitespaces)), reps > 0 {
            plannedSets[idx].reps = reps
        }
    }

    /// Adds the exercise with its sets to the workout.
    func addToWorkout(exerciseID: String, into store: WorkoutStore, router: Router) {
        store.addExerciseToDraft(exerciseID, sets: plannedSets)
        store.clearPreselection()
        router.push(.workout(.activeWorkout))
    }
}

/// The workout in progress: sets, clock and rest timer.
@Observable
@MainActor
final class ActiveWorkoutViewModel {
    var sessionName: String = "Today's Workout"
    var exercises: [LoggedExercise] = []
    var elapsedSeconds: Int = 0
    var restSecondsRemaining: Int = 0
    var restTimerActive: Bool = false
    var validationError: String? = nil
    var showDiscardConfirm: Bool = false
    private var loadedDraftID: String? = nil

    /// Loads the workout from the store, unless it is already open.
    func load(from store: WorkoutStore) {
        if let draft = store.draftSession {
            if loadedDraftID != draft.id {
                loadedDraftID = draft.id
                sessionName = draft.name
                exercises = draft.exercises
                elapsedSeconds = max(draft.durationMinutes * 60, 0)
            }
        } else if exercises.isEmpty {
            store.startDraft(name: "Beginner Strength", exerciseIDs: ["ex-goblet-squat", "ex-pushup", "ex-db-row"])
            if let draft = store.draftSession {
                loadedDraftID = draft.id
                sessionName = draft.name
                exercises = draft.exercises
            }
        }
    }

    /// The workout time as minutes and seconds.
    var elapsedText: String {
        let mins = elapsedSeconds / 60
        let secs = elapsedSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    /// The rest time left as minutes and seconds.
    var restText: String {
        let mins = restSecondsRemaining / 60
        let secs = restSecondsRemaining % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var completedSetsCount: Int {
        exercises.flatMap(\.sets).filter(\.completed).count
    }

    var totalVolumeKg: Double {
        exercises.flatMap(\.sets).filter(\.completed).reduce(0) { $0 + Double($1.reps) * $1.loadKg }
    }

    /// Runs every second and moves both clocks.
    func tick() {
        elapsedSeconds += 1
        if restTimerActive && restSecondsRemaining > 0 {
            restSecondsRemaining -= 1
            if restSecondsRemaining == 0 {
                restTimerActive = false
            }
        }
    }

    /// Starts the rest timer.
    func startRest(seconds: Int = 60) {
        restSecondsRemaining = seconds
        restTimerActive = true
    }

    /// Stops the rest timer.
    func stopRest() {
        restTimerActive = false
        restSecondsRemaining = 0
    }

    /// Adds a set with the same numbers as the last one.
    func addSet(for exerciseID: String, defaultLoad: Double) {
        guard let idx = exercises.firstIndex(where: { $0.exerciseID == exerciseID }) else { return }
        let lastSet = exercises[idx].sets.last
        let newSet = WorkoutSet(
            loadKg: lastSet?.loadKg ?? defaultLoad,
            reps: lastSet?.reps ?? 10,
            completed: false
        )
        exercises[idx].sets.append(newSet)
    }

    /// Marks a set as done, or not done.
    func toggleCompleted(exerciseID: String, setID: String) {
        guard let eIdx = exercises.firstIndex(where: { $0.exerciseID == exerciseID }),
              let sIdx = exercises[eIdx].sets.firstIndex(where: { $0.id == setID }) else { return }
        exercises[eIdx].sets[sIdx].completed.toggle()
        validationError = nil
    }

    /// `text` is in the user's chosen unit; it is stored in kg.
    func updateLoad(exerciseID: String, setID: String, text: String, unit: WeightUnit = .kg) {
        guard let eIdx = exercises.firstIndex(where: { $0.exerciseID == exerciseID }),
              let sIdx = exercises[eIdx].sets.firstIndex(where: { $0.id == setID }) else { return }
        if let val = Format.parse(text), val >= 0 {
            exercises[eIdx].sets[sIdx].loadKg = unit.toKG(val)
        }
    }

    /// Saves the typed repetitions when they are a number above 0.
    func updateReps(exerciseID: String, setID: String, text: String) {
        guard let eIdx = exercises.firstIndex(where: { $0.exerciseID == exerciseID }),
              let sIdx = exercises[eIdx].sets.firstIndex(where: { $0.id == setID }) else { return }
        if let val = Int(text.trimmingCharacters(in: .whitespaces)), val > 0 {
            exercises[eIdx].sets[sIdx].reps = val
        }
    }

    /// Needs at least one finished set, then opens the summary.
    func finishWorkout(into store: WorkoutStore, router: Router) {
        guard completedSetsCount > 0 else {
            validationError = "Complete at least one set before finishing your workout."
            return
        }
        let durationMins = max(1, (elapsedSeconds + 59) / 60)
        let draft = WorkoutSession(
            id: loadedDraftID ?? UUID().uuidString,
            name: sessionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Workout Session" : sessionName,
            date: Date(),
            durationMinutes: durationMins,
            exercises: exercises
        )
        store.updateDraft(draft)
        router.push(.workout(.workoutSummary(sessionID: nil)))
    }

    /// Keeps the entered sets when the member leaves the screen, so they can resume from the dashboard.
    /// Does nothing after the workout was saved or discarded (there is no draft any more).
    func keepProgress(in store: WorkoutStore) {
        guard var draft = store.draftSession, draft.id == loadedDraftID else { return }
        draft.exercises = exercises
        draft.durationMinutes = max(1, (elapsedSeconds + 59) / 60)
        store.updateDraft(draft)
    }

    /// Deletes the workout in progress and returns to the first screen.
    func discardAndExit(store: WorkoutStore, router: Router) {
        store.clearDraft()
        router.popToRoot()
    }
}

/// The summary after a workout: the note and the save button.
@Observable
@MainActor
final class WorkoutSummaryViewModel {
    var noteText: String = ""
    /// Set once the draft has been saved. `WorkoutStore.save` clears the draft, so the view
    /// uses this id to keep showing the (now saved) session.
    var savedSessionID: String? = nil

    var isSaved: Bool { savedSessionID != nil }

    /// Saves the workout, completes its planned day and checks the badges.
    func save(session: WorkoutSession, into store: WorkoutStore, env: AppEnvironment) {
        guard savedSessionID == nil else { return }
        var updated = session
        updated.note = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        let scheduledID = store.draftScheduledID   // `save` clears it
        store.save(updated)
        if let scheduledID { env.plans.markCompleted(scheduledID: scheduledID, sessionID: updated.id) }
        env.refreshBadges()
        savedSessionID = updated.id
    }
}

/// The time filter of the workout history.
@Observable
@MainActor
final class WorkoutHistoryViewModel {
    /// The periods the member can choose.
    enum Period: String, CaseIterable, Identifiable, Hashable {
        case week = "7 Days"
        case month = "30 Days"
        case all = "All"
        case custom = "Custom"
        var id: String { rawValue }
    }

    var selectedPeriod: Period = .all
    var customStart: Date = Date().daysAgo(14)
    var customEnd: Date = Date()

    /// The workouts inside the chosen period.
    func filteredSessions(from store: WorkoutStore) -> [WorkoutSession] {
        let all = store.sortedSessions
        switch selectedPeriod {
        case .week:
            return all.filter { $0.date >= Date().startOfDay.daysAgo(6) }
        case .month:
            return all.filter { $0.date >= Date().startOfDay.daysAgo(29) }
        case .all:
            return all
        case .custom:
            let start = min(customStart, customEnd).startOfDay
            let end = Calendar.current.date(byAdding: .day, value: 1, to: max(customStart, customEnd).startOfDay) ?? max(customStart, customEnd)
            return all.filter { $0.date >= start && $0.date < end }
        }
    }
}
