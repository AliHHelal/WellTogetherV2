import SwiftUI

// Your Week — Recommendations & AI (Sprint 4)
// OWNER: Ali Hussain
// Summary of the last 7 days and a workout plan the member can keep. Violet is the AI colour.

/// The screen about the member's week.
struct WeeklyReviewView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(RecommendationStore.self) private var recommendations
    @Environment(WorkoutStore.self) private var workouts
    @Environment(PlanStore.self) private var plans
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var vm = WeeklyReviewViewModel()

    var body: some View {
        let totals = env.weeklySummary

        WTScreen(title: "Your Week", subtitle: "Last 7 days, from your own logs.") {
            permissionCard(totals)
            summarySection(totals)
            planSection(totals)
            Text("General guidance only, not medical advice. AI answers can be wrong.")
                .font(.footnote).foregroundStyle(WTColor.textMuted)
        }
        .wtBackPill("Recommendations Dashboard")
    }

    // MARK: Permission

    /// The switch for the AI. Nothing is shared while it is off.
    private func permissionCard(_ totals: WeeklyLogSummary) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                ToggleRow(title: "Use the AI assistant", subtitle: "Shares your weekly totals", isOn: Binding(
                    get: { recommendations.sharesTotals },
                    set: { recommendations.setSharesTotals($0) }))
                Text("When this is on, the line below and your workout preferences go to a free AI service, which may keep them. Your name, notes, moods and meals are never sent. When it is off, everything is made on this device.")
                    .wtSecondaryText()
                    .fixedSize(horizontal: false, vertical: true)
                Text(totals.isEmpty ? "Nothing logged in the last 7 days." : totals.promptText)
                    .font(.footnote.monospaced()).foregroundStyle(WTColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Summary

    /// The summary of the week.
    @ViewBuilder
    private func summarySection(_ totals: WeeklyLogSummary) -> some View {
        SectionLabel("Summary")
        if totals.isEmpty {
            EmptyStateView(systemImage: "calendar", title: "Nothing to summarise yet",
                           message: "Save a workout, a meal or a check-in first.")
        } else {
            if let text = vm.summaryText {
                resultCard(isAI: vm.summaryIsAI) {
                    Text(text).font(.body).foregroundStyle(WTColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            SecondaryButton(title: vm.isSummarising ? "Writing…" : vm.summaryText == nil ? "Summarise My Week" : "Write It Again",
                            systemImage: "sparkles", isEnabled: !vm.isSummarising) {
                Task { await vm.makeSummary(totals, store: recommendations) }
            }
        }
    }

    // MARK: Plan

    /// The suggested workout plan and the button to save it.
    @ViewBuilder
    private func planSection(_ totals: WeeklyLogSummary) -> some View {
        SectionLabel("Workout plan")
        if let name = vm.savedPlanName {
            InlineMessage(text: "\(name) was saved to your routines. Open the Workout tab to use it.", kind: .success)
            LinkButton(title: "Open Workout") { router.openTab(.workout) }
        }
        if vm.saveFailed {
            InlineMessage(text: "The plan couldn't be saved. Make a new one and try again.", kind: .error)
        }
        if let plan = vm.plan {
            resultCard(isAI: vm.planIsAI) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(plan.name).font(.headline).foregroundStyle(WTColor.textPrimary)
                    ForEach(plan.exercises) { item in
                        HStack(alignment: .firstTextBaseline) {
                            Text(workouts.exercise(id: item.exerciseID)?.name ?? "Exercise").foregroundStyle(WTColor.textPrimary)
                            Spacer(minLength: 12)
                            Text(detail(item)).foregroundStyle(WTColor.textSecondary)
                        }
                        .font(.subheadline)
                        .accessibilityElement(children: .combine)
                    }
                    Text(plan.note).font(.footnote).foregroundStyle(WTColor.textSecondary)
                }
            }
            PrimaryButton(title: "Save to My Routines", systemImage: "square.and.arrow.down") {
                withAnimation(.snappy) { vm.savePlan(into: plans) }
            }
        }
        SecondaryButton(title: vm.isPlanning ? "Planning…" : vm.plan == nil ? "Suggest a Workout Plan" : "Suggest Another Plan",
                        systemImage: "sparkles", isEnabled: !vm.isPlanning) {
            Task { await vm.makePlan(totals, store: recommendations, workouts: workouts) }
        }
        Text("Nothing is added to your routines or history unless you save it.")
            .font(.footnote).foregroundStyle(WTColor.textSecondary)
    }

    /// Sets, repetitions and weight as text.
    private func detail(_ item: RoutineExercise) -> String {
        let base = "\(item.sets) × \(item.reps)"
        return item.loadKg > 0 ? "\(base) · \(settings.weightText(item.loadKg))" : base
    }

    /// A card that says whether AI or the device made the text.
    private func resultCard<Content: View>(isAI: Bool, @ViewBuilder content: @escaping () -> Content) -> some View {
        WTCard(tint: isAI ? WTColor.violet.opacity(0.08) : nil) {
            VStack(alignment: .leading, spacing: 10) {
                StatusPill(text: isAI ? "Made with AI" : "Made on this device", tint: isAI ? WTColor.violet : WTColor.textSecondary)
                content()
            }
        }
    }
}
