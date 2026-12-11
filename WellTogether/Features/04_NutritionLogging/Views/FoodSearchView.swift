import SwiftUI

// Food Search — Feature 4
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 35):
//   Text search and recent foods leading to the quantity-and-meal form.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Nutrition Dashboard → Nutrition Dashboard.
//   • Search foods input — Filters matching foods in place.
//   • Recent foods list — Shows previously logged items for quick entry.
//   • Food rows — Opens the selected food to set portion and meal → Add Food.

struct FoodSearchView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(Router.self) private var router
    @State private var vm = FoodSearchViewModel()

    private var results: [Food] { vm.filteredFoods(from: nutrition) }
    private var recent: [Food] { nutrition.recentFoods() }

    var body: some View {
        WTScreen(title: "Food Search", subtitle: "Choose a food to log") {
            WTSearchField(text: $vm.searchText, prompt: "Search foods")

            if vm.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !recent.isEmpty {
                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Recent Foods")
                    ForEach(recent) { food in
                        NavRow(
                            systemImage: "clock.fill",
                            tint: WTColor.blue,
                            title: food.name,
                            subtitle: "\(food.servingDescription) · \(Format.number(food.calories)) kcal"
                        ) {
                            router.push(.nutrition(.addFood(foodID: food.id, entryID: nil)))
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel("All Foods")
                if results.isEmpty {
                    EmptyStateView(
                        systemImage: "magnifyingglass",
                        title: "No foods found",
                        message: "Try a different search term."
                    )
                } else {
                    ForEach(results) { food in
                        NavRow(
                            systemImage: "fork.knife",
                            tint: WTColor.orange,
                            title: food.name,
                            subtitle: "\(food.servingDescription) · P \(Format.number(food.protein))g · C \(Format.number(food.carbs))g · F \(Format.number(food.fat))g",
                            badge: "\(Format.number(food.calories)) kcal"
                        ) {
                            router.push(.nutrition(.addFood(foodID: food.id, entryID: nil)))
                        }
                    }
                }
            }
        }
        .wtBackPill("Nutrition")
    }
}
