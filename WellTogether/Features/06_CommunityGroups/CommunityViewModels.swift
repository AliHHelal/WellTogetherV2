import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Community Groups.  OWNER: Sayed Hadi (Feature 6)         │
// │                                                                          │
// │ View = layout only · ViewModel = form state, filtering, validation,      │
// │ "build the thing to save" · CommunityStore = the data and its rules.     │
// │ The store is passed into each method, so a view model has no globals.    │
// └──────────────────────────────────────────────────────────────────────────┘

/// Whether anyone can join or the host must approve.
enum GroupPrivacy: String, CaseIterable, Identifiable, Hashable {
    case publicGroup = "Public"
    case privateGroup = "Private"

    var id: String { rawValue }

    /// The explanation shown under each choice.
    var explanation: String {
        switch self {
        case .publicGroup: return "Anyone can read about the group and join straight away."
        case .privateGroup: return "People send a request and the host approves it. The discussion stays hidden until then."
        }
    }
}

/// The group's privacy and member count, ready to show on screen.
extension CommunityGroup {
    var privacyLabel: String { isPrivate ? "Private" : "Public" }
    var privacySymbol: String { isPrivate ? "lock.fill" : "globe" }
    var memberCountText: String { "\(memberIDs.count) member\(memberIDs.count == 1 ? "" : "s")" }
}

// MARK: - Discovery

/// The search and the category filter in the list of groups.
@MainActor
@Observable
final class CommunityDiscoveryViewModel {
    static let allCategories = "All"

    var search = ""
    var category = CommunityDiscoveryViewModel.allCategories

    /// Search matches the name or the description; the category filter narrows it further.
    func filtered(_ groups: [CommunityGroup]) -> [CommunityGroup] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return groups.filter { group in
            let matchesCategory = category == Self.allCategories || group.category == category
            let matchesSearch = query.isEmpty
                || group.name.lowercased().contains(query)
                || group.about.lowercased().contains(query)
            return matchesCategory && matchesSearch
        }
    }
}

// MARK: - Group details (join / request)

/// Joining a group, or asking to join a private one.
@MainActor
@Observable
final class GroupDetailsViewModel {

    /// Joins a public group or sends a request to a private one, then tells the badge system and the member.
    @discardableResult
    func join(_ group: CommunityGroup, into community: CommunityStore,
              notifications: NotificationStore, env: AppEnvironment) -> JoinResult? {
        let result = community.join(group.id)
        if result == .joined {
            notifications.add(AppNotification(kind: .groupActivity,
                                              title: "You joined \(group.name)",
                                              body: "Say hello in the group feed.",
                                              targetID: group.id))
            env.refreshBadges()   // "Community Starter"
        }
        return result
    }

    /// Demo only: the host approves the request.
    func simulateApproval(of group: CommunityGroup, into community: CommunityStore,
                          notifications: NotificationStore, env: AppEnvironment) {
        community.approveMyRequest(group.id)
        notifications.add(AppNotification(kind: .groupActivity,
                                          title: "Request approved",
                                          body: "The host of \(group.name) approved your request.",
                                          targetID: group.id))
        env.refreshBadges()
    }
}

// MARK: - Create group

/// The form for creating or editing a group.
@MainActor
@Observable
final class CreateGroupViewModel {
    var name = ""
    var about = ""
    private(set) var category = CommunityStore.defaultCategories[0]
    var privacy: GroupPrivacy = .publicGroup
    var guidelines = ""
    var photoURL: URL?
    var isUploadingPhoto = false
    private(set) var showErrors = false
    /// Set when an existing group is being edited.
    private(set) var editingID: String?

    /// Fills the form from an existing group (once).
    func load(_ group: CommunityGroup) {
        guard editingID == nil else { return }
        editingID = group.id
        name = group.name
        about = group.about
        category = group.category
        privacy = group.isPrivate ? .privateGroup : .publicGroup
        guidelines = group.guidelines
        photoURL = group.imageURL
    }

