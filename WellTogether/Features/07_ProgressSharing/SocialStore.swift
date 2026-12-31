import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ SocialStore — people directory, friends, friend requests, posts.         │
// │ OWNER: Sayed Hadi (Feature 7).                                           │
// │ Foundation written by Ali because Search Users + Friend Requests         │
// │ (Feature 12) and "Share Achievement" (Feature 8) already need it.        │
// │                                                                          │
// │ RULES                                                                    │
// │  • Demo mode saves with `Persistence` (key `wt.social.v1`). Online,      │
// │    every change is also reported through `onCloud` and                   │
// │    CommunityCloudSync puts back what the database has with `apply(...)`. │
// │  • Group posts (`audience == .group` or a `groupID`) NEVER appear in the │
// │    main feed. They only appear in that group's feed, which merges        │
// │    `posts` where `groupID` is set (CommunityStore.feed(for:socialPosts:))│
// │  • Public profiles expose public posts + public badges only — never      │
// │    workout logs, meal diaries or wellness check-ins.                     │
// │  • Posts an admin removed are filtered by the screens with               │
// │    `ModerationStore.isRemoved(_:)` (pass it as `isHidden`).              │
// └──────────────────────────────────────────────────────────────────────────┘

/// Another member's PUBLIC identity. Private logs are never part of this.
struct Member: Identifiable, Codable, Hashable {
    let id: String
    var displayName: String
    var bio: String
    var username: String? = nil
    var avatarURL: URL? = nil
    var avatarSymbol: String? = nil
    /// Badge ids this person shows publicly. nil = demo data (`SocialSeed.publicBadges`).
    var badges: [String]? = nil
    /// A private account is not suggested to others and can't be found by searching.
    var isPrivate = false
}

/// How two members are connected.
enum FriendStatus: Hashable {
    case none
    case friends
    case requestSent        // I sent one — pending
    case requestReceived    // they sent me one
}

/// One friend request, sent or received.
struct FriendRequest: Identifiable, Codable, Hashable {
    enum Direction: String, Codable, Hashable { case incoming, outgoing }

    var id: String = UUID().uuidString
    var memberID: String
    var direction: Direction
    var date: Date = Date()
}

/// Who can see a post.
enum PostAudience: String, Codable, CaseIterable, Identifiable, Hashable {
    case friends = "Friends"
    case group = "Group"
    case publicPost = "Public"

    var id: String { rawValue }
}

/// What the Create Post screen opens with. Other features fill it in to "share" something:
///   • Achievement Badges → `PostDraft(text: "...", attachedBadgeID: badge.id)`
///   • Progress Analytics → `PostDraft(text: "...", attachedWorkoutID: session.id)`
///   • Challenge Results  → `PostDraft(text: "...", challengeID: id)`
///   • Group Feed         → `PostDraft(audience: .group, groupID: group.id)` (audience locked to Group)
struct PostDraft: Hashable {
    var text: String = ""
    var audience: PostAudience = .friends
    var attachedWorkoutID: String? = nil
    var attachedBadgeID: String? = nil
    var groupID: String? = nil
    var challengeID: String? = nil
}

/// One comment under a post.
struct PostComment: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var authorID: String
    var text: String
    var date: Date = Date()
    /// Set when the author changed the comment. Optional so older saved comments still load.
    var editedAt: Date? = nil
}

/// The public numbers of a workout on a post (no notes, no private data).
/// Used for other members' posts; MY posts read the live session from WorkoutStore via `attachedWorkoutID`.
struct SharedWorkout: Codable, Hashable {
    var name: String
    var durationMinutes: Int
    var sets: Int
    var volumeKg: Double
}

/// One post with its likes and comments.
struct Post: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var authorID: String
    var text: String
    var date: Date = Date()
    var audience: PostAudience = .friends
    var attachedWorkoutID: String? = nil
    var attachedBadgeID: String? = nil
    var groupID: String? = nil
    var likedByMe: Bool = false
    var likeCount: Int = 0
    var comments: [PostComment] = []
    // Added by Feature 7. All optional so posts saved earlier (also by CommunityStore) still decode.
    var challengeID: String? = nil
    var sharedWorkout: SharedWorkout? = nil
    /// The attached photo (Cloudinary).
    var imageURL: URL? = nil
    /// Set when the author changed the text (Sprint 4).
    var editedAt: Date? = nil

    /// Group posts live in their group's feed only.
    var isGroupPost: Bool { audience == .group || groupID != nil }
}

