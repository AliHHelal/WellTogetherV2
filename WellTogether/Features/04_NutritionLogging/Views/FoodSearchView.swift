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

/// The screen for finding a food.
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
                if results.isEmpty && !vm.searchesOnline {
                    EmptyStateView(systemImage: "magnifyingglass", title: vm.emptyText.title, message: vm.emptyText.message)
                } else {
                    ForEach(results) { row($0) }
                }
            }

            if vm.tab == .all { onlineSection }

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
        .task(id: vm.onlineKey) { await vm.searchOnline(store: nutrition) }
        .wtBackPill("Nutrition")
    }

    /// One food with its serving, macros and calories.
    private func row(_ food: Food) -> some View {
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

    /// The online results, or a message that explains why there are none.
    @ViewBuilder
    private var onlineSection: some View {
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Online Food Database")
            switch vm.online.phase {
            case .idle:
                Text("Type at least 3 letters to search thousands of foods and brands.").wtSecondaryText()
            case .loading:
                HStack(spacing: WTSpace.s) {
                    ProgressView()
                    Text("Searching online…").wtSecondaryText()
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            case .failed(let message):
                InlineMessage(text: message, kind: .warning)
                SecondaryButton(title: "Try Again", systemImage: "arrow.clockwise") { vm.online.retry() }
            case .results(let found):
                let foods = vm.onlineFoods(from: found, store: nutrition)
                if foods.isEmpty {
                    Text("Nothing more found online for this search.").wtSecondaryText()
                } else {
                    ForEach(foods) { row($0) }
                    Text("Online values: U.S. Department of Agriculture, FoodData Central.")
                        .font(.footnote)
                        .foregroundStyle(WTColor.textSecondary)
                }
            }
        }
    }
}
