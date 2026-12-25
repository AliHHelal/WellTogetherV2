import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Progress Sharing & Friends.  OWNER: Sayed Hadi (F7)     │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Create Post

@MainActor
@Observable
final class CreatePostViewModel {
    private(set) var draft: PostDraft
    private let original: PostDraft
    private(set) var showErrors = false
    private(set) var submitError: String? = nil
    private(set) var hasImage = false
    private(set) var isPublishing = false

    init(draft: PostDraft) {
        var start = draft
        if start.groupID != nil { start.audience = .group }   // a group draft is always a group post
        self.draft = start
        self.original = start
    }

    // Context that arrived with the draft and must be kept.
    var isGroupLocked: Bool { original.groupID != nil }
    var challengeID: String? { draft.challengeID }
    var badgeID: String? { draft.attachedBadgeID }

    var text: String {
        get { draft.text }
        set {
            draft.text = newValue
            submitError = nil
        }
    }

    var characterCount: Int { draft.text.trimmingCharacters(in: .whitespacesAndNewlines).count }
    var isOverLimit: Bool { characterCount > SocialStore.maxPostLength }
    var counterText: String { "\(characterCount) / \(SocialStore.maxPostLength)" }

    var textError: String? {
        guard showErrors else { return isOverLimit ? "Keep it to \(SocialStore.maxPostLength) characters or fewer." : nil }
        if characterCount == 0 { return "Write something before posting." }
        return isOverLimit ? "Keep it to \(SocialStore.maxPostLength) characters or fewer." : nil
    }

    var groupError: String? {
        guard showErrors, draft.audience == .group, draft.groupID == nil else { return nil }
        return "Choose one of your groups."
    }

    var hasEdits: Bool { draft != original || hasImage }

    func setAudience(_ audience: PostAudience) {
        guard !isGroupLocked else { return }
        draft.audience = audience
        if audience != .group { draft.groupID = nil }
    }

    func chooseGroup(_ groupID: String) {
        guard !isGroupLocked else { return }
        draft.audience = .group
        draft.groupID = groupID
    }

    func attachWorkout(_ id: String?) { draft.attachedWorkoutID = id }

    func removeBadge() { draft.attachedBadgeID = nil }

    func toggleImage() { hasImage.toggle() }

    /// Publishes through the store. Returns the post, or nil when validation failed (errors are shown).
    func publish(social: SocialStore, workouts: WorkoutStore) -> Post? {
        showErrors = true
        submitError = nil
        guard textError == nil, groupError == nil else { return nil }
        isPublishing = true
        defer { isPublishing = false }

        // Freeze the public numbers too, so the card still shows if the session is later deleted.
        let snapshot = draft.attachedWorkoutID
            .flatMap { workouts.session(id: $0) }
            .map { SharedWorkout(name: $0.name, durationMinutes: $0.durationMinutes, sets: $0.totalSets, volumeKg: $0.volumeKg) }
        do {
            let post = try social.createPost(from: draft, authorID: SocialStore.meID, sharedWorkout: snapshot)
            if hasImage { social.setImagePlaceholder(true, for: post.id) }
            return post
        } catch {
            submitError = error.localizedDescription
            return nil
        }
    }
}

// MARK: - Comment composer

@MainActor
@Observable
final class CommentComposerViewModel {
    var text = ""
    private(set) var error: String? = nil
    /// "Comment added. 3 comments now." (Figma "Post Details (comment added)").
    private(set) var confirmation: String? = nil

    /// The comment being changed. nil = writing a new one.
    private(set) var editing: PostComment? = nil

    func beginEdit(_ comment: PostComment) {
        editing = comment
        text = comment.text
    }

    func cancelEdit() {
        editing = nil
        text = ""
        error = nil
    }

    var characterCount: Int { text.trimmingCharacters(in: .whitespacesAndNewlines).count }
    var canSend: Bool { characterCount > 0 && characterCount <= SocialStore.maxCommentLength }
    var counterText: String { "\(characterCount) / \(SocialStore.maxCommentLength)" }

    func textChanged() {
        error = nil
        if !text.isEmpty { confirmation = nil }   // sending clears the field; keep its confirmation visible
    }

    /// Adds the comment. `countAfter` gives the new visible total for the confirmation banner.
    func send(to postID: String, social: SocialStore, countAfter: () -> Int) {
        do {
            if let editing {
                try social.updateOwnComment(editing.id, on: postID, text: text)
                self.editing = nil
                text = ""
                error = nil
                confirmation = "Comment updated."
                return
            }
            try social.addComment(text, to: postID)
            text = ""
            error = nil
            let count = countAfter()
            confirmation = "Comment added. \(count) \(count == 1 ? "comment" : "comments") now."
        } catch {
            self.error = error.localizedDescription
            confirmation = nil
        }
    }
}

// MARK: - Report (posts, comments, profiles)

enum ReportReason: String, CaseIterable, Identifiable, Hashable {
    case spam = "Spam"
    case harassment = "Harassment"
    case offensive = "Offensive language"
    case misleading = "Misleading health claim"
    case impersonation = "Impersonation"
    case other = "Other"

    var id: String { rawValue }
}

/// What is being reported. Built by the screen, sent to `ModerationStore.submit(...)`.
struct ReportTarget: Identifiable, Hashable {
    enum Kind: String { case post = "Post", comment = "Comment", profile = "Profile" }

    let kind: Kind
    /// The id an admin's "Remove" decision hides (post id, or the comment's own id). nil for profiles.
    let contentID: String?
    let reportedUserID: String
    let excerpt: String

    var id: String { "\(kind.rawValue)-\(contentID ?? reportedUserID)" }

    var title: String {
        switch kind {
        case .post: return "Report this post"
        case .comment: return "Report this comment"
        case .profile: return "Report this member"
        }
    }
}

@MainActor
@Observable
final class ReportViewModel {
    enum Outcome: Equatable {
        case sent
        case duplicate
    }

    static let duplicateMessage = "You already reported this. Our team is reviewing it."
    static let maxDetails = 300

    var reason: ReportReason? = nil
    var details = ""
    private(set) var showErrors = false

    var reasonError: String? {
        guard showErrors, reason == nil else { return nil }
        return "Choose a reason."
    }

    var detailsError: String? {
        details.count > Self.maxDetails ? "Keep details to \(Self.maxDetails) characters." : nil
    }

    func reset() {
        reason = nil
        details = ""
        showErrors = false
    }

    /// Sends the report to the admin queue (Feature 11). Returns nil when the form is not valid yet.
    /// Members can never report their own content.
    func submit(_ target: ReportTarget, moderation: ModerationStore) -> Outcome? {
        showErrors = true
        guard let reason, detailsError == nil, target.reportedUserID != SocialStore.meID else { return nil }
        let accepted = moderation.submit(contentType: target.kind.rawValue,
                                         reason: reason.rawValue,
                                         details: details.trimmingCharacters(in: .whitespacesAndNewlines),
                                         postID: target.contentID,
                                         reportedUserID: target.reportedUserID,
                                         excerpt: target.excerpt)
        return accepted ? .sent : .duplicate
    }
}

// MARK: - Friends List

@MainActor
@Observable
final class FriendsListViewModel {
    var query = ""

    func filteredFriends(_ friends: [Member]) -> [Member] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let sorted = friends.sorted { $0.displayName < $1.displayName }
        guard !q.isEmpty else { return sorted }
        return sorted.filter { $0.displayName.lowercased().contains(q) || $0.bio.lowercased().contains(q) }
    }
}
