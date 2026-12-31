import Foundation
import Observation

/// Form state for the daily calorie and macro targets.
@Observable
@MainActor
final class NutritionTargetsViewModel {
    var calories = ""
    var protein = ""
    var carbs = ""
    var fat = ""
    private(set) var error: String?
    private var loaded = false

    /// Fills the form once with the current targets.
    func load(from store: NutritionStore) {
        guard !loaded else { return }
        loaded = true
        fill(store.targets)
    }

    /// Shows these targets in the four fields.
    func fill(_ targets: NutritionTargets) {
        calories = FieldText.number(targets.calories)
        protein = FieldText.number(targets.protein)
        carbs = FieldText.number(targets.carbs)
        fat = FieldText.number(targets.fat)
        error = nil
    }

    /// Calories the three macros add up to (4 kcal per gram of protein and carbs, 9 per gram of fat).
    var macroCalories: Double? {
        guard let p = Format.parse(protein), let c = Format.parse(carbs), let f = Format.parse(fat),
              p >= 0, c >= 0, f >= 0 else { return nil }
        return p * 4 + c * 4 + f * 9
    }

    /// Checks the four numbers and saves them.
    func save(into store: NutritionStore) -> Bool {
        guard let kcal = Format.parse(calories), let p = Format.parse(protein),
              let c = Format.parse(carbs), let f = Format.parse(fat) else {
            error = "Fill in all four targets with numbers."
            return false
        }
        guard store.setTargets(NutritionTargets(calories: kcal, protein: p, carbs: c, fat: f), by: .member) else {
            error = "Use 1,000–6,000 kcal, up to 400 g protein, 900 g carbs and 300 g fat."
            return false
        }
        return true
    }
}

/// Form state for a food the member adds from its label.
@Observable
@MainActor
final class CustomFoodViewModel {
    var name = ""
    var serving = ""
    var grams = ""
    var calories = ""
    var protein = ""
    var carbs = ""
    var fat = ""
    private(set) var showErrors = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Reads a number from 0 to the limit, or nil.
    private func number(_ text: String, max limit: Double) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let value = Format.parse(trimmed), value >= 0, value <= limit else { return nil }
        return value
    }

    /// The message under the name field.
    func nameError(in store: NutritionStore) -> String? {
        guard showErrors else { return nil }
        if trimmedName.isEmpty { return "Give the food a name." }
        if trimmedName.count > 60 { return "Use 60 characters or fewer." }
        return isDuplicate(in: store) ? "You already have a food with this name." : nil
    }

    private func isDuplicate(in store: NutritionStore) -> Bool {
        store.foods.contains { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }
    }

    /// The message under the serving size.
    var gramsError: String? {
        guard showErrors else { return nil }
        guard let value = number(grams, max: 5_000), value > 0 else { return "Enter the grams in one serving." }
        return nil
    }

    var caloriesError: String? {
        showErrors && number(calories, max: 5_000) == nil ? "Enter 0 to 5,000 kcal." : nil
    }

    func macroError(_ text: String) -> String? {
        showErrors && number(text, max: 1_000) == nil ? "Enter grams." : nil
    }

    /// Validates and saves. Returns the new food's id.
    func save(into store: NutritionStore) -> String? {
        showErrors = true
        guard !trimmedName.isEmpty, trimmedName.count <= 60, !isDuplicate(in: store),
              let g = number(grams, max: 5_000), g > 0,
              let kcal = number(calories, max: 5_000),
              let p = number(protein, max: 1_000), let c = number(carbs, max: 1_000), let f = number(fat, max: 1_000)
        else { return nil }
        let description = serving.trimmingCharacters(in: .whitespacesAndNewlines)
        let food = Food(id: "my-" + UUID().uuidString, name: trimmedName,
                        servingDescription: description.isEmpty ? "1 serving" : description,
                        servingGrams: g, calories: kcal, protein: p, carbs: c, fat: f)
        store.addCustomFood(food)
        return food.id
    }
}
