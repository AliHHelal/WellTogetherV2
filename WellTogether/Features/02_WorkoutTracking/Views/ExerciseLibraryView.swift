import SwiftUI

// Exercise Library — Feature 2
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 25):
//   A searchable list of exercises with muscle-group filters and visible
//   selection checkboxes. Search and filter changes update the list in place.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Workout Dashboard → Workout Dashboard.
//   • Search exercises field — Filters the list by name; clearing restores all
//     exercises.
//   • Muscle group filter — Filters results by primary muscle group.
//   • Exercise rows with checkboxes — The checkbox selects or deselects the
//     exercise; the name opens its instructions → Exercise Details.
//   • Use Selected Exercises (N) — Creates a session from the chosen exercises
//     → Active Workout.

/// The screen for finding and choosing exercises.
struct ExerciseLibraryView: View {
    @Environment(WorkoutStore.self) private var workouts
    @Environment(Router.self) private var router
    @State private var vm = ExerciseLibraryViewModel()

    private var filtered: [Exercise] { vm.filteredExercises(from: workouts) }

    var body: some View {
        WTScreen(title: "Exercise Library", subtitle: "Select exercises for your session") {
            WTSearchField(text: $vm.searchText, prompt: "Search exercises")

            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel("Muscle Group")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: WTSpace.s) {
                        SelectableChip(title: "All", isSelected: vm.selectedMuscleGroup == nil) {
                            vm.selectedMuscleGroup = nil
                        }
                        ForEach(MuscleGroup.allCases) { group in
                            SelectableChip(title: group.rawValue, isSelected: vm.selectedMuscleGroup == group) {
                                vm.selectedMuscleGroup = (vm.selectedMuscleGroup == group) ? nil : group
                            }
                        }
                    }
                }

                SectionLabel("Equipment")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: WTSpace.s) {
                        SelectableChip(title: "Any", isSelected: vm.selectedEquipment == nil) {
                            vm.selectedEquipment = nil
                        }
                        ForEach(Equipment.allCases) { eq in
                            SelectableChip(title: eq.title, isSelected: vm.selectedEquipment == eq) {
                                vm.selectedEquipment = (vm.selectedEquipment == eq) ? nil : eq
                            }
                        }
                    }
                }
            }

            if filtered.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No matching exercises",
                    message: "Try clearing your search or changing the muscle group and equipment filters."
                )
            } else {
                VStack(spacing: WTSpace.s) {
                    ForEach(filtered) { row($0) }
                }
            }

            onlineSection
        }
        .task(id: vm.onlineKey) { await vm.searchOnline(store: workouts) }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if vm.selectedIDs.isEmpty {
                    SecondaryButton(title: "Back to Workout") {
                        vm.cancelAndBack(store: workouts, router: router)
                    }
                } else {
                    PrimaryButton(title: "Use Selected Exercises (\(vm.selectedIDs.count))", systemImage: "play.fill") {
                        if workouts.draftSession == nil {
                            vm.startWorkout(into: workouts, router: router)
                        } else {
                            vm.showReplaceConfirm = true
                        }
                    }
                }
            }
        }
        .overlay {
            if vm.showReplaceConfirm {
                ReplaceWorkoutDialog(onConfirm: {
                    vm.showReplaceConfirm = false
                    vm.startWorkout(into: workouts, router: router)
                }, onCancel: { vm.showReplaceConfirm = false })
            }
        }
        .wtBackPill("Workout")
        .onAppear {
            vm.loadPreselectionIfNeeded(from: workouts)
        }
    }

    // MARK: Online library

    /// The online results, or a message that explains why there are none.
    @ViewBuilder
    private var onlineSection: some View {
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Online Exercise Library")
            switch vm.online.phase {
            case .idle:
                Text("Type at least 3 letters or choose a muscle group to search hundreds more exercises.")
                    .wtSecondaryText()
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
                    Text("Exercises and pictures from wger.de (Creative Commons). The author is shown with each exercise.")
                        .font(.footnote)
                        .foregroundStyle(WTColor.textSecondary)
                }
            }
        }
    }

    /// The whole left part (box and picture) ticks the exercise; the rest opens its instructions.
    private func row(_ exercise: Exercise) -> some View {
        let isSelected = vm.selectedIDs.contains(exercise.id)
        return WTCard(padding: 12) {
            HStack(spacing: WTSpace.m) {
                Button {
                    vm.toggle(exercise.id)
                } label: {
                    HStack(spacing: WTSpace.s) {
                        Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                            .font(.title2)
                            .foregroundStyle(isSelected ? WTColor.orange : WTColor.textMuted)
                            .frame(minWidth: 44, minHeight: 52)
                        PictureTile(url: exercise.imageURL, systemName: exercise.muscleGroup.symbol)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSelected ? "Deselect \(exercise.name)" : "Select \(exercise.name)")

                Button {
                    router.push(.workout(.exerciseDetails(exerciseID: exercise.id)))
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name)
                                .font(.headline)
                                .foregroundStyle(WTColor.textPrimary)
                                .multilineTextAlignment(.leading)
                            Text(exercise.summary).wtSecondaryText()
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WTColor.textMuted)
                    }
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
