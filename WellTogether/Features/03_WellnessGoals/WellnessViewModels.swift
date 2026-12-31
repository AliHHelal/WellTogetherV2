import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for the Wellness Goals forms.  OWNER: Amjad Hussain (Feature 3)│
// │                                                                          │
// │ MVVM split used by every form in the app:                                │
// │   View       — layout only, binds to the view model's fields             │
// │   ViewModel  — form state + validation + "build the model to save"       │
// │   Store      — keeps the data (UserDefaults today, Firestore later)      │
// │ The store is passed into `save(...)` so the view model has no globals    │
// │ and can be unit-tested with a plain `WellnessStore()`.                   │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Create Goal

/// The form for a new goal.
@MainActor
@Observable
final class CreateGoalViewModel {
    var name = ""
    private(set) var category: GoalCategory = .activity
    var targetText = FieldText.number(GoalCategory.activity.defaultTarget)
    var unit = GoalCategory.activity.defaultUnit
    var startDate = Date()
    var reminderEnabled = false
    private(set) var showErrors = false

    /// Changes the kind and fills in its usual target and unit.
    func setCategory(_ new: GoalCategory) {
        guard new != category else { return }
        category = new
        targetText = FieldText.number(new.defaultTarget)
        unit = new.defaultUnit
    }

    /// Water and sleep already exist as default goals. Their targets are edited on Goal Progress.
    var categoryAlreadyExists: Bool { category.hasFixedUnit }

    /// The message under the name field.
    var nameError: String? {
        guard showErrors else { return nil }
        return name.trimmingCharacters(in: .whitespaces).isEmpty ? "Give your goal a name." : nil
    }

    /// The message under the target field.
    var targetError: String? {
        guard showErrors else { return nil }
        guard let value = Format.parse(targetText), value > 0 else { return "Enter a number greater than 0." }
        return value > 100_000 ? "That target looks too large." : nil
    }

    /// The message under the unit field.
    var unitError: String? {
        guard showErrors else { return nil }
        return unit.trimmingCharacters(in: .whitespaces).isEmpty ? "Add a unit, for example minutes." : nil
    }

    /// True when the goal can be saved.
    var isValid: Bool {
        guard !categoryAlreadyExists else { return false }
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        guard let value = Format.parse(targetText), value > 0, value <= 100_000 else { return false }
        return !unit.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Validates and saves. Returns true when the goal was added.
    @discardableResult
    func save(into wellness: WellnessStore) -> Bool {
        showErrors = true
        guard isValid, let target = Format.parse(targetText) else { return false }
        wellness.addGoal(WellnessGoal(
            name: name.trimmingCharacters(in: .whitespaces),
            category: category,
            dailyTarget: target,
            unit: unit.trimmingCharacters(in: .whitespaces),
            startDate: startDate.startOfDay,
            reminderEnabled: reminderEnabled
        ))
        return true
    }
}

// MARK: - Daily check-in

/// The daily check-in form.
@MainActor
@Observable
final class DailyCheckInViewModel {
    var waterText = ""
    var sleepText = ""
    var mood: Mood?
    var note = ""
    /// Values for custom goals, keyed by goal id.
    var customTexts: [String: String] = [:]
    private(set) var showErrors = false
    private var loaded = false

    let date = Date().startOfDay

    /// Fills the form from today's saved check-in (once).
    func load(wellness: WellnessStore, settings: SettingsStore) {
        guard !loaded else { return }
        loaded = true
        let existing = wellness.todayCheckIn
        let unit = settings.volumeUnit
        let water = existing?.waterML ?? 0
        waterText = water > 0 ? FieldText.number(settings.volumeValue(water), decimals: unit.decimals) : ""
        let sleep = existing?.sleepHours ?? 0
        sleepText = sleep > 0 ? FieldText.number(sleep, decimals: 1) : ""
        mood = existing?.mood
        note = existing?.note ?? ""
        for goal in wellness.customGoals where goal.startDate.startOfDay <= date && !goal.isPaused {
            let value = existing?.customValues[goal.id] ?? 0
            customTexts[goal.id] = value > 0 ? FieldText.number(value, decimals: 1) : ""
        }
    }

