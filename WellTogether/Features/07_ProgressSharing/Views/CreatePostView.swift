import SwiftUI

// Create Post — Feature 7
// OWNER: Sayed Hadi
// Design: Figma "Create Post_Sayed_202401416".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 51):
//   A text composer with an optional image placeholder and saved-workout
//   attachment. Group and challenge entry points pre-fill the context but use
//   this same screen.
//
// UI elements → what they do:
//   • Header / Back — Returns to the source screen → Social Feed.
//   • Audience selector — Chooses who can see the post; Group opens a joined-
//     group selector in place.
//   • Post text — The update text; text or one attachment is required.
//   • Optional image — An image placeholder only; no uploaded media in the
//     wireframe.
//   • Add / Remove Image — Adds or removes the image attachment in place.
//   • Attached workout — Chooses or removes a saved workout; private wellness
//     notes are never included.
//   • Publish Post button — Validates and publishes to the chosen audience →
//     Social Feed.
//   • Cancel button — Returns without publishing; confirms discard if edited →
//     Social Feed / Group Feed / Challenge Results.

struct CreatePostView: View {
    let draft: PostDraft

    @Environment(SocialStore.self) private var social
    @Environment(WorkoutStore.self) private var workouts
    @Environment(CommunityStore.self) private var community
    @Environment(ChallengeStore.self) private var challenges
    @Environment(SettingsStore.self) private var settings
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var vm: CreatePostViewModel
    @State private var showDiscard = false

    init(draft: PostDraft) {
        self.draft = draft
        _vm = State(initialValue: CreatePostViewModel(draft: draft))
    }

    /// Where Back / Cancel return to.
    private var sourceTitle: String {
        if draft.groupID != nil { return "Group Feed" }
        if draft.challengeID != nil { return "Challenge Results" }
        if draft.attachedBadgeID != nil { return "Badge Details" }
        return "Social Feed"
    }

    var body: some View {
        WTScreen(title: "Create Post") {
            VStack(alignment: .leading, spacing: WTSpace.l) {
                if let error = vm.submitError {
                    InlineMessage(text: error, kind: .error)
                }
                audienceSection
                contextSection

                VStack(alignment: .leading, spacing: 6) {
                    WTTextArea(title: "Post text", text: $vm.text,
                               prompt: vm.draft.audience == .group ? "Share something with the group…"
                                                                   : "Share an update with your friends…",
                               lines: 4...10)
                    HStack {
                        if let error = vm.textError {
                            Text(error).font(.footnote).foregroundStyle(WTColor.error)
                        }
                        Spacer(minLength: 8)
                        Text(vm.counterText)
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(vm.isOverLimit ? WTColor.error : WTColor.textSecondary)
                            .accessibilityLabel("\(vm.characterCount) of \(SocialStore.maxPostLength) characters")
                    }
                }

                imageSection
                workoutSection

                Label("Private meals, check-ins and notes are never included.", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(WTColor.textSecondary)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: vm.isPublishing ? "Publishing…" : "Publish Post", isEnabled: !vm.isPublishing) {
                    publish()
                }
                SecondaryButton(title: "Cancel") { cancel() }
            }
        }
        .overlay {
            if showDiscard {
                WTConfirmDialog(title: "Discard this post?",
                                message: "Your text and attachments will not be saved.",
                                confirmTitle: "Discard",
                                cancelTitle: "Keep Editing",
                                onConfirm: {
                                    showDiscard = false
                                    router.pop()
                                },
                                onCancel: { withAnimation(.easeOut(duration: 0.15)) { showDiscard = false } })
            }
        }
        .wtBackPill(sourceTitle) { cancel() }
    }

    // MARK: Sections

    @ViewBuilder
    private var audienceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Audience").wtSectionLabel()
            if vm.isGroupLocked, let groupID = vm.draft.groupID {
                WTCard(padding: 12) {
                    HStack(spacing: 12) {
                        IconTile(systemName: "person.3.fill", tint: WTColor.blue, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(community.group(id: groupID)?.name ?? "Group")
                                .font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            Text("Group post · only members of this group see it").wtSecondaryText()
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "lock.fill").foregroundStyle(WTColor.textMuted)
                            .accessibilityLabel("Audience locked")
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                FilterChips(options: PostAudience.allCases,
                            selection: Binding(get: { vm.draft.audience }, set: { vm.setAudience($0) })) { $0.rawValue }
                Text(audienceHint).font(.footnote).foregroundStyle(WTColor.textSecondary)
                if vm.draft.audience == .group {
                    groupPicker
                }
            }
        }
    }

