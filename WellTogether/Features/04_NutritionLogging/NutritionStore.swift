import Foundation
import Observation

// ┌─────────────────────────────────────────────────────────────────────────┐
// │ NutritionStore — food catalogue, logged entries and daily targets.      │
// │ OWNER: Amjad Hussain (Feature 4).                                       │
// └─────────────────────────────────────────────────────────────────────────┘

/// The meals of the day.
enum MealCategory: String, Codable, CaseIterable, Identifiable, Hashable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"

    var id: String { rawValue }
}

/// Whether a portion is counted in servings or in grams.
enum PortionUnit: String, Codable, CaseIterable, Identifiable, Hashable {
    case grams = "g"
    case serving = "serving"

    var id: String { rawValue }
}

/// One food with the values of a single serving.
struct Food: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let servingDescription: String
    let servingGrams: Double
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double

    static let onlinePrefix = "fdc-"
}

/// One food the member ate.
struct NutritionEntry: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var foodID: String
    var quantity: Double
    var unit: PortionUnit
    var meal: MealCategory
    var date: Date
}

/// Calories, protein, carbs and fat added together.
struct MacroTotals: Hashable {
    var calories: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0
}

/// The member's daily targets.
struct NutritionTargets: Codable, Hashable {
    var calories: Double = 2000
    var protein: Double = 120
    var carbs: Double = 220
    var fat: Double = 65

    /// Sensible limits for a daily target. Outside them the form shows an error; this is not medical advice.
    var isValid: Bool {
        (1_000...6_000).contains(calories) && (0...400).contains(protein)
            && (0...900).contains(carbs) && (0...300).contains(fat)
    }
}

/// Keeps the diary, the member's foods and the daily targets.
@Observable
final class NutritionStore {
    private static let storageKey = "nutrition.entries"
    private static let targetsKey = "nutrition.targets"

    private static let customFoodsKey = "nutrition.customFoods"
    private static let savedFoodsKey = "nutrition.savedFoods"

    /// Foods the member made, deleted, or used from the online list.
    struct CustomFoods: Codable {
        var foods: [Food] = []
        /// Deleted foods stay here so old diary entries keep their name and totals.
        var deleted: [Food] = []
        /// Foods from the online database that the member logged or saved. Optional: older data has no list.
        var online: [Food]? = nil
    }

    /// The targets, and who set them.
    struct SavedTargets: Codable, Equatable {
        var targets: NutritionTargets
        var setBy: PlanSource
    }

    /// Online: sends the change to the database (NutritionWellnessCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    /// Everything that can be logged: the member's own foods first, then the built-in list.
    var foods: [Food] { customFoods.foods + (customFoods.online ?? []) + NutritionSeed.foods }
    private(set) var customFoods: CustomFoods
    private(set) var savedFoodIDs: Set<String>
    private(set) var entries: [NutritionEntry]
    private(set) var targets: NutritionTargets
    /// Who set the targets. nil = the app's defaults, never changed.
    private(set) var targetsSetBy: PlanSource?

    /// Loads the saved diary. Demo mode starts with sample meals.
    init() {
        let saved: [NutritionEntry] = Persistence.load([NutritionEntry].self, key: Self.storageKey) ?? []
        entries = saved.isEmpty && Persistence.usesDemoData ? NutritionSeed.entries(foods: NutritionSeed.foods) : saved
        customFoods = Persistence.load(CustomFoods.self, key: Self.customFoodsKey) ?? CustomFoods()
        savedFoodIDs = Persistence.load(Set<String>.self, key: Self.savedFoodsKey) ?? []
        let savedTargets = Persistence.load(SavedTargets.self, key: Self.targetsKey)
        targets = savedTargets?.targets ?? NutritionTargets()
        targetsSetBy = savedTargets?.setBy
    }

    func food(id: String) -> Food? {
        foods.first { $0.id == id } ?? customFoods.deleted.first { $0.id == id } ?? found[id]
    }

    /// Online foods seen since the app was opened. Only the ones that are logged or saved are kept.
    private var found: [String: Food] = [:]

