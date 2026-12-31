import Foundation
import Observation

/// The food search: tabs, search text and online results.
@Observable
@MainActor
final class FoodSearchViewModel {
    /// The four food lists.
    enum Tab: String, CaseIterable, Hashable {
        case all = "All"
        case recent = "Recent"
        case saved = "Saved"
        case mine = "My foods"
    }

    var searchText: String = ""
    var tab: Tab = .all
    let online = OnlineSearch<Food>()
    private let library: FoodSearching

    init(library: FoodSearching = WorkerFoodService()) {
        self.library = library
    }

    private var trimmedSearch: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Online food database (only on the "All" tab)

    var searchesOnline: Bool { tab == .all && trimmedSearch.count >= 3 }
    var onlineKey: String { "\(trimmedSearch.lowercased())|\(tab.rawValue)|\(online.attempt)" }

    /// Searches online and lets the store know the results.
    func searchOnline(store: NutritionStore) async {
        await online.run(isWanted: searchesOnline) { [library, trimmedSearch] in
            try await library.search(trimmedSearch)
        }
        if case .results(let foods) = online.phase { store.show(foods) }
    }

    /// Leaves out the online foods that are already in the app's list.
    func onlineFoods(from foods: [Food], store: NutritionStore) -> [Food] {
        let known = Set(store.foods.map(\.id))
        return foods.filter { !known.contains($0.id) }
    }

    // MARK: The member's own and built-in foods

    /// The foods of the chosen tab that match the search.
    func filteredFoods(from store: NutritionStore) -> [Food] {
        let source: [Food]
        switch tab {
        case .all: source = store.foods
        case .recent: source = store.recentFoods(limit: 20)
        case .saved: source = store.savedFoods
        case .mine: source = store.myFoods
        }
        return trimmedSearch.isEmpty ? source : source.filter { $0.name.localizedCaseInsensitiveContains(trimmedSearch) }
    }

    /// Title and message for an empty list.
    var emptyText: (title: String, message: String) {
        if !trimmedSearch.isEmpty {
            return ("No foods found", "Try another word, or create the food yourself.")
        }
        switch tab {
        case .all: return ("No foods", "Create your first food.")
        case .recent: return ("Nothing logged yet", "Foods you log appear here.")
        case .saved: return ("No saved foods", "Open a food and tap Save Food to keep it here.")
        case .mine: return ("No foods of your own", "Create a food with the values from its label.")
        }
    }
}

/// The form for adding or changing a diary entry.
@Observable
@MainActor
final class AddFoodViewModel {
    var quantityText: String = "1"
    var unit: PortionUnit = .serving
    var meal: MealCategory = .lunch
    var date: Date = Date()
    var showErrors: Bool = false
    private var loaded = false

    /// Fills the form when an entry is edited. Runs only once.
    func loadIfNeeded(foodID: String, entryID: String?, from store: NutritionStore) {
        guard !loaded else { return }
        loaded = true
        if let entryID, let existing = store.entry(id: entryID) {
            quantityText = FieldText.number(existing.quantity, decimals: existing.unit == .grams ? 0 : 1)
            unit = existing.unit
            meal = existing.meal
            date = existing.date
        }
    }

    /// Reads the amount. nil when it is not above 0.
    var parsedQuantity: Double? {
        guard let val = Format.parse(quantityText), val > 0 else { return nil }
        return val
    }

    /// The message under the amount field.
    var quantityError: String? {
        guard showErrors else { return nil }
        guard let val = parsedQuantity else {
            return "Enter a positive number for quantity."
        }
        if val > 5000 {
            return "Quantity looks too large."
        }
        return nil
    }

    /// The calories and macros for the amount typed so far.
    func previewTotals(for food: Food, store: NutritionStore) -> MacroTotals {
        let qty = parsedQuantity ?? 0
        let dummy = NutritionEntry(foodID: food.id, quantity: qty, unit: unit, meal: meal, date: date)
        return store.totals(for: dummy)
    }

    /// Checks the amount, then adds the entry or updates it.
    func save(foodID: String, entryID: String?, into store: NutritionStore, env: AppEnvironment) -> Bool {
        showErrors = true
        guard let qty = parsedQuantity, qty <= 5000 else { return false }

        if let entryID {
            let updated = NutritionEntry(id: entryID, foodID: foodID, quantity: qty, unit: unit, meal: meal, date: date)
            store.update(updated)
        } else {
            let newEntry = NutritionEntry(foodID: foodID, quantity: qty, unit: unit, meal: meal, date: date)
            store.add(newEntry)
        }
        env.refreshBadges()
        return true
    }
}

/// The diary of one day.
@Observable
@MainActor
final class MealDiaryViewModel {
    var selectedDate: Date
    var pendingDeleteEntry: NutritionEntry? = nil

    init(date: Date? = nil) {
        selectedDate = (date ?? Date()).startOfDay
    }

    /// The day's foods sorted into meals, each with its calories.
    func groupedEntries(from store: NutritionStore) -> [(meal: MealCategory, entries: [NutritionEntry], calories: Double)] {
        let dayEntries = store.entries(on: selectedDate)
        return MealCategory.allCases.map { meal in
            let items = dayEntries.filter { $0.meal == meal }
            let kcal = items.reduce(0.0) { $0 + store.totals(for: $1).calories }
            return (meal: meal, entries: items, calories: kcal)
        }
    }

    /// Deletes the entry after the member confirms.
    func confirmDelete(into store: NutritionStore) {
        guard let entry = pendingDeleteEntry else { return }
        store.remove(id: entry.id)
        pendingDeleteEntry = nil
    }
}

/// The time filter of the nutrition history.
@Observable
@MainActor
final class NutritionHistoryViewModel {
    /// The periods the member can choose.
    enum Period: String, CaseIterable, Identifiable, Hashable {
        case week = "7 Days"
        case twoWeeks = "14 Days"
        case month = "30 Days"
        case custom = "Custom"
        var id: String { rawValue }
    }

    var selectedPeriod: Period = .week
    var customStart: Date = Date().daysAgo(13)
    var customEnd: Date = Date()

    /// The total of each day inside the chosen period, newest first.
    func dailySummaries(from store: NutritionStore) -> [(date: Date, totals: MacroTotals, count: Int)] {
        let allDates = Set(store.entries.map { $0.date.startOfDay }).sorted(by: >)
        let filteredDates: [Date]
        switch selectedPeriod {
        case .week:
            let cutoff = Date().startOfDay.daysAgo(6)
            filteredDates = allDates.filter { $0 >= cutoff }
        case .twoWeeks:
            let cutoff = Date().startOfDay.daysAgo(13)
            filteredDates = allDates.filter { $0 >= cutoff }
        case .month:
            let cutoff = Date().startOfDay.daysAgo(29)
            filteredDates = allDates.filter { $0 >= cutoff }
        case .custom:
            let start = min(customStart, customEnd).startOfDay
            let end = max(customStart, customEnd).startOfDay
            filteredDates = allDates.filter { $0 >= start && $0 <= end }
        }
        return filteredDates.map { day in
            (date: day, totals: store.totals(on: day), count: store.entries(on: day).count)
        }
    }
}
