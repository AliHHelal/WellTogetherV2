import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ CommunityStore — community groups.                                       │
// │ OWNER: Hussain Ibrahim (Feature 6).                                      │
// │ Foundation written by Ali because the "Community Starter" and            │
// │ "Community Voice" badges count joined groups / group posts.              │
// │                                                                          │
// │ NOTE: a group host gets NO platform-wide moderation powers.              │
// │                                                                          │
// │ Public groups: joining is immediate. Private groups: the member sends a  │
// │ request and the feed stays locked until the host approves it.            │
// │ Saved to UserDefaults (demo mode); Firebase can sit behind the same API. │
// └──────────────────────────────────────────────────────────────────────────┘

struct CommunityGroup: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var category: String
    var about: String
    var guidelines: String
    var isPrivate: Bool
    var hostID: String
    var memberIDs: [String]
}

/// Where the signed-in member stands with a group.
enum GroupMembership: Hashable {
    case none          // not joined
    case pending       // asked to join a private group, waiting for the host
    case member
    case host
}

enum JoinResult: Hashable {
    case joined
    case requested
}

@Observable
final class CommunityStore {
    static let meID = "me"
    static let defaultCategories = ["Strength", "Running", "Wellbeing", "Cycling", "Nutrition", "Yoga", "Swimming", "Football"]

    private(set) var groups: [CommunityGroup]
    /// Groups the signed-in member has joined (private groups only after approval).
    private(set) var joinedGroupIDs: Set<String> = []
    /// Private groups the member asked to join and that the host has not approved yet.
    private(set) var pendingGroupIDs: Set<String> = []
    /// Posts the signed-in member has published in groups. Increase it when a group post is published.
    /// `syncMyPostCount(from:)` keeps it equal to the real number of posts.
    var myPostCount: Int = 0
    /// Discussion posts that belong to the groups (demo content). Posts written with Create Post (Feature 7)
    /// live in SocialStore with a `groupID`; `feed(for:socialPosts:)` merges both.
    private(set) var groupPosts: [Post]
    /// Posts the member liked in a group feed.
    private(set) var likedPostIDs: Set<String> = []

    private static let key = "community.v1"

    private struct Snapshot: Codable {
        var groups: [CommunityGroup]
        var joined: Set<String>
        var pending: Set<String>
        var myPostCount: Int
        var groupPosts: [Post]
        var liked: Set<String>
    }

    init() {
        if let saved = Persistence.load(Snapshot.self, key: Self.key) {
            groups = saved.groups
            joinedGroupIDs = saved.joined
            pendingGroupIDs = saved.pending
            myPostCount = saved.myPostCount
            groupPosts = saved.groupPosts
            likedPostIDs = saved.liked
        } else {
            groups = CommunitySeed.groups
            groupPosts = CommunitySeed.posts()
            persist()
        }
    }

    // MARK: Lookups

    func group(id: String) -> CommunityGroup? { groups.first { $0.id == id } }

    /// Every category in use plus the default list, for the filter row and the Create Group picker.
    var categories: [String] {
        var all = Self.defaultCategories
        for group in groups where !all.contains(group.category) { all.append(group.category) }
        return all
    }

    func membership(of id: String) -> GroupMembership {
        guard let group = group(id: id) else { return .none }
        if group.hostID == Self.meID && joinedGroupIDs.contains(id) { return .host }
        if joinedGroupIDs.contains(id) { return .member }
        if pendingGroupIDs.contains(id) { return .pending }
        return .none
    }

    func isMember(_ id: String) -> Bool { joinedGroupIDs.contains(id) }

    func memberCount(of id: String) -> Int { group(id: id)?.memberIDs.count ?? 0 }

    func isNameTaken(_ name: String) -> Bool {
        let wanted = name.trimmingCharacters(in: .whitespaces).lowercased()
        return groups.contains { $0.name.lowercased() == wanted }
    }

    // MARK: Join / leave

