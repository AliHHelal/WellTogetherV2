import SwiftUI

// Add Food — Feature 4
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 36):
//   Portion confirmation before saving a food to a meal. Also used in edit
//   mode when opening an existing entry from the meal diary.
//
// UI elements → what they do:
//   • Header / Back — Returns to search without adding → Food Search.
//   • Quantity and unit inputs — Enters amount in grams or servings; positive
//     numbers required.
//   • Meal category chips — Assigns the entry to Breakfast, Lunch, Dinner or
//     Snack.
//   • Date picker — Assigns the entry to the selected day.
//   • Portion preview — Shows calculated calories and macros in place.
//   • Save button — Adds or updates the entry and updates daily totals → Meal
//     Diary.
//   • Cancel link — Discards unsaved changes → Food Search / Meal Diary.

/// The screen for the amount and the meal.
struct AddFoodView: View {
    let foodID: String
    let entryID: String?
    @Environment(NutritionStore.self) private var nutrition
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var vm = AddFoodViewModel()
    @State private var showDeleteConfirm = false

    private var food: Food? { nutrition.food(id: foodID) }
    private var isEditing: Bool { entryID != nil }

    var body: some View {
        WTScreen(
            title: isEditing ? "Edit Food Entry" : "Add Food",
            subtitle: food?.name
        ) {
            if let food {
                WTCard {
                    Text(food.name)
                        .font(.headline)
                        .foregroundStyle(WTColor.textPrimary)
                    Text("Standard serving: \(food.servingDescription) (\(Format.number(food.calories)) kcal)")
                        .wtSecondaryText()
                }

                HStack(spacing: WTSpace.s) {
                    CompactButton(title: nutrition.isSaved(foodID) ? "Remove From Saved" : "Save Food") {
                        nutrition.toggleSaved(foodID)
                    }
                    if nutrition.isCustom(foodID) && !isEditing {
                        CompactButton(title: "Delete My Food", style: .destructive) { showDeleteConfirm = true }
                    }
                }

                WTTextField(
                    title: "Quantity",
                    text: $vm.quantityText,
                    prompt: "e.g. 1 or 150",
                    keyboard: .decimalPad,
                    error: vm.quantityError
                )

                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Unit")
                    FilterChips(options: PortionUnit.allCases, selection: $vm.unit) { $0.rawValue }
                }

                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Meal")
                    FilterChips(options: MealCategory.allCases, selection: $vm.meal) { $0.rawValue }
                }

                WTCard {
                    DatePicker("Date", selection: $vm.date, displayedComponents: .date)
                }

                let preview = vm.previewTotals(for: food, store: nutrition)
                WTCard(tint: WTColor.lime.opacity(0.06)) {
                    SectionLabel("Portion Preview")
                    HStack {
                        StatBlock(label: "Calories", value: Format.number(preview.calories), unit: "kcal", tint: WTColor.orangeText)
                        Spacer()
                        StatBlock(label: "Protein", value: Format.number(preview.protein), unit: "g", tint: WTColor.blue)
                        Spacer()
                        StatBlock(label: "Carbs", value: Format.number(preview.carbs), unit: "g")
                        Spacer()
                        StatBlock(label: "Fat", value: Format.number(preview.fat), unit: "g")
                    }
                }
            } else {
                EmptyStateView(
                    systemImage: "exclamationmark.triangle",
                    title: "Food not found",
                    message: "Please go back and select another food item."
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if food != nil {
                    PrimaryButton(title: isEditing ? "Update Entry" : "Save to Meal Diary", systemImage: "checkmark") {
                        if vm.save(foodID: foodID, entryID: entryID, into: nutrition, env: env) {
                            router.confirm(isEditing ? "Entry updated" : "Added to your meal diary")
                            if isEditing {
                                router.pop()
                            } else {
                                router.popToRoot()
                                router.push(.nutrition(.mealDiary))
                            }
                        }
                    }
                }
                LinkButton(title: "Cancel") {
                    router.pop()
                }
            }
        }
        .overlay {
            if showDeleteConfirm {
                WTConfirmDialog(title: "Delete this food?",
                                message: "It will no longer appear in search. Meals you already logged keep their totals.",
                                confirmTitle: "Delete",
                                onConfirm: {
                                    showDeleteConfirm = false
                                    router.pop()
                                    nutrition.deleteCustomFood(id: foodID)
                                    router.confirm("Food deleted")
                                },
                                onCancel: { showDeleteConfirm = false })
            }
        }
        .wtBackPill(isEditing ? "Meal Diary" : "Food Search")
        .onAppear {
            vm.loadIfNeeded(foodID: foodID, entryID: entryID, from: nutrition)
        }
    }
}