/// Every way a post or comment can be refused.
enum SocialError: Error, Equatable, LocalizedError {
    case emptyText
    case textTooLong(limit: Int)
    case missingGroup
    case postNotFound
    case notAllowed
    case offensive

    /// The message shown to the user for each case.
    var errorDescription: String? {
        switch self {
        case .emptyText: return "Write something before posting."
        case .textTooLong(let limit): return "Keep it to \(limit) characters or fewer."
        case .missingGroup: return "Choose a group for this post."
        case .postNotFound: return "This post is no longer available."
        case .notAllowed: return "You can only change your own posts."
        case .offensive: return TextFilter.message
        }
    }
}

/// What the signed-in member did. CommunityCloudSync turns it into database writes.
enum SocialChange {
    case requested(String), cancelledRequest(to: String), accepted(String), declined(String), removedFriend(String)
    case created(Post), edited(Post), deleted(Post)
    case liked(Post, Bool)
    case savedComment(PostComment, on: Post), deletedComment(PostComment, on: Post)
}

/// Keeps the friends, requests, posts and comments.
@Observable
final class SocialStore {
    /// The signed-in member (same id as `CommunityStore.meID` and `ChallengeStore.meID`).
    static let meID = "me"
    static let maxPostLength = 500
    static let maxCommentLength = 300

    private(set) var directory: [Member]
    private(set) var friendIDs: Set<String>
    private(set) var requests: [FriendRequest]
    private(set) var posts: [Post]
    /// Comments added to posts this store does not own (e.g. CommunityStore's demo group posts).
    private(set) var extraComments: [String: [PostComment]]

    /// Online only. nil in demo mode.
    @ObservationIgnored var onCloud: ((SocialChange) -> Void)?

    private static let key = "social.v1"

    /// What is saved on the device.
    private struct Snapshot: Codable {
        var friendIDs: Set<String>
        var requests: [FriendRequest]
        var posts: [Post]
        var extraComments: [String: [PostComment]]
    }

    /// Online the lists start empty and Firestore fills them. Demo mode uses sample data.
    init() {
        directory = Persistence.usesDemoData ? SocialSeed.members : []
        if !Persistence.usesDemoData {
            friendIDs = []
            requests = []
            posts = []
            extraComments = [:]
        } else if let saved = Persistence.load(Snapshot.self, key: Self.key) {
            friendIDs = saved.friendIDs
            requests = saved.requests
            posts = saved.posts
            extraComments = saved.extraComments
        } else {
            friendIDs = ["u-omar", "u-sara", "u-noor"]
            requests = [
                FriendRequest(id: "fr-1", memberID: "u-yousif", direction: .incoming, date: Date().daysAgo(1)),
                FriendRequest(id: "fr-2", memberID: "u-layla", direction: .incoming, date: Date().daysAgo(2)),
                FriendRequest(id: "fr-3", memberID: "u-hamad", direction: .outgoing, date: Date().daysAgo(1)),
            ]
            posts = SocialSeed.posts()
            extraComments = [:]
        }
    }

    // MARK: Showing what the database has (never sent back)

    func apply(directory remote: [Member]) { directory = remote.filter { $0.id != Self.meID } }
    func apply(friendIDs remote: Set<String>) { friendIDs = remote }
    func apply(requests remote: [FriendRequest]) { requests = remote }
    func apply(posts remote: [Post]) { posts = remote }

    // MARK: Directory

    func member(id: String) -> Member? { directory.first { $0.id == id } }
    func name(of id: String) -> String { member(id: id)?.displayName ?? "Member" }

    /// "@omar_a" — derived from the display name (same rule as `UserProfile.handle`).
    func handle(of id: String) -> String {
        if let username = member(id: id)?.username, !username.isEmpty { return "@" + username }
        let parts = name(of: id).lowercased().split(separator: " ").map(String.init)
        let base = parts.first ?? "member"
        let tail = parts.dropFirst().first?.prefix(1) ?? ""
        return "@" + (tail.isEmpty ? base : "\(base)_\(tail)")
    }

