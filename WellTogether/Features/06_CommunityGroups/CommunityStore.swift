import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ CommunityStore — community groups.                                       │
// │ OWNER: Sayed Hadi (Feature 6).                                           │
// │ Foundation written by Ali because the "Community Starter" and            │
// │ "Community Voice" badges count joined groups / group posts.              │
// │                                                                          │
// │ NOTE: a group host gets NO platform-wide moderation powers.              │
// │                                                                          │
// │ Public groups: joining is immediate. Private groups: the member sends a  │
// │ request and the feed stays locked until the host approves it.            │
// │ Demo mode saves to UserDefaults. Online, every change is reported        │
// │ through `onCloud` and CommunityCloudSync shows what the database has.    │
// └──────────────────────────────────────────────────────────────────────────┘

/// One group with its rules and members.
struct CommunityGroup: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var category: String
    var about: String
    var guidelines: String
    var isPrivate: Bool
    var hostID: String
    var memberIDs: [String]
    /// The group's picture (Cloudinary). Optional so older data still loads.
    var imageURL: URL? = nil
    /// Posts its host removed. The author keeps the post; the group no longer shows it.
    var removedPostIDs: [String]? = nil
}

/// Someone asking to join a private group. Only the group's host sees and answers it.
struct GroupJoinRequest: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var groupID: String
    var memberID: String
    var date: Date = Date()
}

/// Where the signed-in member stands with a group.
enum GroupMembership: Hashable {
    case none          // not joined
    case pending       // asked to join a private group, waiting for the host
    case member
    case host
}

/// The result of asking to join.
enum JoinResult: Hashable {
    case joined
    case requested
}

/// What the signed-in member did. CommunityCloudSync turns it into database writes.
enum GroupChange {
    case created(CommunityGroup), updated(CommunityGroup), deleted(CommunityGroup)
    case joined(CommunityGroup), left(CommunityGroup)
    case requested(CommunityGroup), cancelledRequest(groupID: String)
    case answered(GroupJoinRequest, approved: Bool, CommunityGroup)
    case removedMember(String, CommunityGroup), removedPost(String, CommunityGroup)
}

