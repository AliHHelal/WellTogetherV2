import SwiftUI

// Create My Own Food — Nutrition & Wellness Goals (Sprint 4)
// OWNER: Amjad Hussain

/// The screen for the member's own food.
struct CustomFoodView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(Router.self) private var router
    @State private var vm = CustomFoodViewModel()

    var body: some View {
        WTScreen(title: "My Own Food", subtitle: "Copy the values for one serving from the label") {
            WTTextField(title: "Name", text: $vm.name, prompt: "Machboos", error: vm.nameError(in: nutrition))
            WTTextField(title: "Serving (optional)", text: $vm.serving, prompt: "1 plate")
            WTTextField(title: "Grams in one serving", text: $vm.grams, prompt: "350", keyboard: .decimalPad, error: vm.gramsError)
            WTTextField(title: "Calories (kcal)", text: $vm.calories, prompt: "0", keyboard: .decimalPad, error: vm.caloriesError)
            WTTextField(title: "Protein (g)", text: $vm.protein, prompt: "0", keyboard: .decimalPad, error: vm.macroError(vm.protein))
            WTTextField(title: "Carbs (g)", text: $vm.carbs, prompt: "0", keyboard: .decimalPad, error: vm.macroError(vm.carbs))
            WTTextField(title: "Fat (g)", text: $vm.fat, prompt: "0", keyboard: .decimalPad, error: vm.macroError(vm.fat))
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save and Log It") {
                    if let id = vm.save(into: nutrition) {
                        router.pop()
                        router.push(.nutrition(.addFood(foodID: id, entryID: nil)))
                    }
                }
                LinkButton(title: "Cancel") { router.pop() }
            }
        }
        .wtBackPill("Food Search")
    }
}