    // MARK: Friends & requests

    var friends: [Member] { directory.filter { friendIDs.contains($0.id) } }
    var incomingRequests: [FriendRequest] { requests.filter { $0.direction == .incoming } }
    var outgoingRequests: [FriendRequest] { requests.filter { $0.direction == .outgoing } }

    /// How this person is connected to me.
    func status(for memberID: String) -> FriendStatus {
        if friendIDs.contains(memberID) { return .friends }
        if requests.contains(where: { $0.memberID == memberID && $0.direction == .outgoing }) { return .requestSent }
        if requests.contains(where: { $0.memberID == memberID && $0.direction == .incoming }) { return .requestReceived }
        return .none
    }

    func incomingRequest(from memberID: String) -> FriendRequest? {
        requests.first { $0.memberID == memberID && $0.direction == .incoming }
    }

    /// Sends ONE request. Does nothing if there's already a friendship or a pending request either way.
    func sendRequest(to memberID: String) {
        guard memberID != Self.meID, status(for: memberID) == .none else { return }
        requests.append(FriendRequest(memberID: memberID, direction: .outgoing))
        persist()
        onCloud?(.requested(memberID))
    }

    /// Takes back a request I sent.
    func cancelRequest(to memberID: String) {
        requests.removeAll { $0.memberID == memberID && $0.direction == .outgoing }
        persist()
        onCloud?(.cancelledRequest(to: memberID))
    }

    /// Accepts a request. Both people are now friends.
    func accept(requestID: String) {
        guard let request = requests.first(where: { $0.id == requestID && $0.direction == .incoming }) else { return }
        friendIDs.insert(request.memberID)
        requests.removeAll { $0.memberID == request.memberID }
        persist()
        onCloud?(.accepted(request.memberID))
    }

    /// Removes only this request.
    func decline(requestID: String) {
        guard let request = requests.first(where: { $0.id == requestID }) else { return }
        requests.removeAll { $0.id == requestID }
        persist()
        onCloud?(.declined(request.memberID))
    }

    /// Ends the friendship.
    func removeFriend(_ memberID: String) {
        guard friendIDs.remove(memberID) != nil else { return }
        persist()
        onCloud?(.removedFriend(memberID))
    }

    // MARK: Posts — reading

    func post(id: String) -> Post? { posts.first { $0.id == id } }

    /// The main social feed, newest first: my posts, my friends' posts and public posts.
    /// Group posts are NEVER included (they belong to their Group Feed).
    /// - Parameters:
    ///   - viewerID: who is looking (the friend list is the signed-in member's).
    ///   - filterAuthorID: only this member's posts ("View Shared Posts" on a public profile).
    ///   - isHidden: posts an admin removed — pass `moderation.isRemoved`.
    func feed(for viewerID: String = SocialStore.meID,
              filterAuthorID: String? = nil,
              isHidden: (String) -> Bool = { _ in false }) -> [Post] {
        posts
            .filter { !$0.isGroupPost }
            .filter { canSee($0, viewerID: viewerID) }
            .filter { filterAuthorID == nil || $0.authorID == filterAuthorID }
            .filter { !isHidden($0.id) }
            .sorted { $0.date > $1.date }
    }

    /// Only a member's PUBLIC, non-group posts (Public User Profile).
    func publicPosts(of memberID: String, isHidden: (String) -> Bool = { _ in false }) -> [Post] {
        posts
            .filter { $0.authorID == memberID && $0.audience == .publicPost && !$0.isGroupPost && !isHidden($0.id) }
            .sorted { $0.date > $1.date }
    }

    func myPosts(isHidden: (String) -> Bool = { _ in false }) -> [Post] {
        feed(for: Self.meID, filterAuthorID: Self.meID, isHidden: isHidden)
    }

    /// Badges a member shows publicly. Never goal progress or logs.
    func publicBadgeIDs(of memberID: String) -> [String] {
        member(id: memberID)?.badges ?? (Persistence.usesDemoData ? SocialSeed.publicBadges[memberID] ?? [] : [])
    }

