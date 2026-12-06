import SwiftUI

// Small reusable pieces for the Friend Challenges screens (Feature 5 · Hussain).

/// Round rank number. Not colour-only: the number is always printed.
struct RankBadge: View {
    let rank: Int
    var isHighlighted: Bool = false

    var body: some View {
        Text("\(rank)")
            .font(.system(.headline, weight: .black))
            .fontWidth(.condensed)
            .foregroundStyle(rank == 1 ? WTColor.onAccent : WTColor.textPrimary)
            .frame(width: 36, height: 36)
            .background(rank == 1 ? WTColor.lime : WTColor.surface2, in: Circle())
            .overlay(Circle().strokeBorder(isHighlighted ? WTColor.orange : WTColor.border, lineWidth: isHighlighted ? 2 : 1))
            .accessibilityLabel("Rank \(rank)")
    }
}

/// Avatar + name for a participant. "You" is shown for the signed-in member.
struct ChallengePersonAvatar: View {
    let memberID: String
    let name: String

    var body: some View {
        if memberID == ChallengeStore.meID {
            AvatarView(name: "You", size: 36)
        } else {
            let tint = PersonTint.color(for: memberID)
            let initials = name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined().uppercased()
            Text(initials.isEmpty ? "?" : initials)
                .font(.system(size: 36 * 0.36, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.2), in: Circle())
                .accessibilityHidden(true)
        }
    }
}

/// One participant in a list: rank (optional) · avatar · name · total.
struct ParticipantRow: View {
    let entry: RankedEntry
    let challenge: Challenge
    let name: String
    var showRank: Bool = true
    var showTargetMet: Bool = false
    var onTap: (() -> Void)? = nil

    private var isMe: Bool { entry.memberID == ChallengeStore.meID }

    var body: some View {
        let content = HStack(spacing: 12) {
            if showRank { RankBadge(rank: entry.rank, isHighlighted: isMe) }
            ChallengePersonAvatar(memberID: entry.memberID, name: name)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    if isMe { StatusPill(text: "You", tint: WTColor.orangeText) }
                }
                if showTargetMet {
                    Text(entry.total >= challenge.targetPerParticipant ? "Target reached" : "Target not reached")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                }
            }
            Spacer(minLength: 8)
            Text(challenge.amountText(entry.total))
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(WTColor.textPrimary)
                .multilineTextAlignment(.trailing)
            if showTargetMet {
                Image(systemName: entry.total >= challenge.targetPerParticipant ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(entry.total >= challenge.targetPerParticipant ? WTColor.success : WTColor.textMuted)
                    .accessibilityHidden(true)
            }
            if onTap != nil {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())

        if let onTap {
            Button(action: onTap) { content }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens their profile")
        } else {
            content.accessibilityElement(children: .combine)
        }
    }
}

/// Invited-but-not-accepted person. Never ranked.
struct PendingInviteeRow: View {
    let memberID: String
    let name: String
    /// "Invited" (waiting to accept) or "Joined" (already accepted).
    var label: String = "Invited"

    var body: some View {
        HStack(spacing: 12) {
            ChallengePersonAvatar(memberID: memberID, name: name)
            Text(name).font(.body).foregroundStyle(WTColor.textSecondary)
            Spacer(minLength: 8)
            StatusPill(text: label, tint: label == "Joined" ? WTColor.limeText : WTColor.textSecondary)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label == "Joined" ? "\(name), joined" : "\(name), invited, waiting to accept")
    }
}

/// The status pill used on dashboard cards and headers.
struct ChallengeStatusPill: View {
    let status: Challenge.Status

    var body: some View {
        switch status {
        case .active: StatusPill(text: "Active", tint: WTColor.limeText)
        case .invited: StatusPill(text: "Invited", tint: WTColor.orangeText)
        case .completed: StatusPill(text: "Completed", tint: WTColor.textSecondary)
        }
    }
}
