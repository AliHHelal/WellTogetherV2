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

    var body: some View {
        WTScreen(title: "Food Search", subtitle: "Choose a food to log") {
            WTSearchField(text: $vm.searchText, prompt: "Search foods")
            FilterChips(options: FoodSearchViewModel.Tab.allCases, selection: $vm.tab) { $0.rawValue }

            VStack(alignment: .leading, spacing: WTSpace.s) {
                if results.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass", title: vm.emptyText.title, message: vm.emptyText.message)
                } else {
                    ForEach(results) { food in
                        NavRow(
                            systemImage: nutrition.isSaved(food.id) ? "star.fill" : "fork.knife",
                            tint: nutrition.isCustom(food.id) ? WTColor.blue : WTColor.orange,
                            title: food.name,
                            subtitle: "\(food.servingDescription) · P \(Format.number(food.protein))g · C \(Format.number(food.carbs))g · F \(Format.number(food.fat))g",
                            badge: "\(Format.number(food.calories)) kcal"
                        ) {
                            router.push(.nutrition(.addFood(foodID: food.id, entryID: nil)))
                        }
                    }
                }
            }

            Text("Built-in values are typical estimates for one serving. For exact numbers, create the food from its label.")
                .font(.footnote)
                .foregroundStyle(WTColor.textMuted)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Create My Own Food", systemImage: "plus") {
                    router.push(.nutrition(.customFood))
                }
            }
        }
        .wtBackPill("Nutrition")
    }
}