    /// Post comments plus any comments kept here for posts owned by another store.
    func comments(for post: Post) -> [PostComment] {
        (post.comments + (extraComments[post.id] ?? [])).sorted { $0.date < $1.date }
    }

    /// The privacy rule: public posts for everyone, friends' posts for friends only.
    private func canSee(_ post: Post, viewerID: String) -> Bool {
        if post.authorID == viewerID { return true }
        switch post.audience {
        case .publicPost: return true
        case .friends: return viewerID == Self.meID && friendIDs.contains(post.authorID)
        case .group: return false
        }
    }

    // MARK: Posts — writing

    /// Validates and publishes a post. Text is required (1…500 characters after trimming).
    /// A draft with a `groupID` always becomes a Group post.
    @discardableResult
    func createPost(from draft: PostDraft, authorID: String, sharedWorkout: SharedWorkout? = nil,
                    imageURL: URL? = nil) throws -> Post {
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw SocialError.emptyText }
        guard text.count <= Self.maxPostLength else { throw SocialError.textTooLong(limit: Self.maxPostLength) }
        guard TextFilter.isClean(text) else { throw SocialError.offensive }

        let audience: PostAudience = draft.groupID != nil ? .group : draft.audience
        if audience == .group && draft.groupID == nil { throw SocialError.missingGroup }

