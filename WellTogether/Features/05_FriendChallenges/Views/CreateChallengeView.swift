import SwiftUI

// Create Challenge — Feature 5 · OWNER: Hussain
// Design: Figma "Create Challenge" (16:1374) · design document page 40.
//
// SPEC (design document, page 40):
//   A new challenge draft form. The create and invite screens come before the
//   active challenge.
//
// UI elements → what they do:
//   • Header / Back — Returns to the list → Challenges Dashboard.
//   • Challenge name — The visible name of the challenge.
//   • Challenge type — The measured activity (for example total steps).
//   • Target per participant — A positive total for the whole period.
//   • Start / end dates — The challenge duration; the end must follow the
//     start.
//   • Visibility — Restricts who can discover and join.
//   • Next: Invite Friends button — Keeps the draft and chooses participants →
//     Invite Friends.
//   • Cancel button — Discards the draft → Challenges Dashboard.
//
// MVVM: form state + validation live in CreateChallengeViewModel; the draft is kept in ChallengeStore.

/// The screen for creating or editing a challenge.
struct CreateChallengeView: View {
    /// nil = a new challenge. Otherwise the host edits this one.
    var challengeID: String? = nil

    @Environment(ChallengeStore.self) private var store
    @Environment(Router.self) private var router
    @State private var viewModel = CreateChallengeViewModel()

    var body: some View {
        @Bindable var vm = viewModel

        WTScreen(title: challengeID == nil ? "Create Challenge" : "Edit Challenge") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTTextField(title: "Challenge name", text: $vm.name, prompt: "7-Day Step Challenge",
                            error: vm.nameError)

                if vm.canChangeTarget {
                    SectionLabel("Challenge type").padding(.top, WTSpace.xs)
                    FlowLayout(spacing: 8) {
                        ForEach(ChallengeType.allCases) { type in
                            SelectableChip(title: type.rawValue, systemImage: type.symbol, isSelected: vm.type == type) {
                                vm.setType(type)
                            }
                        }
                    }

                    WTTextField(title: "Target per participant (\(vm.type.unit))", text: $vm.targetText,
                                prompt: ChallengeFormat.field(vm.type.defaultTarget),
                                keyboard: .decimalPad, error: vm.targetError)
                    Text("A total for the whole challenge, not per day.")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                } else {
                    InlineMessage(text: "The type and target stay the same because someone has already logged progress.", kind: .info)
                }

                if vm.canChangeStart {
                    FormRow(title: "Start date") {
                        DatePicker("Start date", selection: $vm.startDate, in: Date().startOfDay..., displayedComponents: .date)
                            .labelsHidden()
                            .tint(WTColor.orange)
                    }
                }
                FormRow(title: "End date") {
                    DatePicker("End date", selection: $vm.endDate, displayedComponents: .date)
                        .labelsHidden()
                        .tint(WTColor.orange)
                }
                if let dateError = vm.dateError {
                    Text(dateError).font(.footnote).foregroundStyle(WTColor.error)
                }

                SectionLabel("Visibility").padding(.top, WTSpace.xs)
                FilterChips(options: ChallengeVisibility.allCases, selection: $vm.visibility) { $0.rawValue }
                Text(vm.visibility.explanation)
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if let challengeID {
                    PrimaryButton(title: "Save Changes", systemImage: "checkmark") {
                        if vm.saveEdit(of: challengeID, into: store) {
                            router.confirm("Challenge updated")
                            router.pop()
                        }
                    }
                    LinkButton(title: "Cancel") { router.pop() }
                } else {
                    PrimaryButton(title: "Next: Invite Friends", systemImage: "person.badge.plus") {
                        if vm.saveDraft(into: store) {
                            router.push(.challenges(.inviteFriends(challengeID: nil)))
                        }
                    }
                    LinkButton(title: "Cancel") {
                        vm.discard(from: store)
                        router.popTo(.challenges(.dashboard))
                    }
                }
            }
        }
        .wtBackPill(challengeID == nil ? "Challenges" : "Challenge Details")
        .onAppear {
            if let challengeID {
                if !vm.load(editing: challengeID, from: store) { router.pop() }
            } else {
                vm.load(from: store)
            }
        }
    }
}
