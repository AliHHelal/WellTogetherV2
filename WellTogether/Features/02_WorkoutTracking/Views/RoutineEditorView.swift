import SwiftUI

// Create / Edit Routine — Workout Tracking (Sprint 4)
// OWNER: Amjad Hussain

struct RoutineEditorView: View {
    let routineID: String?

    @Environment(PlanStore.self) private var plans
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var vm = RoutineEditorViewModel()
    @State private var showLeaveConfirm = false

    var body: some View {
        WTScreen(title: routineID == nil ? "Create Routine" : "Edit Routine") {
            WTTextField(title: "Routine name", text: $vm.name, prompt: "Upper body", error: vm.nameError)

            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel("Exercises")
                if let error = vm.listError { InlineMessage(text: error, kind: .error) }
                if vm.items.isEmpty {
                    EmptyStateView(systemImage: "dumbbell", title: "No exercises yet",
                                   message: "Use Add Exercise to build the routine.")
                }
                ForEach(vm.items) { item in row(item) }
                addMenu
            }

            WTTextArea(title: "Note (optional)", text: $vm.note, prompt: "Rest 60 seconds between sets", lines: 2...4)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Routine") {
                    if vm.save(into: plans, unit: settings.weightUnit) {
                        router.confirm("Routine saved")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel", action: leave)
            }
        }
        .overlay {
            if showLeaveConfirm {
                WTConfirmDialog(title: "Discard changes?", message: "This routine hasn't been saved.",
                                confirmTitle: "Discard", cancelTitle: "Keep Editing",
                                onConfirm: { router.pop() },
                                onCancel: { showLeaveConfirm = false })
            }
        }
        .wtBackPill("Routines", action: leave)
        .onAppear { vm.load(routineID: routineID, plans: plans, unit: settings.weightUnit) }
    }

    private func leave() {
        if vm.hasChanges { showLeaveConfirm = true } else { router.pop() }
    }

    private func row(_ item: RoutineExercise) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: WTSpace.s) {
                HStack {
                    Text(workouts.exercise(id: item.exerciseID)?.name ?? "Exercise")
                        .font(.headline).foregroundStyle(WTColor.textPrimary)
                    Spacer(minLength: 8)
                    RowActionButton(title: "Remove") { vm.remove(id: item.id) }
                }
                Stepper("Sets: \(item.sets)", value: Binding(get: { item.sets }, set: { vm.setSets($0, id: item.id) }), in: 1...10)
                Stepper("Reps: \(item.reps)", value: Binding(get: { item.reps }, set: { vm.setReps($0, id: item.id) }), in: 1...50)
                WTTextField(title: "Load (\(settings.weightUnit.label))",
                            text: Binding(get: { vm.loadTexts[item.id] ?? "" }, set: { vm.setLoadText($0, id: item.id) }),
                            prompt: "0", keyboard: .decimalPad, error: vm.loadError(id: item.id))
            }
            .foregroundStyle(WTColor.textPrimary)
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(MuscleGroup.allCases) { group in
                Menu(group.rawValue) {
                    ForEach(workouts.allExercises.filter { $0.muscleGroup == group }) { exercise in
                        Button(exercise.name) { vm.add(exercise, unit: settings.weightUnit) }
                    }
                }
            }
        } label: {
            Label("Add Exercise", systemImage: "plus")
                .font(.body.weight(.semibold))
                .foregroundStyle(WTColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 50)
                .wtGlass(radius: WTRadius.control)
        }
    }
}