    private var audienceHint: String {
        switch vm.draft.audience {
        case .friends: return "Only your friends see this post."
        case .group: return "Only members of the chosen group see it, in that group's feed."
        case .publicPost: return "Anyone on WellTogether can see this post and your public profile shows it."
        }
    }

    @ViewBuilder
    private var groupPicker: some View {
        let joined = community.groups.filter { community.isMember($0.id) }
        if joined.isEmpty {
            InlineMessage(text: "You have not joined a group yet. Join one in Communities first.", kind: .info)
        } else {
            VStack(spacing: 8) {
                ForEach(joined) { group in
                    ChoiceRow(title: group.name, detail: group.category,
                              isSelected: vm.draft.groupID == group.id) { vm.chooseGroup(group.id) }
                }
            }
        }
        if let error = vm.groupError {
            Text(error).font(.footnote).foregroundStyle(WTColor.error)
        }
    }

    /// Context that came with the draft (challenge results, a badge) is kept and shown.
    @ViewBuilder
    private var contextSection: some View {
        if let challengeID = vm.challengeID {
            WTCard(padding: 12) {
                HStack(spacing: 12) {
                    IconTile(systemName: "trophy.fill", tint: WTColor.lime, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Challenge results").wtSectionLabel()
                        Text(challenges.challenge(id: challengeID)?.name ?? "Challenge")
                            .font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                    }
                    Spacer(minLength: 0)
                }
            }
            .accessibilityElement(children: .combine)
        }
        if let badgeID = vm.badgeID {
            VStack(alignment: .leading, spacing: 6) {
                Text("Shared badge").wtSectionLabel()
                AttachedBadgeRow(badgeID: badgeID)
                LinkButton(title: "Remove badge") { vm.removeBadge() }
            }
        }
    }

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if vm.hasImage {
                ImagePlaceholderTile()
            }
            Button {
                vm.toggleImage()
            } label: {
                Label(vm.hasImage ? "Remove image" : "Add image (optional)",
                      systemImage: vm.hasImage ? "xmark.circle" : "photo.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WTColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .wtGlass(radius: WTRadius.control)
            }
            .buttonStyle(.plain)
            Text("Image placeholder only — demo mode does not upload media.")
                .font(.caption).foregroundStyle(WTColor.textMuted)
        }
    }

    private var workoutSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Attached workout").wtSectionLabel()
            let choices = workoutChoices
            if choices.isEmpty {
                Text("No saved workouts yet. Finish a workout to share it.").wtSecondaryText()
            } else {
                ChoiceRow(title: "No workout", isSelected: vm.draft.attachedWorkoutID == nil) { vm.attachWorkout(nil) }
                ForEach(choices) { session in
                    ChoiceRow(title: session.name,
                              detail: "\(session.date.shortDay) · \(session.durationMinutes) min · \(session.totalSets) sets · \(settings.weightText(session.volumeKg))",
                              isSelected: vm.draft.attachedWorkoutID == session.id) {
                        vm.attachWorkout(session.id)
                    }
                }
            }
        }
    }

    /// The last few saved sessions, plus the one the draft arrived with.
    private var workoutChoices: [WorkoutSession] {
        var list = Array(workouts.sortedSessions.prefix(4))
        if let id = draft.attachedWorkoutID, !list.contains(where: { $0.id == id }), let session = workouts.session(id: id) {
            list.insert(session, at: 0)
        }
        return list
    }

    // MARK: Actions

    private func publish() {
        guard let post = vm.publish(social: social, workouts: workouts) else { return }
        if post.groupID != nil {
            community.syncMyPostCount(from: social.posts)   // "Community Voice" badge input
        }
        env.refreshBadges()
        router.pop()
    }

    private func cancel() {
        if vm.hasEdits {
            withAnimation(.easeOut(duration: 0.15)) { showDiscard = true }
        } else {
            router.pop()
        }
    }
}