        let post = Post(id: "post-" + UUID().uuidString.prefix(8).lowercased(),
                        authorID: authorID, text: text, date: Date(), audience: audience,
                        attachedWorkoutID: draft.attachedWorkoutID, attachedBadgeID: draft.attachedBadgeID,
                        groupID: audience == .group ? draft.groupID : nil,
                        challengeID: draft.challengeID, sharedWorkout: sharedWorkout, imageURL: imageURL)
        posts.append(post)
        persist()
        onCloud?(.created(post))
        return post
    }

    /// Like / unlike one of this store's posts. (Group demo posts are liked through CommunityStore.)
    func toggleLike(_ postID: String) {
        guard let index = posts.firstIndex(where: { $0.id == postID }) else { return }
        posts[index].likedByMe.toggle()
        posts[index].likeCount = max(0, posts[index].likeCount + (posts[index].likedByMe ? 1 : -1))
        persist()
        onCloud?(.liked(posts[index], posts[index].likedByMe))
    }

    /// Adds a comment (1…300 characters). Works for this store's posts and for group demo posts.
    @discardableResult
    func addComment(_ text: String, to postID: String, authorID: String = SocialStore.meID) throws -> PostComment {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw SocialError.emptyText }
        guard trimmed.count <= Self.maxCommentLength else { throw SocialError.textTooLong(limit: Self.maxCommentLength) }
        guard TextFilter.isClean(trimmed) else { throw SocialError.offensive }

        let comment = PostComment(id: "c-" + UUID().uuidString.prefix(8).lowercased(), authorID: authorID, text: trimmed)
        if let index = posts.firstIndex(where: { $0.id == postID }) {
            posts[index].comments.append(comment)
        } else {
            extraComments[postID, default: []].append(comment)
        }
        persist()
        if let post = post(id: postID) { onCloud?(.savedComment(comment, on: post)) }
        return comment
    }

    /// Deletes one of MY posts. Returns false for someone else's post.
    @discardableResult
    func deleteOwnPost(_ postID: String) -> Bool {
        guard let post = post(id: postID), post.authorID == Self.meID else { return false }
        posts.removeAll { $0.id == postID }
        extraComments[postID] = nil
        persist()
        onCloud?(.deleted(post))
        return true
    }

    /// Deletes every post in a group (its host deleted the group).
    func deletePosts(inGroup groupID: String) {
        for post in posts where post.groupID == groupID { extraComments[post.id] = nil }
        posts.removeAll { $0.groupID == groupID }
        persist()
    }

    /// Changes the text of one of MY posts. Audience and attachments stay the same.
    func updateOwnPost(_ postID: String, text: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = posts.firstIndex(where: { $0.id == postID }) else { throw SocialError.postNotFound }
        guard posts[index].authorID == Self.meID else { throw SocialError.notAllowed }
        guard !trimmed.isEmpty else { throw SocialError.emptyText }
        guard trimmed.count <= Self.maxPostLength else { throw SocialError.textTooLong(limit: Self.maxPostLength) }
        guard TextFilter.isClean(trimmed) else { throw SocialError.offensive }
        guard trimmed != posts[index].text else { return }
        posts[index].text = trimmed
        posts[index].editedAt = Date()
        persist()
        onCloud?(.edited(posts[index]))
    }

    /// Changes one of MY comments.
    func updateOwnComment(_ commentID: String, on postID: String, text: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw SocialError.emptyText }
        guard trimmed.count <= Self.maxCommentLength else { throw SocialError.textTooLong(limit: Self.maxCommentLength) }
        guard TextFilter.isClean(trimmed) else { throw SocialError.offensive }
        changeComments(on: postID) { comments in
            guard let index = comments.firstIndex(where: { $0.id == commentID && $0.authorID == Self.meID }),
                  comments[index].text != trimmed else { return }
            comments[index].text = trimmed
            comments[index].editedAt = Date()
        }
        if let post = post(id: postID), let comment = post.comments.first(where: { $0.id == commentID }), comment.text == trimmed {
            onCloud?(.savedComment(comment, on: post))
        }
    }

    /// Deletes one of MY comments.
    func deleteOwnComment(_ commentID: String, on postID: String) {
        let deleted = post(id: postID)?.comments.first { $0.id == commentID && $0.authorID == Self.meID }
        changeComments(on: postID) { comments in
            comments.removeAll { $0.id == commentID && $0.authorID == Self.meID }
        }
        if let deleted, let post = post(id: postID) { onCloud?(.deletedComment(deleted, on: post)) }
    }

    /// Changes the comments of a post, wherever they are kept.
    private func changeComments(on postID: String, _ change: (inout [PostComment]) -> Void) {
        if let index = posts.firstIndex(where: { $0.id == postID }) { change(&posts[index].comments) }
        if var extra = extraComments[postID] {
            change(&extra)
            extraComments[postID] = extra
        }
        persist()
    }

    // MARK: Activity from other people

    /// Someone liked my post: adds the like and tells me. Blocked people are ignored.
    func receiveLike(from memberID: String, on postID: String, blocks: BlockStore, notifications: NotificationStore) {
        guard memberID != Self.meID, !blocks.isBlocked(memberID),
              let index = posts.firstIndex(where: { $0.id == postID && $0.authorID == Self.meID }) else { return }
        posts[index].likeCount += 1
        persist()
        notifications.add(AppNotification(kind: .postActivity, title: "\(name(of: memberID)) liked your post",
                                          body: String(posts[index].text.prefix(80)), targetID: postID))
    }

    /// Someone commented on my post: adds the comment and tells me.
    func receiveComment(_ text: String, from memberID: String, on postID: String,
                        blocks: BlockStore, notifications: NotificationStore) {
        guard memberID != Self.meID, !blocks.isBlocked(memberID), post(id: postID)?.authorID == Self.meID,
              (try? addComment(text, to: postID, authorID: memberID)) != nil else { return }
        notifications.add(AppNotification(kind: .postActivity, title: "\(name(of: memberID)) commented on your post",
                                          body: String(text.prefix(80)), targetID: postID))
    }

    /// Ends the friendship and any request, then hides the person everywhere. They are not told.
    func block(_ memberID: String, in blocks: BlockStore) {
        guard memberID != Self.meID else { return }
        removeFriend(memberID)
        cancelRequest(to: memberID)
        if let request = incomingRequest(from: memberID) { decline(requestID: request.id) }
        blocks.block(memberID)
    }

    // MARK: Saving

    /// Saves on the device.
    private func persist() {
        Persistence.save(Snapshot(friendIDs: friendIDs, requests: requests, posts: posts, extraComments: extraComments),
                         key: Self.key)
    }
}

// MARK: - Seed data