    func show(_ results: [Food]) {
        for food in results { found[food.id] = food }
    }

    /// Keeps a copy of an online food once it is used, so the diary still works without internet.
    private func keepIfOnline(_ foodID: String) {
        guard let food = found[foodID], !foods.contains(where: { $0.id == foodID }) else { return }
        customFoods.online = (customFoods.online ?? []) + [food]
    }

    /// Saves everything on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(entries, key: Self.storageKey)
        Persistence.save(customFoods, key: Self.customFoodsKey)
        Persistence.save(savedFoodIDs, key: Self.savedFoodsKey)
        if let targetsSetBy {
            Persistence.save(SavedTargets(targets: targets, setBy: targetsSetBy), key: Self.targetsKey)
        }
        onChange?()
    }

    // Show what the database has. Never sent back.
    func apply(entries remote: [NutritionEntry]) { entries = remote }
    func apply(customFoods remote: CustomFoods) { customFoods = remote }
    func apply(savedFoodIDs remote: Set<String>) { savedFoodIDs = remote }
    /// Takes the targets from the cloud, also when an advisor changed them.
    func apply(targets remote: SavedTargets?) {
        targets = remote?.targets ?? NutritionTargets()
        targetsSetBy = remote?.setBy
    }

    // MARK: Custom and saved foods

    var myFoods: [Food] { customFoods.foods }
    var savedFoods: [Food] { foods.filter { savedFoodIDs.contains($0.id) } }

    func isCustom(_ foodID: String) -> Bool { customFoods.foods.contains { $0.id == foodID } }
    func isSaved(_ foodID: String) -> Bool { savedFoodIDs.contains(foodID) }

    /// Adds a food the member made.
    func addCustomFood(_ food: Food) {
        customFoods.foods.insert(food, at: 0)
        persist()
    }

    /// Removes the food from search. Diary entries that used it keep their numbers.
    func deleteCustomFood(id: String) {
        guard let index = customFoods.foods.firstIndex(where: { $0.id == id }) else { return }
        customFoods.deleted.append(customFoods.foods.remove(at: index))
        savedFoodIDs.remove(id)
        persist()
    }

    /// Adds the food to the saved list, or removes it.
    func toggleSaved(_ foodID: String) {
        keepIfOnline(foodID)
        if savedFoodIDs.contains(foodID) { savedFoodIDs.remove(foodID) } else { savedFoodIDs.insert(foodID) }
        persist()
    }

    func entry(id: String) -> NutritionEntry? { entries.first { $0.id == id } }

    /// The last foods eaten, each one only once.
    func recentFoods(limit: Int = 5) -> [Food] {
        var seen = Set<String>()
        var result: [Food] = []
        for entry in entries.sorted(by: { $0.date > $1.date }) {
            if !seen.contains(entry.foodID), let f = foods.first(where: { $0.id == entry.foodID }) {
                seen.insert(entry.foodID)
                result.append(f)
                if result.count >= limit { break }
            }
        }
        return result
    }

    /// The values of one portion: the food's values multiplied by the amount.
    func totals(for entry: NutritionEntry) -> MacroTotals {
        guard let f = food(id: entry.foodID) else { return MacroTotals() }
        let factor = entry.unit == .serving ? entry.quantity : (entry.quantity / max(f.servingGrams, 1))
        return MacroTotals(
            calories: f.calories * factor,
            protein: f.protein * factor,
            carbs: f.carbs * factor,
            fat: f.fat * factor
        )
    }

    func entries(on date: Date) -> [NutritionEntry] {
        entries.filter { $0.date.isSameDay(as: date) }
    }

    /// The total of a whole day.
    func totals(on date: Date) -> MacroTotals {
        entries(on: date).reduce(into: MacroTotals()) { acc, entry in
            let t = totals(for: entry)
            acc.calories += t.calories
            acc.protein += t.protein
            acc.carbs += t.carbs
            acc.fat += t.fat
        }
    }

    var todayCalories: Double { totals(on: Date()).calories }

    /// Distinct days with at least one food entry (used for the Food Logger badge).
    var daysLogged: Int { Set(entries.map { $0.date.dayKey }).count }

    /// Saves daily targets set by the member (Nutrition) or their advisor (Feedback).
    /// Returns false (and changes nothing) if a number is outside the limits.
    @discardableResult
    func setTargets(_ updated: NutritionTargets, by source: PlanSource) -> Bool {
        guard updated.isValid else { return false }
        targets = updated
        targetsSetBy = source
        persist()
        return true
    }

    /// Adds a food to the diary.
    func add(_ entry: NutritionEntry) {
        keepIfOnline(entry.foodID)
        entries.append(entry)
        persist()
    }

    /// Replaces a diary entry with its edited version.
    func update(_ entry: NutritionEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
            persist()
        }
    }

    /// Deletes a diary entry.
    func remove(id: String) {
        entries.removeAll { $0.id == id }
        persist()
    }
}

