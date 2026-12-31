import SwiftUI

// Meal Diary — Feature 4
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 37):
//   Dated meal groups (Breakfast, Lunch, Dinner, Snack) with calories per meal
//   and day total.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Nutrition Dashboard → Nutrition Dashboard.
//   • Date selector — Switches the diary to another day.
//   • Meal sections — Lists foods under each meal with meal and day totals.
//   • Entry row — Opens the entry in edit mode → Add Food (edit mode).
//   • Delete action — Removes the entry after confirmation.
//   • Add Food / History — Quick routes to Food Search and Nutrition History.

/// The screen with one day's meals.
struct MealDiaryView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(Router.self) private var router
    @State private var vm: MealDiaryViewModel

    /// Pass a date to open the diary on that day (Nutrition History does); nil means today.
    init(date: Date? = nil) {
        _vm = State(initialValue: MealDiaryViewModel(date: date))
    }

    private var dayTotals: MacroTotals { nutrition.totals(on: vm.selectedDate) }
    private var groups: [(meal: MealCategory, entries: [NutritionEntry], calories: Double)] {
        vm.groupedEntries(from: nutrition)
    }

    var body: some View {
        WTScreen(title: "Meal Diary", subtitle: vm.selectedDate.mediumDate) {
            WTCard {
                DatePicker("Selected Day", selection: $vm.selectedDate, displayedComponents: .date)
            }

            WTCard(tint: WTColor.lime.opacity(0.06)) {
                HStack {
                    StatBlock(label: "Day Total", value: Format.number(dayTotals.calories), unit: "kcal", tint: WTColor.limeText)
                    Spacer()
                    StatBlock(label: "P / C / F", value: "\(Format.number(dayTotals.protein)) / \(Format.number(dayTotals.carbs)) / \(Format.number(dayTotals.fat)) g")
                }
            }

            ForEach(groups, id: \.meal) { group in
                VStack(alignment: .leading, spacing: WTSpace.s) {
                    HStack {
                        SectionLabel(group.meal.rawValue)
                        Spacer()
                        Text("\(Format.number(group.calories)) kcal")
                            .wtSecondaryText()
                    }

                    if group.entries.isEmpty {
                        WTCard {
                            Text("No \(group.meal.rawValue.lowercased()) items logged.")
                                .wtSecondaryText()
                        }
                    } else {
                        ForEach(group.entries) { entry in
                            let food = nutrition.food(id: entry.foodID)
                            let t = nutrition.totals(for: entry)
                            WTCard(padding: 12) {
                                HStack(spacing: WTSpace.s) {
                                    Button {
                                        router.push(.nutrition(.addFood(foodID: entry.foodID, entryID: entry.id)))
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(food?.name ?? "Food")
                                                .font(.headline)
                                                .foregroundStyle(WTColor.textPrimary)
                                            Text("\(Format.number(entry.quantity, decimals: entry.unit == .grams ? 0 : 1)) \(entry.unit.rawValue) · \(Format.number(t.calories)) kcal")
                                                .wtSecondaryText()
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        vm.pendingDeleteEntry = entry
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(WTColor.error)
                                            .frame(minWidth: 44, minHeight: 44)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Delete \(food?.name ?? "entry")")
                                }
                            }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Add Food", systemImage: "plus") {
                    router.push(.nutrition(.foodSearch))
                }
                LinkButton(title: "Nutrition History") {
                    router.push(.nutrition(.nutritionHistory))
                }
            }
        }
        .overlay {
            if let pending = vm.pendingDeleteEntry {
                let name = nutrition.food(id: pending.foodID)?.name ?? "this entry"
                WTConfirmDialog(
                    title: "Delete food entry?",
                    message: "Remove \(name) from \(pending.meal.rawValue)?",
                    confirmTitle: "Delete",
                    onConfirm: { vm.confirmDelete(into: nutrition) },
                    onCancel: { vm.pendingDeleteEntry = nil }
                )
            }
        }
        .wtBackPill("Nutrition")
    }
}
