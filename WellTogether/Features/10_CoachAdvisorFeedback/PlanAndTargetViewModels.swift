import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for a coach's workout plan and an advisor's nutrition        │
// │ targets.  OWNER: Sayed Hadi (Coach & Advisor Feedback, Sprint 4)         │
// │ Online they are saved in the member's account (FeedbackCloudSync).       │
// │ In demo mode only the member on this device can receive them.            │
// └──────────────────────────────────────────────────────────────────────────┘

/// The form for a coach's workout plan.
@MainActor
@Observable
final class CoachPlanViewModel {
    var name = ""
    var note = ""
    private(set) var items: [RoutineExercise] = []
    var plansFirstDay = false
    var firstDay = Date()
    private(set) var showErrors = false
    private(set) var savedName: String?

    var hasEdits: Bool { !name.isEmpty || !note.isEmpty || !items.isEmpty }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The message under the plan's name.
    var nameError: String? {
        guard showErrors else { return nil }
        if trimmedName.isEmpty { return "Give the plan a name." }
        return trimmedName.count > PlanStore.maxNameLength ? "Use \(PlanStore.maxNameLength) characters or fewer." : nil
    }

    var listError: String? { showErrors && items.isEmpty ? "Add at least one exercise." : nil }

    /// Adds an exercise. An online one is sent with the plan, so the member can open it too.
    func add(_ exercise: Exercise) {
        items.append(RoutineExercise(exerciseID: exercise.id, loadKg: exercise.equipment == .bodyweight ? 0 : 10,
                                     online: exercise.isOnline ? exercise : nil))
    }

    func remove(_ id: String) { items.removeAll { $0.id == id } }

    /// Changes one exercise in the plan.
    func change(_ id: String, _ edit: (inout RoutineExercise) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        edit(&items[index])
    }

    /// Re-checks the role and roster, saves the plan for the member and tells them.
    func send(to memberID: String, role: UserRole?, coachName: String,
              plans: PlanStore, feedback: FeedbackStore, notifications: NotificationStore) -> Bool {
        showErrors = true
        guard role == .fitnessCoach, StaffRoster.canPlan(for: memberID), StaffRoster.isAssigned(memberID, to: .coach) else { return false }
        let routine = WorkoutRoutine(name: trimmedName, exercises: items, source: .coach,
                                     note: note.trimmingCharacters(in: .whitespacesAndNewlines))
        if let send = feedback.onCloud {
            guard PlanStore.isValid(routine) else { return false }
            send(.planned(routine, firstDay: plansFirstDay ? firstDay.startOfDay : nil, memberID: memberID))
            savedName = routine.name
            return true
        }
        guard plans.saveRoutine(routine) else { return false }
        if plansFirstDay { plans.plan(routineID: routine.id, on: firstDay) }
        notifications.add(AppNotification(kind: .planUpdate, title: "New workout plan from \(coachName)",
                                          body: routine.name, targetID: routine.id))
        savedName = routine.name
        return true
    }
}

/// The form for the targets an advisor sets.
@MainActor
@Observable
final class AdvisorTargetsViewModel {
    var calories = ""
    var protein = ""
    var carbs = ""
    var fat = ""
    private(set) var error: String?
    private(set) var isSaved = false
    private var loaded = false

    /// Fills the form once with the member's current targets.
    func load(_ targets: NutritionTargets) {
        guard !loaded else { return }
        loaded = true
        // Plain numbers: a thousands separator ("2,000") would be read back as 2.
        calories = String(Int(targets.calories.rounded()))
        protein = String(Int(targets.protein.rounded()))
        carbs = String(Int(targets.carbs.rounded()))
        fat = String(Int(targets.fat.rounded()))
    }

    func save(for memberID: String, role: UserRole?, advisorName: String,
              nutrition: NutritionStore, feedback: FeedbackStore, notifications: NotificationStore) -> Bool {
        error = nil
        guard role == .advisor, StaffRoster.canPlan(for: memberID), StaffRoster.isAssigned(memberID, to: .advisor) else {
            error = "You can only set targets for members assigned to you."
            return false
        }
        guard let kcal = Format.parse(calories), let p = Format.parse(protein),
              let c = Format.parse(carbs), let f = Format.parse(fat) else {
            error = "Fill in all four targets with numbers."
            return false
        }
        let targets = NutritionTargets(calories: kcal, protein: p, carbs: c, fat: f)
        guard targets.isValid else {
            error = "Use 1,000–6,000 kcal, up to 400 g protein, 900 g carbs and 300 g fat."
            return false
        }
        if let send = feedback.onCloud {
            send(.setTargets(targets, memberID: memberID))
            isSaved = true
            return true
        }
        nutrition.setTargets(targets, by: .advisor)
        notifications.add(AppNotification(kind: .planUpdate, title: "New nutrition targets",
                                          body: "\(advisorName) set \(Format.number(kcal)) kcal a day."))
        isSaved = true
        return true
    }
}
