import SwiftUI

// Create Group — Feature 6 · OWNER: Sayed Hadi
// Design: Figma "Create Group" (16:2578) · design document page 48.
//
// SPEC (design document, page 48):
//   A new-community form with an explicit privacy choice and guidelines. The
//   creator becomes the group host but gets no platform moderation powers.
//
// UI elements → what they do:
//   • Header / Back — Returns to discovery → Community Discovery.
//   • Group name — A unique, meaningful name.
//   • Description — The purpose of the community.
//   • Category — The discovery category.
//   • Privacy — Public allows immediate joining; private requires host
//     approval.
//   • Group guidelines — Member-facing discussion rules.
//   • Create Group button — Saves the group with the creator as host → Group
//     Details (new group).
//   • Cancel button — Discards the form → Community Discovery.
//
// MVVM: form state + validation (unique name, lengths) live in CreateGroupViewModel.

/// The screen for creating or editing a group.
struct CreateGroupView: View {
    /// nil = a new group. Otherwise the host edits this one.
    var groupID: String? = nil

    @Environment(CommunityStore.self) private var community
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var viewModel = CreateGroupViewModel()

    var body: some View {
        @Bindable var vm = viewModel

        WTScreen(title: isEditing ? "Edit Group" : "Create Group") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTTextField(title: "Group name", text: $vm.name, prompt: "Sunrise Walkers",
                            error: vm.nameError(community: community))

                VStack(alignment: .leading, spacing: 6) {
                    WTTextArea(title: "Description", text: $vm.about,
                               prompt: "What is this community for?", lines: 3...6,
                               footnote: "\(vm.about.count)/\(CreateGroupViewModel.maxAbout)")
                    if let error = vm.aboutError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                }

                SectionLabel("Group picture").padding(.top, WTSpace.xs)
                PhotoField(url: $vm.photoURL, isUploading: $vm.isUploadingPhoto)

                SectionLabel("Category").padding(.top, WTSpace.xs)
                FlowLayout(spacing: 8) {
                    ForEach(community.categories, id: \.self) { category in
                        SelectableChip(title: category, isSelected: vm.category == category) {
                            vm.setCategory(category)
                        }
                    }
                }

                SectionLabel("Privacy").padding(.top, WTSpace.xs)
                FilterChips(options: GroupPrivacy.allCases, selection: $vm.privacy) { $0.rawValue }
                Text(vm.privacy.explanation).font(.footnote).foregroundStyle(WTColor.textSecondary)

                VStack(alignment: .leading, spacing: 6) {
                    WTTextArea(title: "Group guidelines", text: $vm.guidelines,
                               prompt: "Be kind. No medical advice. Respect everyone's pace.", lines: 3...8,
                               footnote: "Rules members read before joining. \(vm.guidelines.count)/\(CreateGroupViewModel.maxGuidelines)")
                    if let error = vm.guidelinesError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                }

                if isEditing {
                    InlineMessage(text: "Members see the changes straight away. If you make a group public, anyone can join without asking.", kind: .info)
                } else {
                    InlineMessage(text: "You will be the group host. Hosts manage their own group's discussion. They do not get platform-wide moderation powers.",
                                  kind: .info)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: isEditing ? "Save Changes" : "Create Group", systemImage: isEditing ? "checkmark" : "plus",
                              isEnabled: !vm.isUploadingPhoto) {
                    guard let group = vm.save(into: community) else { return }
                    router.confirm(isEditing ? "Group updated" : "Group created")
                    if isEditing {
                        router.pop()
                    } else {
                        env.refreshBadges()   // joined groups → "Community Starter"
                        router.popTo(.community(.discovery))
                        router.push(.community(.groupDetails(groupID: group.id)))
                    }
                }
                LinkButton(title: "Cancel", action: cancel)
            }
        }
        .wtBackPill(isEditing ? "Group Details" : "Community Discovery")
        .onAppear {
            // Only the host can edit, even when the screen is opened from the Developer menu.
            if let groupID, community.membership(of: groupID) == .host, let group = community.group(id: groupID) {
                viewModel.load(group)
            } else if isEditing {
                router.pop()
            }
        }
    }

    private var isEditing: Bool { groupID != nil }

    private func cancel() {
        if isEditing { router.pop() } else { router.popTo(.community(.discovery)) }
    }
}