    /// Adds to the water field in the member's unit (the "+250 ml" chips).
    func addWater(_ amount: Double, settings: SettingsStore) {
        let current = Format.parse(waterText) ?? 0
        let unit = settings.volumeUnit
        let total = current + amount
        waterText = FieldText.number(unit == .ml ? total.rounded() : (total * 10).rounded() / 10, decimals: unit.decimals)
    }

    // MARK: Validation

    /// Reads a number. An empty field counts as 0.
    private func parsed(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? 0 : Format.parse(trimmed)
    }

    /// The message under the water field.
    func waterError(settings: SettingsStore) -> String? {
        guard showErrors else { return nil }
        guard let value = parsed(waterText), value >= 0 else { return "Enter a number, or leave it empty." }
        return settings.volumeUnit.toML(value) > 10_000 ? "That is more than 10 litres. Please check it." : nil
    }

    /// The message under the sleep field.
    var sleepError: String? {
        guard showErrors else { return nil }
        guard let value = parsed(sleepText), value >= 0 else { return "Enter a number of hours." }
        return value > 24 ? "Sleep can't be more than 24 hours." : nil
    }

    /// The message under the field of an own goal.
    func customError(for goalID: String) -> String? {
        guard showErrors else { return nil }
        guard let value = parsed(customTexts[goalID] ?? ""), value >= 0 else { return "Enter a number, or leave it empty." }
        return nil
    }

    /// True when every field can be saved.
    private func isValid(settings: SettingsStore) -> Bool {
        guard let water = parsed(waterText), water >= 0, settings.volumeUnit.toML(water) <= 10_000 else { return false }
        guard let sleep = parsed(sleepText), sleep >= 0, sleep <= 24 else { return false }
        return customTexts.values.allSatisfy { (parsed($0) ?? -1) >= 0 }
    }

    /// Validates and saves today's check-in. Returns true on success.
    @discardableResult
    func save(into wellness: WellnessStore, settings: SettingsStore) -> Bool {
        showErrors = true
        guard isValid(settings: settings),
              let water = parsed(waterText), let sleep = parsed(sleepText) else { return false }

        // Start from what is stored, so a paused goal keeps the value logged before it was paused.
        var custom = wellness.todayCheckIn?.customValues ?? [:]
        for (id, text) in customTexts {
            if let value = parsed(text), value > 0 { custom[id] = value } else { custom[id] = nil }
        }

        wellness.saveCheckIn(DailyCheckIn(
            date: date,
            waterML: settings.volumeUnit.toML(water).rounded(),
            sleepHours: sleep,
            mood: mood,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            customValues: custom
        ))
        return true
    }
}

// MARK: - Goal progress (period + edit state)

/// The edit form on the goal screen.
@MainActor
@Observable
final class GoalProgressViewModel {
    var periodDays = 7
    private(set) var isEditing = false
    var targetText = ""
    var reminderEnabled = false
    private(set) var showErrors = false

    /// Fills the form with the goal's current values.
    func beginEdit(goal: WellnessGoal, settings: SettingsStore) {
        let value = goal.category == .water ? settings.volumeValue(goal.dailyTarget) : goal.dailyTarget
        let decimals = goal.category == .water ? settings.volumeUnit.decimals : 1
        targetText = FieldText.number(value, decimals: decimals)
        reminderEnabled = goal.reminderEnabled
        showErrors = false
        isEditing = true
    }

    /// Closes the form without saving.
    func cancelEdit() {
        isEditing = false
        showErrors = false
    }

    /// The message under the target field.
    var targetError: String? {
        guard showErrors else { return nil }
        guard let value = Format.parse(targetText), value > 0 else { return "Enter a number greater than 0." }
        return value > 100_000 ? "That target looks too large." : nil
    }

    /// Validates and saves the new target + reminder. Returns true on success.
    @discardableResult
    func commit(goal: WellnessGoal, wellness: WellnessStore, settings: SettingsStore) -> Bool {
        showErrors = true
        guard let value = Format.parse(targetText), value > 0, value <= 100_000 else { return false }
        var updated = goal
        updated.dailyTarget = goal.category == .water ? settings.volumeUnit.toML(value).rounded() : value
        updated.reminderEnabled = reminderEnabled
        wellness.updateGoal(updated)
        isEditing = false
        showErrors = false
        return true
    }
}