// MARK: - Seed data

/// Built-in foods and sample meals.
enum NutritionSeed {
    static let foods: [Food] = [
        Food(id: "food-oats", name: "Oats with milk", servingDescription: "1 bowl", servingGrams: 250, calories: 320, protein: 12, carbs: 48, fat: 8),
        Food(id: "food-egg", name: "Boiled egg", servingDescription: "1 large", servingGrams: 50, calories: 78, protein: 6, carbs: 1, fat: 5),
        Food(id: "food-banana", name: "Banana", servingDescription: "1 medium", servingGrams: 118, calories: 105, protein: 1, carbs: 27, fat: 0),
        Food(id: "food-chicken-rice", name: "Chicken & rice", servingDescription: "1 plate", servingGrams: 400, calories: 540, protein: 38, carbs: 62, fat: 14),
        Food(id: "food-salad", name: "Chicken salad", servingDescription: "1 bowl", servingGrams: 300, calories: 310, protein: 28, carbs: 14, fat: 16),
        Food(id: "food-yogurt", name: "Greek yogurt", servingDescription: "1 cup", servingGrams: 200, calories: 130, protein: 17, carbs: 8, fat: 4),
        Food(id: "food-dates", name: "Dates", servingDescription: "3 pieces", servingGrams: 70, calories: 200, protein: 2, carbs: 54, fat: 0),
        Food(id: "food-fish", name: "Grilled fish & veg", servingDescription: "1 plate", servingGrams: 380, calories: 420, protein: 40, carbs: 22, fat: 18),
        Food(id: "food-almonds", name: "Almonds", servingDescription: "1 handful", servingGrams: 30, calories: 175, protein: 6, carbs: 6, fat: 15),
    ]

    /// Today totals ≈ 1,220 kcal (matches the design doc). The previous five days are filled in too.
    static func entries(foods: [Food]) -> [NutritionEntry] {
        let today = Date()
        var list: [NutritionEntry] = []

        func add(_ food: String, _ meal: MealCategory, daysAgo: Int, servings: Double = 1) {
            list.append(NutritionEntry(foodID: food, quantity: servings, unit: .serving, meal: meal, date: today.daysAgo(daysAgo)))
        }

        // Today: 320 + 78 + 540 + 130 + 175 ≈ 1,243 → close to 1,220 target in the mockup.
        add("food-oats", .breakfast, daysAgo: 0)
        add("food-chicken-rice", .lunch, daysAgo: 0)
        add("food-yogurt", .snack, daysAgo: 0)
        add("food-banana", .snack, daysAgo: 0)
        add("food-egg", .breakfast, daysAgo: 0)

        for day in 1...5 {
            add("food-oats", .breakfast, daysAgo: day)
            add(day % 2 == 0 ? "food-salad" : "food-chicken-rice", .lunch, daysAgo: day)
            add("food-fish", .dinner, daysAgo: day)
            if day % 2 == 1 { add("food-almonds", .snack, daysAgo: day) }
        }
        return list
    }
}