/// Sample people and posts for demo mode.
enum SocialSeed {
    static let members: [Member] = [
        Member(id: "u-omar", displayName: "Omar Ali", bio: "Runner and weekend cyclist.", avatarSymbol: "figure.run"),
        Member(id: "u-sara", displayName: "Sara Khalid", bio: "Yoga in the morning, lifting in the evening.", avatarSymbol: "figure.yoga"),
        Member(id: "u-noor", displayName: "Noor Hasan", bio: "Trying to hit 10k steps every day."),
        Member(id: "u-yousif", displayName: "Yousif Ahmed", bio: "New to the gym — all tips welcome!"),
        Member(id: "u-layla", displayName: "Layla Mahmood", bio: "Hydration queen."),
        Member(id: "u-hamad", displayName: "Hamad Saleh", bio: "Powerlifting and coffee.", avatarSymbol: "figure.strengthtraining.traditional"),
        Member(id: "u-mariam", displayName: "Mariam Jaber", bio: "Beginner swimmer.", avatarSymbol: "figure.pool.swim"),
        Member(id: "u-khalil", displayName: "Khalil Fakhro", bio: "Football on Thursdays.", avatarSymbol: "figure.soccer"),
    ]

    /// Public achievements only (badge ids from `BadgeCatalog`).
    static let publicBadges: [String: [String]] = [
        "u-omar": ["first_workout", "streak_7", "three_in_week"],
        "u-sara": ["first_workout", "workout_regular", "team_player"],
        "u-noor": ["hydration_hero", "rested"],
        "u-layla": ["streak_7", "hydration_hero", "first_workout"],
        "u-hamad": ["first_workout", "workout_regular"],
        "u-mariam": ["first_workout"],
        "u-khalil": ["community_starter"],
    ]

    /// Public-domain photos from github.com/yuhonas/free-exercise-db.
    private static func picture(_ name: String) -> URL? {
        URL(string: "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/\(name)/0.jpg")
    }

    /// The sample posts.
    static func posts() -> [Post] {
        let now = Date()
        func hoursAgo(_ h: Double) -> Date { now.addingTimeInterval(-h * 3600) }
        return [
            Post(id: "post-1", authorID: "u-omar", text: "Finished my first 5 km this week! 🎉",
                 date: hoursAgo(3), audience: .friends, likeCount: 4,
                 comments: [PostComment(id: "pc-1", authorID: "u-sara", text: "Amazing pace, well done!", date: hoursAgo(2))]),
            Post(id: "post-2", authorID: "u-sara", text: "Leg day done. Who's joining the step challenge?",
                 date: hoursAgo(26), audience: .friends, likeCount: 7,
                 sharedWorkout: SharedWorkout(name: "Leg Day", durationMinutes: 40, sets: 12, volumeKg: 3120),
                 imageURL: picture("Goblet_Squat")),
            Post(id: "post-3", authorID: "u-noor", text: "Drinking more water has helped my sleep a lot.",
                 date: hoursAgo(50), audience: .publicPost, likeCount: 3),
            Post(id: "post-4", authorID: "u-layla", text: "New personal best on squats today! Slow and steady wins.",
                 date: hoursAgo(1), audience: .publicPost, likeCount: 14,
                 comments: [PostComment(id: "pc-2", authorID: "u-omar", text: "Great depth! Keep it up.", date: hoursAgo(0.5))],
                 sharedWorkout: SharedWorkout(name: "Full body A", durationMinutes: 30, sets: 9, volumeKg: 2340)),
            // Mine — attached to the same saved session Workout History shows ("ws-1").
            Post(id: "post-5", authorID: SocialStore.meID, text: "Strength session done. Small steps, every week.",
                 date: hoursAgo(5), audience: .friends, attachedWorkoutID: "ws-1", likeCount: 2),
            // Friends-only post from someone who is NOT my friend: never visible in my feed.
            Post(id: "post-6", authorID: "u-hamad", text: "Deadlift triple at 180 kg today.",
                 date: hoursAgo(8), audience: .friends, likeCount: 9),
            Post(id: "post-7", authorID: "u-mariam", text: "Swam 10 lengths without stopping for the first time.",
                 date: hoursAgo(72), audience: .publicPost, likeCount: 6),
        ]
    }
}
