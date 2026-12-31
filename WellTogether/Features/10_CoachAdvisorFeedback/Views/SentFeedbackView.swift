import SwiftUI

// Sent Feedback — Coach & Advisor Feedback (Sprint 4)
// OWNER: Sayed Hadi
// The staff member's own message with the member's replies. Another role's messages are never shown.

/// The screen where staff read a message they sent and its replies.
struct SentFeedbackView: View {
    let feedbackID: String
    let context: StaffContext

    @Environment(FeedbackStore.self) private var feedback
    @Environment(NotificationStore.self) private var notifications
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile

    /// The message, but only if this role sent it to a member it looks after.
    private var message: FeedbackMessage? {
        guard let message = feedback.message(id: feedbackID), message.senderRole == context.role,
              StaffRoster.isAssigned(message.memberID, to: context) else { return nil }
        return message
    }

    var body: some View {
        WTScreen(title: "Sent Feedback") {
            if let message {
                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        StatusPill(text: message.category, tint: WTColor.violet)
                        Text(message.subject).wtHeading().fixedSize(horizontal: false, vertical: true)
                        Text("To \(StaffRoster.name(of: message.memberID, meName: profile.profile.displayName, social: social)) · \(message.date.relativeText) · \(message.isRead ? "Read" : "Not read yet")")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                        Text(message.body)
                            .font(.body).foregroundStyle(WTColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                FeedbackThread(messageID: message.id, viewerIsMember: false) { text in
                    try feedback.replyAsStaff(text, to: message.id, role: context.role, name: message.senderName,
                                              notifications: notifications)
                }
            } else {
                EmptyStateView(systemImage: "tray", title: "Message not found", message: "You can only open feedback you sent.")
            }
        }
        .wtBackPill("Member Progress")
        .onAppear {
            if let message { feedback.markRepliesRead(in: message.id, openedByMember: false) }
        }
        .staffOnly(context)
    }
}
