import SwiftUI

// Blocked Members — Community & Social Feed (Sprint 4)
// OWNER: Sayed Hadi

/// The screen with the people I blocked.
struct BlockedMembersView: View {
    @Environment(BlockStore.self) private var blocks
    @Environment(SocialStore.self) private var social

    private var blocked: [Member] {
        social.directory.filter { blocks.isBlocked($0.id) }.sorted { $0.displayName < $1.displayName }
    }

    var body: some View {
        WTScreen(title: "Blocked Members", subtitle: "They are not told that you blocked them.") {
            if blocked.isEmpty {
                EmptyStateView(systemImage: "hand.raised", title: "No one is blocked",
                               message: "To block someone, open their profile.")
            } else {
                ForEach(blocked) { member in
                    WTCard(padding: 12) {
                        HStack(spacing: 12) {
                            PersonAvatar(member: member)
                            Text(member.displayName).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            Spacer(minLength: 8)
                            RowActionButton(title: "Unblock") { blocks.unblock(member.id) }
                                .fixedSize()
                                .accessibilityLabel("Unblock \(member.displayName)")
                        }
                    }
                }
                Text("Unblocking doesn't make you friends again. You can send a new request.")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)
            }
        }
        .wtBackPill("Friends")
    }
}