    /// Public group → joins now. Private group → sends a request; the feed stays locked until approved.
    @discardableResult
    func join(_ id: String) -> JoinResult? {
        guard let group = group(id: id), !joinedGroupIDs.contains(id) else { return nil }
        if group.isPrivate {
            pendingGroupIDs.insert(id)
            persist()
            return .requested
        }
        addMember(to: id)
        return .joined
    }

    func cancelRequest(_ id: String) {
        pendingGroupIDs.remove(id)
        persist()
    }

    /// Demo only: stands in for the host approving the member's request.
    func approveMyRequest(_ id: String) {
        guard pendingGroupIDs.contains(id) else { return }
        pendingGroupIDs.remove(id)
        addMember(to: id)
    }

    /// The host cannot leave their own group; everyone else can.
    func leave(_ id: String) {
        guard membership(of: id) == .member, let index = groups.firstIndex(where: { $0.id == id }) else { return }
        joinedGroupIDs.remove(id)
        groups[index].memberIDs.removeAll { $0 == Self.meID }
        persist()
    }

    private func addMember(to id: String) {
        joinedGroupIDs.insert(id)
        if let index = groups.firstIndex(where: { $0.id == id }), !groups[index].memberIDs.contains(Self.meID) {
            groups[index].memberIDs.append(Self.meID)
        }
        persist()
    }

    // MARK: Create

    /// Saves a new group with the signed-in member as host and first member.
    @discardableResult
    func createGroup(name: String, category: String, about: String, guidelines: String, isPrivate: Bool) -> CommunityGroup {
        let group = CommunityGroup(
            id: "grp-" + UUID().uuidString.prefix(8).lowercased(),
            name: name, category: category, about: about, guidelines: guidelines,
            isPrivate: isPrivate, hostID: Self.meID, memberIDs: [Self.meID])
        groups.append(group)
        joinedGroupIDs.insert(group.id)
        persist()
        return group
    }

    // MARK: Posts

    /// Discussion for one group, newest first. `socialPosts` are the posts from SocialStore; a post that exists
    /// in both lists is shown once.
    func feed(for groupID: String, socialPosts: [Post]) -> [Post] {
        var seen = Set<String>()
        var result: [Post] = []
        for post in socialPosts + groupPosts where post.groupID == groupID && !seen.contains(post.id) {
            seen.insert(post.id)
            result.append(post)
        }
        return result.sorted { $0.date > $1.date }
    }

    /// Call this when a group post is published (Create Post, Feature 7).
    func recordGroupPost() {
        myPostCount += 1
        persist()
    }

    /// Makes `myPostCount` equal to the posts the member really wrote in groups.
    func syncMyPostCount(from socialPosts: [Post]) {
        let mine = (socialPosts + groupPosts).filter { $0.authorID == Self.meID && $0.groupID != nil }
        let unique = Set(mine.map(\.id)).count
        guard unique != myPostCount else { return }
        myPostCount = unique
        persist()
    }

    func isLiked(_ post: Post) -> Bool { post.likedByMe || likedPostIDs.contains(post.id) }

    func likeCount(_ post: Post) -> Int {
        post.likeCount + (likedPostIDs.contains(post.id) && !post.likedByMe ? 1 : 0)
    }

    func toggleLike(_ post: Post) {
        if likedPostIDs.contains(post.id) { likedPostIDs.remove(post.id) } else { likedPostIDs.insert(post.id) }
        persist()
    }

    // MARK: Saving

    private func persist() {
        Persistence.save(Snapshot(groups: groups, joined: joinedGroupIDs, pending: pendingGroupIDs,
                                  myPostCount: myPostCount, groupPosts: groupPosts, liked: likedPostIDs),
                         key: Self.key)
    }
}

// MARK: - Seed data