    static let nameRange = 3...40
    static let maxAbout = 300
    static let maxGuidelines = 500

    func setCategory(_ new: String) { category = new }

    // MARK: Validation (the store is passed in so a duplicate name can be detected)

    /// The message under the name field.
    func nameError(community: CommunityStore) -> String? {
        guard showErrors else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Give your group a name." }
        if !Self.nameRange.contains(trimmed.count) { return "Use \(Self.nameRange.lowerBound) to \(Self.nameRange.upperBound) characters." }
        if community.isNameTaken(trimmed, excluding: editingID) { return "A group with this name already exists. Choose another." }
        return nil
    }

    /// The message under the description.
    var aboutError: String? {
        guard showErrors else { return nil }
        let trimmed = about.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count < 10 { return "Describe the group in at least 10 characters." }
        if trimmed.count > Self.maxAbout { return "Keep the description under \(Self.maxAbout) characters." }
        return nil
    }

    /// The message under the guidelines.
    var guidelinesError: String? {
        guard showErrors else { return nil }
        let trimmed = guidelines.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Add at least one rule so members know what to expect." }
        if trimmed.count > Self.maxGuidelines { return "Keep the guidelines under \(Self.maxGuidelines) characters." }
        return nil
    }

    /// True when the group can be saved.
    func isValid(community: CommunityStore) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedAbout = about.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedRules = guidelines.trimmingCharacters(in: .whitespacesAndNewlines)
        return Self.nameRange.contains(trimmedName.count)
            && !community.isNameTaken(trimmedName, excluding: editingID)
            && (10...Self.maxAbout).contains(trimmedAbout.count)
            && !trimmedRules.isEmpty && trimmedRules.count <= Self.maxGuidelines
    }

    /// Validates and saves. The creator becomes the host. Returns the saved group, or nil if the form has errors.
    func save(into community: CommunityStore) -> CommunityGroup? {
        showErrors = true
        guard !isUploadingPhoto, isValid(community: community) else { return nil }
        if let editingID {
            return community.updateGroup(
                id: editingID,
                name: name.trimmingCharacters(in: .whitespaces),
                category: category,
                about: about.trimmingCharacters(in: .whitespacesAndNewlines),
                guidelines: guidelines.trimmingCharacters(in: .whitespacesAndNewlines),
                isPrivate: privacy == .privateGroup,
                imageURL: photoURL)
        }
        return community.createGroup(
            name: name.trimmingCharacters(in: .whitespaces),
            category: category,
            about: about.trimmingCharacters(in: .whitespacesAndNewlines),
            guidelines: guidelines.trimmingCharacters(in: .whitespacesAndNewlines),
            isPrivate: privacy == .privateGroup,
                imageURL: photoURL)
    }
}

// MARK: - Members

/// One person in the member list.
struct GroupMemberRow: Identifiable, Hashable {
    let id: String
    let name: String
    let bio: String
    let isHost: Bool
    let isMe: Bool

    var roleLabel: String { isHost ? "Host" : "Member" }
}

/// The member list, with the host first.
@MainActor
@Observable
final class GroupMembersViewModel {
    var search = ""

    /// Names come from SocialStore.directory; the signed-in member uses their own profile name.
    /// The host is listed first, then everyone else A–Z.
    func rows(for group: CommunityGroup, social: SocialStore, myName: String) -> [GroupMemberRow] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        let all = group.memberIDs.map { id -> GroupMemberRow in
            let isMe = id == CommunityStore.meID
            let member = social.member(id: id)
            return GroupMemberRow(id: id,
                                  name: isMe ? myName : (member?.displayName ?? "Member"),
                                  bio: isMe ? "" : (member?.bio ?? ""),
                                  isHost: id == group.hostID,
                                  isMe: isMe)
        }
        return all
            .filter { query.isEmpty || $0.name.lowercased().contains(query) }
            .sorted { lhs, rhs in
                if lhs.isHost != rhs.isHost { return lhs.isHost }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }
}
