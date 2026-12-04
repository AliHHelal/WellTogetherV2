import SwiftUI

/// Round avatar with the person's initials on a tinted circle (Search Users, Friend Requests).
struct PersonAvatar: View {
    let member: Member
    var size: CGFloat = 44

    var body: some View {
        let tint = PersonTint.color(for: member.id)
        let initials = member.displayName.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined()
        Text(initials.uppercased())
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.2), in: Circle())
            .accessibilityHidden(true)
    }
}

/// Tappable identity row that opens the person's PUBLIC profile before the member responds.
struct PersonIdentityRow: View {
    let member: Member
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                PersonAvatar(member: member)
                VStack(alignment: .leading, spacing: 0) {
                    Text(member.displayName).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    Text(member.bio).font(.footnote).foregroundStyle(WTColor.textSecondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens their public profile")
    }
}
