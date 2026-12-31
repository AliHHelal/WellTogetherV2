import SwiftUI

/// Feature 4 · Amjad Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum NutritionRoute: FeatureRoute {
    case dashboard
    case foodSearch
    case addFood(foodID: String, entryID: String?)
    case mealDiary
    case mealDiaryOn(date: Date)
    case nutritionHistory
    case targets
    case customFood

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .dashboard: NutritionDashboardView()
        case .foodSearch: FoodSearchView()
        case .addFood(let foodID, let entryID): AddFoodView(foodID: foodID, entryID: entryID)
        case .mealDiary: MealDiaryView()
        case .mealDiaryOn(let date): MealDiaryView(date: date)
        case .nutritionHistory: NutritionHistoryView()
        case .targets: NutritionTargetsView()
        case .customFood: CustomFoodView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [NutritionRoute] {
        [
            .dashboard,
            .foodSearch,
            .addFood(foodID: "food-oats", entryID: nil),
            .mealDiary,
            .nutritionHistory,
            .targets,
            .customFood,
        ]
    }
}
