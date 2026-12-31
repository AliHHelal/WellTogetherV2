import SwiftUI

// Steps & Active Minutes — Workout Tracking (Sprint 4)
// OWNER: Amjad Hussain
// The member types these in. The app does not read a step counter, and the screen says so.

/// The screen for logging steps and active minutes.
struct ActivityLogView: View {
    @Environment(ActivityStore.self) private var activity
    @Environment(AppEnvironment.self) private var env
    @State private var vm = ActivityLogViewModel()
    @State private var showDeleteConfirm = false

    private var week: [ActivityDay] { activity.history(days: 7).reversed() }

    var body: some View {
        WTScreen(title: "Steps & Activity", subtitle: "Copy the numbers from your phone or watch") {
            if let message = vm.savedMessage { InlineMessage(text: message, kind: .success) }

            FormRow(title: "Day") {
                DatePicker("Day", selection: Binding(get: { vm.date }, set: { vm.load($0, from: activity) }),
                           in: ...Date(), displayedComponents: .date)
                    .labelsHidden()
                    .tint(WTColor.orange)
            }
            WTTextField(title: "Steps", text: $vm.stepsText, prompt: "0", keyboard: .numberPad, error: vm.stepsError)
            WTTextField(title: "Active minutes", text: $vm.minutesText, prompt: "0", keyboard: .numberPad, error: vm.minutesError)

            WTCard {
                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Last 7 days")
                    if week.allSatisfy({ $0.steps == 0 && $0.activeMinutes == 0 }) {
                        Text("Nothing logged yet.").wtSecondaryText()
                    } else {
                        ForEach(week) { day in
                            HStack {
                                Text(day.date.compactDay).foregroundStyle(WTColor.textPrimary)
                                Spacer(minLength: 8)
                                Text("\(Format.number(Double(day.steps))) steps · \(day.activeMinutes) min")
                                    .foregroundStyle(WTColor.textSecondary)
                            }
                            .font(.body)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save") {
                    if vm.save(into: activity) { env.refreshBadges() }
                }
                if activity.days[vm.date.dayKey] != nil {
                    LinkButton(title: "Delete This Day's Entry") { showDeleteConfirm = true }
                }
            }
        }
        .overlay {
            if showDeleteConfirm {
                WTConfirmDialog(title: "Delete entry?", message: "Steps and active minutes for \(vm.date.shortDay) will be removed.",
                                confirmTitle: "Delete",
                                onConfirm: {
                                    vm.remove(from: activity)
                                    showDeleteConfirm = false
                                },
                                onCancel: { showDeleteConfirm = false })
            }
        }
        .wtBackPill("Workout")
        .onAppear { vm.load(vm.date, from: activity) }
    }
}
