import SwiftUI

// Edit Post — Community & Social Feed (Sprint 4)
// OWNER: Sayed Hadi
// Only the text can change. Who can see the post and its attachments stay the same.

/// The screen for changing my own post.
struct EditPostView: View {
    let postID: String

    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router
    @State private var text = ""
    @State private var error: String?
    @State private var showDiscard = false

    private var post: Post? {
        social.post(id: postID).flatMap { $0.authorID == SocialStore.meID ? $0 : nil }
    }
    private var count: Int { text.trimmingCharacters(in: .whitespacesAndNewlines).count }

    var body: some View {
        WTScreen(title: "Edit Post") {
            if let post {
                if let error { InlineMessage(text: error, kind: .error) }
                WTTextArea(title: "Post", text: $text, prompt: "Share your progress…", lines: 4...10,
                           footnote: "\(count) / \(SocialStore.maxPostLength)")
                Text("Visible to: \(post.audience.rawValue). To change who sees it, delete the post and share it again.")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)
            } else {
                EmptyStateView(systemImage: "text.bubble", title: "Post not found",
                               message: "You can only edit posts you wrote.")
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Changes", isEnabled: post != nil) { save() }
                LinkButton(title: "Cancel", action: leave)
            }
        }
        .overlay {
            if showDiscard {
                WTConfirmDialog(title: "Discard changes?", message: "Your edit hasn't been saved.",
                                confirmTitle: "Discard", cancelTitle: "Keep Editing",
                                onConfirm: { router.pop() },
                                onCancel: { showDiscard = false })
            }
        }
        .wtBackPill("Post", action: leave)
        .task { text = post?.text ?? "" }
    }

    /// Saves the new text, or shows why it was refused.
    private func save() {
        do {
            try social.updateOwnPost(postID, text: text)
            router.confirm("Post updated")
            router.pop()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func leave() {
        if let post, post.text != text { showDiscard = true } else { router.pop() }
    }
}
