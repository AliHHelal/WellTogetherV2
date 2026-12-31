import SwiftUI

// Create Goal — Feature 3 · OWNER: Amjad Hussain
// Design: Figma "Create Goal" (14:783) · design document page 31.
//
// A focused form for a member-defined daily goal. State and validation live in `CreateGoalViewModel`.

/// The screen for a new goal.
struct CreateGoalView: View {
    @Environment(WellnessStore.self) private var wellness
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var viewModel = CreateGoalViewModel()

    var body: some View {
        @Bindable var vm = viewModel

        WTScreen(title: "Create Goal") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTTextField(title: "Goal name", text: $vm.name, prompt: "Evening walk",
                            error: vm.nameError)

                SectionLabel("Category").padding(.top, WTSpace.xs)
                FlowLayout(spacing: 8) {
                    ForEach(GoalCategory.allCases) { category in
                        SelectableChip(title: category.rawValue, isSelected: vm.category == category) {
                            vm.setCategory(category)
                        }
                    }
                }

                if vm.categoryAlreadyExists {
                    InlineMessage(
                        text: "\(vm.category.rawValue) is already tracked by default. Change its target from the goal's Goal Progress screen.",
                        kind: .info)
                } else {
                    HStack(alignment: .top, spacing: 10) {
                        WTTextField(title: "Daily target", text: $vm.targetText, prompt: "30",
                                    keyboard: .decimalPad, error: vm.targetError)
                        WTTextField(title: "Unit", text: $vm.unit, prompt: "minutes",
                                    capitalization: .never, error: vm.unitError)
                    }

                    FormRow(title: "Start date") {
                        DatePicker("Start date", selection: $vm.startDate, displayedComponents: .date)
                            .labelsHidden()
                            .tint(WTColor.orange)
                    }

                    WTCard(padding: 14) {
                        ToggleRow(title: "Daily reminder",
                                  subtitle: "Local notification at \(ReminderScheduler.reminderTimeText)",
                                  isOn: $vm.reminderEnabled)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Goal", isEnabled: !vm.categoryAlreadyExists) {
                    if vm.save(into: wellness) {
                        env.refreshBadges()
                        router.confirm("Goal saved")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel") { router.pop() }
            }
        }
        .wtBackPill("Goals Dashboard")
    }
}