/// Keeps the groups, my memberships and the posts in groups.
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

    /// Requests waiting for the signed-in member's answer (groups they host).
    private(set) var joinRequests: [GroupJoinRequest] = []
    /// Posts a host removed from their own group. The author keeps the post; the group no longer shows it.
    private(set) var hostRemovedPostIDs: Set<String> = []

    /// Online only. nil in demo mode.
    @ObservationIgnored var onCloud: ((GroupChange) -> Void)?

    private static let key = "community.v1"

    /// What is saved on the device.
    private struct Snapshot: Codable {
        var groups: [CommunityGroup]
        var joined: Set<String>
        var pending: Set<String>
        var myPostCount: Int
        var groupPosts: [Post]
        var liked: Set<String>
        // Optional so data saved before Sprint 4 still loads.
        var joinRequests: [GroupJoinRequest]?
        var hostRemoved: Set<String>?
    }

    /// Loads the saved groups. Demo mode starts with sample ones.
    init() {
        if let saved = Persistence.load(Snapshot.self, key: Self.key) {
            groups = saved.groups
            joinedGroupIDs = saved.joined
            pendingGroupIDs = saved.pending
            myPostCount = saved.myPostCount
            groupPosts = saved.groupPosts
            likedPostIDs = saved.liked
            joinRequests = saved.joinRequests ?? []
            hostRemovedPostIDs = saved.hostRemoved ?? []
        } else if !Persistence.usesDemoData {
            groups = []
            groupPosts = []
        } else {
            groups = CommunitySeed.groups
            groupPosts = CommunitySeed.posts()
            persist()
        }
    }

    // MARK: Showing what the database has (never sent back)

    /// Takes the groups from the cloud and works out which ones I am in.
    func apply(groups remote: [CommunityGroup]) {
        groups = remote.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        joinedGroupIDs = Set(remote.filter { $0.memberIDs.contains(Self.meID) }.map(\.id))
        hostRemovedPostIDs = Set(remote.flatMap { $0.removedPostIDs ?? [] })
    }

    func apply(myRequests: Set<String>) { pendingGroupIDs = myRequests }
    func apply(joinRequests remote: [GroupJoinRequest]) { joinRequests = remote }

    // MARK: Lookups

    func group(id: String) -> CommunityGroup? { groups.first { $0.id == id } }

    /// Every category in use plus the default list, for the filter row and the Create Group picker.
    var categories: [String] {
        var all = Self.defaultCategories
        for group in groups where !all.contains(group.category) { all.append(group.category) }
        return all
    }

    /// My place in this group: host, member, waiting, or none.
    func membership(of id: String) -> GroupMembership {
        guard let group = group(id: id) else { return .none }
        if group.hostID == Self.meID && joinedGroupIDs.contains(id) { return .host }
        if joinedGroupIDs.contains(id) { return .member }
        if pendingGroupIDs.contains(id) { return .pending }
        return .none
    }

    func isMember(_ id: String) -> Bool { joinedGroupIDs.contains(id) }

    func memberCount(of id: String) -> Int { group(id: id)?.memberIDs.count ?? 0 }

    /// True when another group already has this name.
    func isNameTaken(_ name: String, excluding groupID: String? = nil) -> Bool {
        let wanted = name.trimmingCharacters(in: .whitespaces).lowercased()
        return groups.contains { $0.id != groupID && $0.name.lowercased() == wanted }
    }

    // MARK: Join / leave

    /// Public group → joins now. Private group → sends a request; the feed stays locked until approved.
    @discardableResult
    func join(_ id: String) -> JoinResult? {
        guard let group = group(id: id), !joinedGroupIDs.contains(id) else { return nil }
        if group.isPrivate {
            pendingGroupIDs.insert(id)
            persist()
            onCloud?(.requested(group))
            return .requested
        }
        addMember(to: id)
        onCloud?(.joined(group))
        return .joined
    }

    /// Takes back my request to join.
    func cancelRequest(_ id: String) {
        pendingGroupIDs.remove(id)
        persist()
        onCloud?(.cancelledRequest(groupID: id))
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
        onCloud?(.left(groups[index]))
    }

    /// Adds me to the group's members.
    private func addMember(to id: String) {
        joinedGroupIDs.insert(id)
        if let index = groups.firstIndex(where: { $0.id == id }), !groups[index].memberIDs.contains(Self.meID) {
            groups[index].memberIDs.append(Self.meID)
        }
        persist()
    }

    // MARK: Hosting (every rule checks that the signed-in member is this group's host)

    private func isHost(_ groupID: String) -> Bool { membership(of: groupID) == .host }

    /// People waiting to join. Only the host can see them.
    func joinRequests(for groupID: String) -> [GroupJoinRequest] {
        guard isHost(groupID) else { return [] }
        return joinRequests.filter { $0.groupID == groupID }.sorted { $0.date < $1.date }
    }

    /// Someone asks to join a private group I host. One open request per person.
    @discardableResult
    func receiveJoinRequest(from memberID: String, to groupID: String) -> Bool {
        guard let group = group(id: groupID), group.isPrivate, isHost(groupID), !group.memberIDs.contains(memberID),
              !joinRequests.contains(where: { $0.groupID == groupID && $0.memberID == memberID }) else { return false }
        joinRequests.append(GroupJoinRequest(groupID: groupID, memberID: memberID))
        persist()
        return true
    }

    /// The host approves or declines a request.
    func answer(_ request: GroupJoinRequest, approve: Bool) {
        guard isHost(request.groupID), joinRequests.contains(where: { $0.id == request.id }),
              let index = groups.firstIndex(where: { $0.id == request.groupID }) else { return }
        joinRequests.removeAll { $0.id == request.id }
        if approve && !groups[index].memberIDs.contains(request.memberID) {
            groups[index].memberIDs.append(request.memberID)
        }
        persist()
        onCloud?(.answered(request, approved: approve, groups[index]))
    }

    /// The host removes a member.
    func removeMember(_ memberID: String, from groupID: String) {
        guard isHost(groupID), memberID != Self.meID, let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].memberIDs.removeAll { $0 == memberID }
        persist()
        onCloud?(.removedMember(memberID, groups[index]))
    }

    /// The host hides a post from the group.
    func removePost(_ postID: String, from groupID: String) {
        guard isHost(groupID), let group = group(id: groupID) else { return }
        hostRemovedPostIDs.insert(postID)
        persist()
        onCloud?(.removedPost(postID, group))
    }

    func updateGroup(id: String, name: String, category: String, about: String, guidelines: String, isPrivate: Bool,
                     imageURL: URL? = nil) -> CommunityGroup? {
        guard isHost(id), let index = groups.firstIndex(where: { $0.id == id }) else { return nil }
        groups[index].name = name
        groups[index].category = category
        groups[index].about = about
        groups[index].guidelines = guidelines
        groups[index].isPrivate = isPrivate
        groups[index].imageURL = imageURL
        persist()
        onCloud?(.updated(groups[index]))
        return groups[index]
    }

    /// Deletes the group and its discussion. Also call `social.deletePosts(inGroup:)`.
    func deleteGroup(_ id: String) {
        guard isHost(id), let group = group(id: id) else { return }
        onCloud?(.deleted(group))   // first, while its requests and posts are still known
        groups.removeAll { $0.id == id }
        groupPosts.removeAll { $0.groupID == id }
        joinRequests.removeAll { $0.groupID == id }
        joinedGroupIDs.remove(id)
        persist()
    }

    // MARK: Create

    /// Saves a new group with the signed-in member as host and first member.
    @discardableResult
    func createGroup(name: String, category: String, about: String, guidelines: String, isPrivate: Bool,
                     imageURL: URL? = nil) -> CommunityGroup {
        let group = CommunityGroup(
            id: "grp-" + UUID().uuidString.prefix(8).lowercased(),
            name: name, category: category, about: about, guidelines: guidelines,
            isPrivate: isPrivate, hostID: Self.meID, memberIDs: [Self.meID], imageURL: imageURL)
        groups.append(group)
        joinedGroupIDs.insert(group.id)
        persist()
        onCloud?(.created(group))
        return group
    }

    // MARK: Posts

    /// Discussion for one group, newest first. `socialPosts` are the posts from SocialStore; a post that exists
    /// in both lists is shown once.
    func feed(for groupID: String, socialPosts: [Post]) -> [Post] {
        var seen = Set<String>()
        var result: [Post] = []
        for post in socialPosts + groupPosts where post.groupID == groupID && !seen.contains(post.id)
            && !hostRemovedPostIDs.contains(post.id) {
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

    /// Likes a post, or removes the like.
    func toggleLike(_ post: Post) {
        if likedPostIDs.contains(post.id) { likedPostIDs.remove(post.id) } else { likedPostIDs.insert(post.id) }
        persist()
    }

    // MARK: Saving

    /// Saves on the device.
    private func persist() {
        Persistence.save(Snapshot(groups: groups, joined: joinedGroupIDs, pending: pendingGroupIDs,
                                  myPostCount: myPostCount, groupPosts: groupPosts, liked: likedPostIDs,
                                  joinRequests: joinRequests, hostRemoved: hostRemovedPostIDs),
                         key: Self.key)
    }
}

// MARK: - Seed data

/// Sample groups and posts for demo mode.
enum CommunitySeed {
    /// Public-domain photos from github.com/yuhonas/free-exercise-db.
    private static func picture(_ name: String) -> URL? {
        URL(string: "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/\(name)/0.jpg")
    }

    static let groups: [CommunityGroup] = [
        CommunityGroup(id: "grp-1", name: "Beginner Lifters", category: "Strength",
                       about: "A friendly place for people new to strength training.",
                       guidelines: "Be kind. No body-shaming. Ask questions freely.",
                       isPrivate: false, hostID: "u-sara", memberIDs: ["u-sara", "u-omar", "u-noor", "u-yousif"],
                       imageURL: picture("Barbell_Bench_Press_-_Medium_Grip")),
        CommunityGroup(id: "grp-2", name: "Morning Runners", category: "Running",
                       about: "Early-bird runs and weekly meet-ups around Manama.",
                       guidelines: "Share routes safely and respect everyone's pace.",
                       isPrivate: false, hostID: "u-omar", memberIDs: ["u-omar", "u-khalil", "u-layla"]),
        CommunityGroup(id: "grp-3", name: "Mindful Movers", category: "Wellbeing",
                       about: "Yoga, stretching and stress-friendly routines.",
                       guidelines: "Keep it supportive. No medical advice.",
                       isPrivate: true, hostID: "u-mariam", memberIDs: ["u-mariam", "u-layla", "u-sara"],
                       imageURL: picture("Plank")),
        CommunityGroup(id: "grp-4", name: "Weekend Cyclists", category: "Cycling",
                       about: "Saturday rides at an easy pace, with a coffee stop at the end.",
                       guidelines: "Wear a helmet. Follow traffic rules. Nobody gets left behind.",
                       isPrivate: false, hostID: "u-khalil", memberIDs: ["u-khalil", "u-hamad", "u-omar"]),
        CommunityGroup(id: "grp-5", name: "Healthy Plate Club", category: "Nutrition",
                       about: "Simple meal ideas and recipes. Swap what works for you.",
                       guidelines: "Share ideas, not rules. No diet pressure and no medical claims.",
                       isPrivate: true, hostID: "u-noor", memberIDs: ["u-noor", "u-mariam"]),
    ]

    /// The sample group posts.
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
