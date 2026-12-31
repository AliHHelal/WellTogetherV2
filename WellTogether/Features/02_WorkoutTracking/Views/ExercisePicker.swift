import SwiftUI

// Add Exercises (sheet) — used by Create Routine (Workout Tracking) and Set a Workout Plan (Coach & Advisor Feedback)
// OWNERS: Sayed Hadi (coach plan), Amjad Hussain (routines)
// The built-in exercises and the Online Exercise Library, with the same search as the member's library.

/// The sheet for choosing one or more exercises.
struct ExercisePicker: View {
    let onAdd: ([Exercise]) -> Void

    @Environment(WorkoutStore.self) private var workouts
    @Environment(\.dismiss) private var dismiss
    @State private var vm = ExerciseLibraryViewModel()

    var body: some View {
        WTScreen(title: "Add Exercises", subtitle: "Built-in and online") {
            WTSearchField(text: $vm.searchText, prompt: "Search exercises")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: WTSpace.s) {
                    SelectableChip(title: "All", isSelected: vm.selectedMuscleGroup == nil) { vm.selectedMuscleGroup = nil }
                    ForEach(MuscleGroup.allCases) { group in
                        SelectableChip(title: group.rawValue, isSelected: vm.selectedMuscleGroup == group) {
                            vm.selectedMuscleGroup = vm.selectedMuscleGroup == group ? nil : group
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel("Built-in exercises")
                let builtIn = vm.filteredExercises(from: workouts)
                if builtIn.isEmpty { Text("No built-in exercise matches.").wtSecondaryText() }
                ForEach(builtIn) { row($0) }
            }

            onlineSection
        }
        .task(id: vm.onlineKey) { await vm.searchOnline(store: workouts) }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: vm.selectedIDs.isEmpty ? "Select Exercises" : "Add Selected (\(vm.selectedIDs.count))",
                              systemImage: "plus", isEnabled: !vm.selectedIDs.isEmpty) {
                    onAdd(vm.selectedExercises(from: workouts))
                    dismiss()
                }
                LinkButton(title: "Cancel") { dismiss() }
            }
        }
    }

    /// The online results, or a message that explains why there are none.
    @ViewBuilder
    private var onlineSection: some View {
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Online Exercise Library")
            switch vm.online.phase {
            case .idle:
                Text("Type at least 3 letters or choose a muscle group to search hundreds more exercises.").wtSecondaryText()
            case .loading:
                HStack(spacing: WTSpace.s) {
                    ProgressView()
                    Text("Searching online…").wtSecondaryText()
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            case .failed(let message):
                InlineMessage(text: message, kind: .warning)
                SecondaryButton(title: "Try Again", systemImage: "arrow.clockwise") { vm.online.retry() }
            case .results(let found):
                let exercises = vm.onlineExercises(from: found, store: workouts)
                if exercises.isEmpty {
                    Text("Nothing more found online for this search.").wtSecondaryText()
                } else {
                    ForEach(exercises) { row($0) }
                }
            }
        }
    }

    /// One exercise with a check box.
    private func row(_ exercise: Exercise) -> some View {
        let isSelected = vm.selectedIDs.contains(exercise.id)
        return Button { vm.toggle(exercise.id) } label: {
            WTCard(padding: 12) {
                HStack(spacing: WTSpace.m) {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.title2)
                        .foregroundStyle(isSelected ? WTColor.orange : WTColor.textMuted)
                    PictureTile(url: exercise.imageURL, systemName: exercise.muscleGroup.symbol)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name).font(.headline).foregroundStyle(WTColor.textPrimary)
                        Text(exercise.summary).wtSecondaryText()
                        if let credit = exercise.credit {
                            Text(credit).font(.caption2).foregroundStyle(WTColor.textSecondary).lineLimit(2)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
