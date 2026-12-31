import Foundation

/// Meals, foods, daily targets, goals and check-ins, online.
/// OWNER: Amjad Hussain (Nutrition & Wellness Goals)
final class NutritionWellnessCloudSync: FeatureSync {
    /// A food the member created, deleted, or picked from the online database.
    struct FoodRecord: Codable, Equatable {
        enum State: String, Codable { case mine, deleted, online }
        var food: Food
        var state: State
        /// Keeps the list in the member's order.
        var position: Int
    }

    private let env: AppEnvironment
    private let context: CloudContext

    private let meals: SyncedCollection<NutritionEntry>
    private let foods: SyncedCollection<FoodRecord>
    private let savedFoods: SyncedDocument<IDList>
    private let targets: SyncedDocument<NutritionStore.SavedTargets>
    private let goals: SyncedCollection<WellnessGoal>
    private let checkIns: SyncedCollection<DailyCheckIn>

    /// Connects each list with the member's own collection in Firestore.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
        meals = SyncedCollection(context.mine("meals"), context: context)
        foods = SyncedCollection(context.mine("foods"), context: context)
        savedFoods = SyncedDocument(context.mine("preferences") + "/savedFoods", context: context)
        targets = SyncedDocument(context.mine("preferences") + "/targets", context: context)
        goals = SyncedCollection(context.mine("goals"), context: context)
        checkIns = SyncedCollection(context.mine("checkIns"), context: context)
    }

    /// Loads the member's data, then sends every later change to Firestore.
    func start() {
        guard context.role == .member else { return }
        meals.start { [weak self] in self?.env.nutrition.apply(entries: Array($0.values)) }
        foods.start { [weak self] in self?.env.nutrition.apply(customFoods: Self.customFoods(from: $0)) }
        savedFoods.start { [weak self] in self?.env.nutrition.apply(savedFoodIDs: Set($0?.ids ?? [])) }
        targets.start { [weak self] in self?.env.nutrition.apply(targets: $0) }
        goals.start { [weak self] in
            guard let self else { return }
            env.wellness.apply(goals: Array($0.values))
            // Water and Sleep can't be deleted, so an empty list means a new account.
            if $0.isEmpty { env.wellness.addStandardGoals() }
        }
        checkIns.start { [weak self] in self?.env.wellness.apply(checkIns: $0) }

        env.nutrition.onChange = { [weak self] in self?.pushNutrition() }
        env.wellness.onChange = { [weak self] in
            guard let self else { return }
            goals.push(env.wellness.goals, id: \.id)
            checkIns.push(env.wellness.checkIns)
        }
    }

    /// Stops listening for changes.
    func stop() {
        meals.stop()
        foods.stop()
        savedFoods.stop()
        targets.stop()
        goals.stop()
        checkIns.stop()
    }

    func writesToDeleteEverything() async throws -> [CloudWrite] {
        try await context.deletesForMine(["meals", "foods", "goals", "checkIns"])
    }

    /// Sends the foods, the diary, the saved list and the targets.
    private func pushNutrition() {
        let store = env.nutrition
        // Foods first: a diary entry must never point at a food that is not there yet.
        foods.push(Self.records(from: store.customFoods), id: \.food.id)
        meals.push(store.entries, id: \.id)
        savedFoods.push(IDList(ids: store.savedFoodIDs.sorted()))
        if let setBy = store.targetsSetBy {
            targets.push(NutritionStore.SavedTargets(targets: store.targets, setBy: setBy))
        }
    }

    // MARK: Foods <-> records

    /// Turns the three food lists into documents that remember their order.
    static func records(from foods: NutritionStore.CustomFoods) -> [FoodRecord] {
        // New foods go to the front of `foods`, so count from the back: older foods keep their number.
        foods.foods.reversed().enumerated().map { FoodRecord(food: $1, state: .mine, position: $0) }
            + foods.deleted.enumerated().map { FoodRecord(food: $1, state: .deleted, position: $0) }
            + (foods.online ?? []).enumerated().map { FoodRecord(food: $1, state: .online, position: $0) }
    }

    /// Turns the documents back into the three food lists, in the same order.
    static func customFoods(from records: [String: FoodRecord]) -> NutritionStore.CustomFoods {
        let sorted = records.values.sorted { $0.position < $1.position }
        func list(_ state: FoodRecord.State) -> [Food] { sorted.filter { $0.state == state }.map(\.food) }
        return NutritionStore.CustomFoods(foods: list(.mine).reversed(), deleted: list(.deleted), online: list(.online))
    }
}
