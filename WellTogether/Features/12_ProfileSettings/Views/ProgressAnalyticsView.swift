import SwiftUI

// Progress Analytics — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Progress Analytics" (24:4523) · design document page 78.
//
// Private cross-feature analytics. Labelled metric cards keep units consistent.
// Only the saved workout summary can be shared from here — meals and check-ins never are.

/// The screen with the member's numbers.
struct ProgressAnalyticsView: View {
    @Environment(WorkoutStore.self) private var workouts
    @Environment(NutritionStore.self) private var nutrition
    @Environment(WellnessStore.self) private var wellness
    @Environment(SettingsStore.self) private var settings
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router
    @State private var period: AnalyticsPeriod = .week

    var body: some View {
        let data = AnalyticsSnapshot(period: period, workouts: workouts, nutrition: nutrition,
                                     wellness: wellness, profile: profile.profile)

        WTScreen(title: "Analytics") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: AnalyticsPeriod.allCases, selection: $period) { $0.label }

                MetricCard(label: "Workouts", value: "\(data.workoutsDone)", valueTint: WTColor.orangeText,
                           caption: "of \(data.workoutsTarget) \(period.phrase)",
                           fraction: data.workoutsFraction, barTint: WTColor.orange) {
                    router.push(.workout(.workoutHistory))
                }

                MetricCard(label: "Nutrition",
                           value: data.avgCalories.map { Format.number($0) } ?? "—",
                           valueTint: WTColor.limeText,
                           caption: data.avgCalories == nil ? "no meals logged" : "avg kcal a day",
                           fraction: data.caloriesFraction, barTint: WTColor.lime) {
                    router.push(.nutrition(.nutritionHistory))
                }

                MetricCard(label: "Water",
                           value: waterValue(data.avgWaterML), valueTint: WTColor.blue,
                           caption: data.avgWaterML == nil ? "no check-ins" : "of \(waterTarget(data.waterTargetML)) a day",
                           fraction: data.waterFraction, barTint: WTColor.blue) {
                    if let id = wellness.waterGoal?.id { router.push(.wellness(.goalProgress(goalID: id))) }
                }

                MetricCard(label: "Sleep",
                           value: data.avgSleepHours.map { Format.number($0, decimals: 1) } ?? "—",
                           valueTint: WTColor.violet,
                           caption: data.avgSleepHours == nil ? "no check-ins" : "h avg a night",
                           fraction: data.sleepFraction, barTint: WTColor.violet) {
                    if let id = wellness.sleepGoal?.id { router.push(.wellness(.goalProgress(goalID: id))) }
                }

                NavRow(systemImage: "chart.bar.xaxis", tint: WTColor.blue, title: "Weekly Trends",
                       subtitle: "See how the last weeks compare") { router.push(.shared(.trends)) }

                Text("Only your saved workout summary can be shared. Meals and check-ins are never shared automatically.")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Share Workout Progress", isEnabled: workouts.latestSession != nil) { share() }
                LinkButton(title: "Back to My Profile") { router.pop() }
            }
        }
        .wtBackPill("My Profile")
    }

    // MARK: Helpers

    /// The average water in litres or ounces, or a dash.
    private func waterValue(_ ml: Double?) -> String {
        guard let ml else { return "—" }
        return settings.volumeUnit == .ml ? Format.number(ml / 1000, decimals: 1)
                                          : Format.number(settings.volumeValue(ml), decimals: 0)
    }

    private func waterTarget(_ ml: Double) -> String {
        settings.volumeUnit == .ml ? "\(Format.number(ml / 1000, decimals: 1)) L" : settings.volumeText(ml)
    }

    /// Opens Create Post with the latest saved workout attached. The member decides whether to publish.
    private func share() {
        guard let session = workouts.latestSession else { return }
        let draft = PostDraft(text: "Finished \(session.name) — \(session.durationMinutes) min on WellTogether.",
                              attachedWorkoutID: session.id)
        router.push(.social(.createPost(draft: draft)))
    }
}

/// One number with its progress bar.
private struct MetricCard: View {
    let label: String
    let value: String
    let valueTint: Color
    let caption: String
    let fraction: Double
    let barTint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            WTCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SectionLabel(label)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(WTColor.textMuted)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(value)
                            .font(.system(size: 30, weight: .black)).fontWidth(.condensed)
                            .foregroundStyle(valueTint)
                        Text(caption).wtSecondaryText()
                    }
                    WTProgressBar(value: fraction, tint: barTint, height: 8)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value) \(caption)")
    }
}
