import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ BlockStore — people the member has blocked.                              │
// │ SHARED (Sprint 4). Sayed builds the Block / Unblock buttons.             │
// │ Hide a blocked person wherever people are listed: feeds, comments,       │
// │ friend search and requests, group members, challenge invites.            │
// │ The blocked person is never told.                                        │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the list of people the member has blocked.
@Observable
final class BlockStore {
    private(set) var blockedIDs: Set<String>

    /// Online: sends the change to the database (AccountCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "social.blocked"

    init() {
        blockedIDs = Persistence.load(Set<String>.self, key: Self.key) ?? []
    }

    func isBlocked(_ memberID: String) -> Bool { blockedIDs.contains(memberID) }

    /// Also remove the friendship: `social.removeFriend(memberID)`.
    func block(_ memberID: String) {
        guard memberID != SocialStore.meID else { return }
        blockedIDs.insert(memberID)
        persist()
    }

    /// Shows this person's content again.
    func unblock(_ memberID: String) {
        blockedIDs.remove(memberID)
        persist()
    }

    /// Saves on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(blockedIDs, key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: Set<String>) { blockedIDs = remote }
}