enum CommunitySeed {
    static let groups: [CommunityGroup] = [
        CommunityGroup(id: "grp-1", name: "Beginner Lifters", category: "Strength",
                       about: "A friendly place for people new to strength training.",
                       guidelines: "Be kind. No body-shaming. Ask questions freely.",
                       isPrivate: false, hostID: "u-sara", memberIDs: ["u-sara", "u-omar", "u-noor", "u-yousif"]),
        CommunityGroup(id: "grp-2", name: "Morning Runners", category: "Running",
                       about: "Early-bird runs and weekly meet-ups around Manama.",
                       guidelines: "Share routes safely and respect everyone's pace.",
                       isPrivate: false, hostID: "u-omar", memberIDs: ["u-omar", "u-khalil", "u-layla"]),
        CommunityGroup(id: "grp-3", name: "Mindful Movers", category: "Wellbeing",
                       about: "Yoga, stretching and stress-friendly routines.",
                       guidelines: "Keep it supportive. No medical advice.",
                       isPrivate: true, hostID: "u-mariam", memberIDs: ["u-mariam", "u-layla", "u-sara"]),
        CommunityGroup(id: "grp-4", name: "Weekend Cyclists", category: "Cycling",
                       about: "Saturday rides at an easy pace, with a coffee stop at the end.",
                       guidelines: "Wear a helmet. Follow traffic rules. Nobody gets left behind.",
                       isPrivate: false, hostID: "u-khalil", memberIDs: ["u-khalil", "u-hamad", "u-omar"]),
        CommunityGroup(id: "grp-5", name: "Healthy Plate Club", category: "Nutrition",
                       about: "Simple meal ideas and recipes. Swap what works for you.",
                       guidelines: "Share ideas, not rules. No diet pressure and no medical claims.",
                       isPrivate: true, hostID: "u-noor", memberIDs: ["u-noor", "u-mariam"]),
    ]

    static func posts() -> [Post] {
        let now = Date()
        return [
            Post(id: "gp-1", authorID: "u-sara", text: "Welcome everyone! Share your first-week wins here. Small ones count too.",
                 date: now.daysAgo(3), audience: .group, groupID: "grp-1", likeCount: 8,
                 comments: [PostComment(id: "gpc-1", authorID: "u-omar", text: "Glad to be here!", date: now.daysAgo(3))]),
            Post(id: "gp-2", authorID: "u-yousif", text: "Is it normal for my first goblet squat to feel this awkward? Any tips on form?",
                 date: now.daysAgo(1), audience: .group, groupID: "grp-1", likeCount: 3,
                 comments: [PostComment(id: "gpc-2", authorID: "u-sara", text: "Yes! Try a lighter weight and slow down.", date: now.daysAgo(1)),
                            PostComment(id: "gpc-3", authorID: "u-noor", text: "Filming yourself helps a lot.", date: now.daysAgo(0))]),
            Post(id: "gp-3", authorID: "u-omar", text: "Thursday 6 am run along the Budaiya road. All paces welcome.",
                 date: now.daysAgo(2), audience: .group, groupID: "grp-2", likeCount: 6),
            Post(id: "gp-4", authorID: "u-khalil", text: "Found a quiet route along the coast that avoids the busy roundabouts.",
                 date: now.daysAgo(0), audience: .group, groupID: "grp-2", likeCount: 2),
            Post(id: "gp-5", authorID: "u-mariam", text: "Ten-minute stretch routine for tired shoulders. Go gently and stop if anything hurts.",
                 date: now.daysAgo(1), audience: .group, groupID: "grp-3", likeCount: 5),
            Post(id: "gp-7", authorID: "u-yousif", text: "This tea fixes anxiety in a week, so you can stop everything else you are taking.",
                 date: now.daysAgo(1), audience: .group, groupID: "grp-1", likeCount: 1),
            Post(id: "gp-8", authorID: "u-hamad", text: "You call that a workout? Quit embarrassing yourself and leave this group.",
                 date: now.daysAgo(0), audience: .group, groupID: "grp-4", likeCount: 0),
            Post(id: "gp-6", authorID: "u-hamad", text: "Sunday ride is on. Meeting at 7 am by the marina.",
                 date: now.daysAgo(0), audience: .group, groupID: "grp-4", likeCount: 4),
        ]
    }
}
