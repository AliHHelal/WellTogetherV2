import SwiftUI

// Daily Targets — Nutrition & Wellness Goals (Sprint 4)
// OWNER: Amjad Hussain
// The member sets these. An advisor can set them too, and the screen says who did.

/// The screen for changing the daily targets.
struct NutritionTargetsView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(Router.self) private var router
    @State private var vm = NutritionTargetsViewModel()

    var body: some View {
        WTScreen(title: "Daily Targets", subtitle: "Calories and macros for one day") {
            if nutrition.targetsSetBy == .advisor {
                InlineMessage(text: "Your advisor set these targets. Saving here replaces them.", kind: .info)
            }
            if let error = vm.error { InlineMessage(text: error, kind: .error) }

            WTTextField(title: "Calories (kcal)", text: $vm.calories, prompt: "2000", keyboard: .decimalPad)
            WTTextField(title: "Protein (g)", text: $vm.protein, prompt: "120", keyboard: .decimalPad)
            WTTextField(title: "Carbs (g)", text: $vm.carbs, prompt: "220", keyboard: .decimalPad)
            WTTextField(title: "Fat (g)", text: $vm.fat, prompt: "65", keyboard: .decimalPad)

            if let macros = vm.macroCalories {
                Text("These macros add up to about \(Format.number(macros)) kcal.").wtSecondaryText()
            }
            SecondaryButton(title: "Use App Defaults", systemImage: "arrow.counterclockwise") {
                vm.fill(NutritionTargets())
            }
            Text("Targets are general guidance, not medical advice.")
                .font(.footnote).foregroundStyle(WTColor.textMuted)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Targets") {
                    if vm.save(into: nutrition) {
                        router.confirm("Targets saved")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel") { router.pop() }
            }
        }
        .wtBackPill("Nutrition")
        .onAppear { vm.load(from: nutrition) }
    }
}
