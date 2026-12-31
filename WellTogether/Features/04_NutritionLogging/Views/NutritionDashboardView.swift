import SwiftUI

// Nutrition Dashboard — Feature 4
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 34):
//   The daily nutrition overview showing calories and macronutrients against
//   member-set targets.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Calories today — Displays logged calories against the daily target.
//   • Macronutrient progress bars — Displays protein, carbohydrate and fat
//     progress.
//   • Log Food button — Opens food search → Food Search.
//   • View Meal Diary button — Opens today's meal breakdown → Meal Diary.
//   • View Nutrition History link — Opens past daily logs → Nutrition History.

/// The first screen of the Nutrition tab.
struct NutritionDashboardView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(Router.self) private var router

    private var totals: MacroTotals { nutrition.totals(on: Date()) }
    private var targets: NutritionTargets { nutrition.targets }

    var body: some View {
        WTScreen(title: "Nutrition", subtitle: "Private daily meal & macro log") {
            WTCard(tint: WTColor.lime.opacity(0.06)) {
                HStack(spacing: WTSpace.l) {
                    RingProgress(
                        fraction: totals.calories / max(targets.calories, 1),
                        label: "\(Format.number(totals.calories))",
                        tint: WTColor.lime
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Calories today")
                            .font(.headline)
                            .foregroundStyle(WTColor.textPrimary)
                        Text("\(Format.number(totals.calories)) / \(Format.number(targets.calories)) kcal")
                            .wtSecondaryText()
                        WTProgressBar(value: totals.calories / max(targets.calories, 1), tint: WTColor.lime)
                    }
                }
            }

            WTCard {
                SectionLabel("Macronutrients")
                MacroRow(label: "Protein", current: totals.protein, target: targets.protein, tint: WTColor.blue)
                MacroRow(label: "Carbs", current: totals.carbs, target: targets.carbs, tint: WTColor.orange)
                MacroRow(label: "Fat", current: totals.fat, target: targets.fat, tint: WTColor.violet)
            }

            NavRow(systemImage: "target", tint: WTColor.blue, title: "Daily targets",
                   subtitle: nutrition.targetsSetBy.map { $0 == .member ? "Set by you" : $0.label } ?? "App defaults · tap to change") {
                router.push(.nutrition(.targets))
            }

            PrimaryButton(title: "Log Food", systemImage: "plus.circle.fill") {
                router.push(.nutrition(.foodSearch))
            }

            SecondaryButton(title: "View Meal Diary", systemImage: "book.closed") {
                router.push(.nutrition(.mealDiary))
            }

            LinkButton(title: "View Nutrition History", systemImage: "calendar") {
                router.push(.nutrition(.nutritionHistory))
            }
        }
    }
}

/// One macro with its progress bar.
private struct MacroRow: View {
    let label: String
    let current: Double
    let target: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(WTColor.textPrimary)
                Spacer()
                Text("\(Format.number(current)) / \(Format.number(target)) g")
                    .wtSecondaryText()
            }
            WTProgressBar(value: current / max(target, 1), tint: tint)
        }
    }
}
