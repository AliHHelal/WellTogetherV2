import SwiftUI

// Reusable pieces for the Progress Sharing screens (Feature 7 · Sayed Hadi).
// Design: Figma "Social Feed", "Post Details", "Post Details (report)" · design document pages 50–53.

// MARK: - Banner

/// A one-off confirmation shown at the top of a screen ("Report sent…").
struct SocialBanner: Equatable {
    let text: String
    let kind: InlineMessage.Kind
}

// MARK: - Names

/// "me" is not in the people directory, so names go through here.
struct SocialNames {
    let social: SocialStore
    let profile: ProfileStore

    func name(_ id: String) -> String {
        id == SocialStore.meID ? profile.profile.displayName : social.name(of: id)
    }

    func member(_ id: String) -> Member {
        if id == SocialStore.meID {
            return Member(id: id, displayName: profile.profile.displayName, bio: profile.profile.bio)
        }
        return social.member(id: id) ?? Member(id: id, displayName: "Member", bio: "")
    }
}

// MARK: - Attachments

/// The workout on a post. MY posts read the SAME saved session Workout History shows (`attachedWorkoutID`);
/// other members' posts carry only their public numbers. Notes and private data are never shown.
struct AttachedWorkoutCard: View {
    let post: Post
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router

    var body: some View {
        if let session = post.attachedWorkoutID.flatMap({ workouts.session(id: $0) }) {
            Button {
                router.push(.workout(.workoutSummary(sessionID: session.id)))
            } label: {
                row(name: session.name, minutes: session.durationMinutes, sets: session.totalSets,
                    volume: session.volumeKg, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the saved workout")
        } else if let shared = post.sharedWorkout {
            row(name: shared.name, minutes: shared.durationMinutes, sets: shared.sets, volume: shared.volumeKg,
                showsChevron: false)
        }
    }

    private func row(name: String, minutes: Int, sets: Int, volume: Double, showsChevron: Bool) -> some View {
        HStack(spacing: 12) {
            IconTile(systemName: "dumbbell.fill", tint: WTColor.orange, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                Text("\(minutes) min · \(sets) sets · \(settings.weightText(volume))")
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
            }
        }
        .padding(10)
        .background(WTColor.surface2.opacity(0.6), in: RoundedRectangle(cornerRadius: WTRadius.chip, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Attached workout: \(name), \(minutes) minutes, \(sets) sets")
    }
}

/// A shared badge on a post (lime = achievements).
struct AttachedBadgeRow: View {
    let badgeID: String

    var body: some View {
        if let badge = BadgeCatalog.all.first(where: { $0.id == badgeID }) {
            HStack(spacing: 12) {
                IconTile(systemName: badge.symbol, tint: WTColor.lime, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(badge.title).font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                    Text(badge.summary).font(.footnote).foregroundStyle(WTColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(WTColor.surface2.opacity(0.6), in: RoundedRectangle(cornerRadius: WTRadius.chip, style: .continuous))
            .accessibilityElement(children: .combine)
        }
    }
}

/// Image placeholder (no uploaded media in demo mode).
struct ImagePlaceholderTile: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "photo").accessibilityHidden(true)
            Text("Image attached")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(WTColor.textSecondary)
        .frame(maxWidth: .infinity, minHeight: 90)
        .background(WTColor.surface2.opacity(0.6), in: RoundedRectangle(cornerRadius: WTRadius.chip, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Post card

/// One post in the Social Feed or on a profile: author · time · text · attachments · actions.
struct PostCard: View {
    let post: Post
    var showsActions: Bool = true

    @Environment(SocialStore.self) private var social
    @Environment(ModerationStore.self) private var moderation
    @Environment(BlockStore.self) private var blocks
    @Environment(Router.self) private var router

    var body: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                PostAuthorRow(post: post)

                Button {
                    router.push(.social(.postDetails(postID: post.id)))
                } label: {
                    Text(post.text)
                        .font(.body)
                        .foregroundStyle(WTColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the post")

                if post.hasImage == true { ImagePlaceholderTile() }
                AttachedWorkoutCard(post: post)
                if let badgeID = post.attachedBadgeID { AttachedBadgeRow(badgeID: badgeID) }

                if showsActions {
                    WTDivider()
                    PostActionBar(post: post,
                                  likeCount: post.likeCount,
                                  liked: post.likedByMe,
                                  commentCount: social.comments(for: post).filter { !moderation.isRemoved($0.id) && !blocks.isBlocked($0.authorID) }.count,
                                  onLike: { social.toggleLike(post.id) })
                }
            }
        }
    }
}

/// Avatar · name (opens their profile) · "1h ago · Friends".
struct PostAuthorRow: View {
    let post: Post

    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router

    var body: some View {
        let names = SocialNames(social: social, profile: profile)
        let isMine = post.authorID == SocialStore.meID

        Button {
            if isMine {
                router.push(.shared(.myProfile))
            } else {
                router.push(.social(.publicProfile(userID: post.authorID)))
            }
        } label: {
            HStack(spacing: 10) {
                PersonAvatar(member: names.member(post.authorID), size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text(isMine ? "\(names.name(post.authorID)) (you)" : names.name(post.authorID))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WTColor.textPrimary)
                    Text("\(post.date.relativeText) · \(post.audience.rawValue)" + (post.editedAt == nil ? "" : " · edited"))
                        .font(.footnote)
                        .foregroundStyle(WTColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(isMine ? "Opens your profile" : "Opens their public profile")
    }
}

/// Like · Comment · Share · Report. Every action has a text label (not icon-only) and a 44 pt target.
struct PostActionBar: View {
    let post: Post
    let likeCount: Int
    let liked: Bool
    let commentCount: Int
    let onLike: () -> Void
    /// Set by Post Details to open the report dialog in place; otherwise Report opens Post Details with it.
    var onReport: (() -> Void)? = nil
    /// Set by Post Details so "Comment" just focuses the list below.
    var onComment: (() -> Void)? = nil

    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router

    private var isMine: Bool { post.authorID == SocialStore.meID }

    var body: some View {
        HStack(spacing: 4) {
            action(liked ? "Liked" : "Like", count: likeCount,
                   systemImage: liked ? "heart.fill" : "heart",
                   tint: liked ? WTColor.orangeText : WTColor.textSecondary, action: onLike)
                .accessibilityAddTraits(liked ? .isSelected : [])

            action("Comment", count: commentCount, systemImage: "bubble.left") {
                if let onComment { onComment() } else { router.push(.social(.postDetails(postID: post.id))) }
            }

            if !post.isGroupPost {
                action("Share", count: nil, systemImage: "paperplane") {
                    router.push(.social(.createPost(draft: shareDraft)))
                }
            }

            Spacer(minLength: 0)

            if !isMine {
                action("Report", count: nil, systemImage: "flag") {
                    if let onReport { onReport() } else { router.push(.social(.reportPost(postID: post.id))) }
                }
            }
        }
    }

    /// Sharing someone's post starts a new post that credits them (and keeps their workout card for my own posts).
    private var shareDraft: PostDraft {
        let author = SocialNames(social: social, profile: profile).name(post.authorID)
        let excerpt = post.text.count > 120 ? String(post.text.prefix(117)) + "…" : post.text
        let text = isMine ? post.text : "Inspired by \(author): \u{201C}\(excerpt)\u{201D}"
        return PostDraft(text: text, attachedWorkoutID: isMine ? post.attachedWorkoutID : nil)
    }

    private func action(_ title: String, count: Int?, systemImage: String,
                        tint: Color = WTColor.textSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                Text(title)
                if let count, count > 0 { Text("\(count)") }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count.map { $0 > 0 ? "\(title), \($0)" : title } ?? title)
    }
}

// MARK: - Report dialog

/// The glass "Report this post" dialog (Figma "Post Details (report)"). Reasons + optional details.
/// The reporter stays anonymous to the reported member.
struct ReportDialog: View {
    let target: ReportTarget
    let onDone: (ReportViewModel.Outcome) -> Void
    let onCancel: () -> Void

    @Environment(ModerationStore.self) private var moderation
    @State private var vm = ReportViewModel()

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityHidden(true)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(target.title)
                        .font(.system(.title2, weight: .heavy))
                        .fontWidth(.condensed)
                        .foregroundStyle(WTColor.textPrimary)
                    Text("Tell us why. Admins review every report and the reporter stays anonymous.")
                        .wtSecondaryText()
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 8) {
                        ForEach(ReportReason.allCases) { reason in
                            ChoiceRow(title: reason.rawValue, isSelected: vm.reason == reason) { vm.reason = reason }
                        }
                    }
                    if let error = vm.reasonError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }

                    WTTextArea(title: "Details (optional)", text: $vm.details,
                               prompt: "Anything that helps the admin team", lines: 2...4,
                               footnote: "\(vm.details.count) / \(ReportViewModel.maxDetails)")
                    if let error = vm.detailsError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }

                    PrimaryButton(title: "Submit Report") {
                        if let outcome = vm.submit(target, moderation: moderation) {
                            onDone(outcome)
                        }
                    }
                    .padding(.top, 4)
                    SecondaryButton(title: "Cancel", action: onCancel)
                }
                .padding(20)
                .frame(maxWidth: 440)
                .wtGlass(radius: 26)
                .padding(.horizontal, 24)
                .padding(.vertical, 40)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }
}
