import SwiftUI

// Nutrition History — Feature 4
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 38):
//   Daily calorie and macro history with period filtering.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Nutrition Dashboard → Nutrition Dashboard.
//   • Period filter — Filters history in place; custom dates reveal start and
//     end inputs.
//   • Day rows — Show date, entries count, calories and macros; tapping opens
//     Meal Diary.
//   • Return to Today — Returns to the Nutrition Dashboard → Nutrition
//     Dashboard.

/// The screen with the totals of past days.
struct NutritionHistoryView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(Router.self) private var router
    @State private var vm = NutritionHistoryViewModel()

    private var summaries: [(date: Date, totals: MacroTotals, count: Int)] {
        vm.dailySummaries(from: nutrition)
    }

    var body: some View {
        WTScreen(title: "Nutrition History", subtitle: "Daily calorie & macro logs") {
            FilterChips(options: NutritionHistoryViewModel.Period.allCases, selection: $vm.selectedPeriod) {
                $0.rawValue
            }

            if vm.selectedPeriod == .custom {
                WTCard {
                    DatePicker("From", selection: $vm.customStart, displayedComponents: .date)
                    DatePicker("To", selection: $vm.customEnd, displayedComponents: .date)
                }
            }

            if summaries.isEmpty {
                EmptyStateView(
                    systemImage: "calendar.badge.exclamationmark",
                    title: "No logs in this period",
                    message: "Try expanding the date range or logging a meal today."
                )
            } else {
                VStack(spacing: WTSpace.s) {
                    ForEach(summaries, id: \.date) { item in
                        NavRow(
                            systemImage: "flame.fill",
                            tint: WTColor.limeText,
                            title: item.date.mediumDate,
                            subtitle: "P \(Format.number(item.totals.protein))g · C \(Format.number(item.totals.carbs))g · F \(Format.number(item.totals.fat))g",
                            badge: "\(Format.number(item.totals.calories)) kcal"
                        ) {
                            router.push(.nutrition(.mealDiaryOn(date: item.date)))
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Return to Today", systemImage: "house") {
                    router.popToRoot()
                }
            }
        }
        .wtBackPill("Nutrition")
    }
}
