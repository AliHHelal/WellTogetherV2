import SwiftUI

// Replies under one feedback message — Coach & Advisor Feedback (Sprint 4)
// OWNER: Sayed Hadi
// Used by the member (Feedback Details) and by the staff member who wrote the message (Sent Feedback).

/// The replies under a message, and the box for a new one.
struct FeedbackThread: View {
    let messageID: String
    let viewerIsMember: Bool
    let onSend: (String) throws -> Void

    @Environment(FeedbackStore.self) private var feedback
    @State private var text = ""
    @State private var error: String?

    var body: some View {
        let replies = feedback.replies(to: messageID)

        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Replies")
            if replies.isEmpty {
                Text(viewerIsMember ? "Ask a question or say how it went." : "No replies yet.").wtSecondaryText()
            }
            ForEach(replies) { reply in
                WTCard(padding: 12, tint: reply.isFromMember ? nil : WTColor.violet.opacity(0.08)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(reply.isFromMember == viewerIsMember ? "You" : reply.senderName) · \(reply.date.relativeText)")
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textSecondary)
                        Text(reply.text)
                            .font(.body).foregroundStyle(WTColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            WTTextArea(title: "Your reply", text: $text, prompt: "Write a reply…", lines: 2...5,
                       footnote: "\(text.trimmingCharacters(in: .whitespacesAndNewlines).count) / \(FeedbackStore.maxReply)")
            if let error { Text(error).font(.footnote).foregroundStyle(WTColor.error) }
            SecondaryButton(title: "Send Reply", systemImage: "paperplane.fill") {
                do {
                    try onSend(text)
                    text = ""
                    error = nil
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
    }
}
