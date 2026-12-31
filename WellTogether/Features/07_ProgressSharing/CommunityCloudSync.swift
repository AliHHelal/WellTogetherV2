import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ CommunityCloudSync — people, friends, posts and groups, online.          │
// │ OWNER: Sayed Hadi (Community & Social)                                   │
// │                                                                          │
// │  publicProfiles/{uid}                 what others may see of a person    │
// │  friendRequests/{from}_{to}           deleted when answered              │
// │  friendships/{a}_{b}                  members: [a, b], sorted            │
// │  posts/{id}, groups/{gid}/posts/{id}  likes and comments inside the post │
// │  groups/{gid}, groupRequests/{gid}_{uid}                                 │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps people, friends, posts and groups the same for everyone.
final class CommunityCloudSync: FeatureSync {
    private let env: AppEnvironment
    private let context: CloudContext
    private var uid: String { context.uid }

    private var listeners: [CloudListener] = []
    /// One listener per joined group.
    private var groupListeners: [String: CloudListener] = [:]
    /// Posts by the query that found them. A post can be found by more than one.
    private var found: [String: [Post]] = [:]
    private var incoming: [FriendRequest] = []
    private var outgoing: [FriendRequest] = []
    /// Who may see my friends-only posts, as saved with each post.
    private var savedAudience: [String: Set<String>] = [:]

    /// Nothing is loaded until start() is called.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
    }

    /// Starts every list, then sends each later change to Firestore.
    func start() {
        watchPeople()   // staff also need names and photos
        guard context.role == .member else { return }
        watchFriends()
        watchPosts()
        watchGroups()
        env.social.onCloud = { [weak self] in self?.send($0) }
        env.community.onCloud = { [weak self] in self?.send($0) }
    }

    /// Stops listening for changes.
    func stop() {
        listeners.forEach { $0.stop() }
        listeners = []
        groupListeners.values.forEach { $0.stop() }
        groupListeners = [:]
        env.social.onCloud = nil
        env.community.onCloud = nil
    }

    // MARK: People and friends

    /// One friend request the way it is saved in Firestore.
    struct RequestDocument: Codable {
        var fromUid: String
        var toUid: String
        var createdAt: Date
    }

    struct FriendshipDocument: Codable {
        var members: [String]
    }

    /// Loads the names and photos of the members.
    private func watchPeople() {
        listeners.append(context.watch(CloudQuery(path: "publicProfiles"), as: PublicProfile.self) { [weak self] people in
            guard let self else { return }
            // Coaches, advisors and admins are not part of the community.
            let members = people.filter { $0.value.staffRole == nil }.map { id, person in
                Member(id: self.context.local(id), displayName: person.displayName, bio: person.bio,
                       username: person.username, avatarURL: person.avatarURL, avatarSymbol: person.avatarSymbol,
                       badges: person.badges, isPrivate: person.visibility == .onlyMe)
            }
            env.social.apply(directory: members)
        })
    }

    /// Loads the friend requests I sent and received, and my friends.
    private func watchFriends() {
        /// Loads the requests of one direction.
        func requests(_ field: String, _ direction: FriendRequest.Direction, _ save: @escaping ([FriendRequest]) -> Void) {
            let query = CloudQuery(path: "friendRequests", filters: [.equal(field, uid)])
            listeners.append(context.watch(query, as: RequestDocument.self) { [weak self] documents in
                guard let self else { return }
                save(documents.map { id, request in
                    FriendRequest(id: id, memberID: direction == .incoming ? request.fromUid : request.toUid,
                                  direction: direction, date: request.createdAt)
                })
                env.social.apply(requests: incoming + outgoing)
            })
        }
        requests("toUid", .incoming) { [weak self] in self?.incoming = $0 }
        requests("fromUid", .outgoing) { [weak self] in self?.outgoing = $0 }

        let friends = CloudQuery(path: "friendships", filters: [.arrayContains("members", uid)])
        listeners.append(context.watch(friends, as: FriendshipDocument.self) { [weak self] documents in
            guard let self else { return }
            env.social.apply(friendIDs: Set(documents.flatMap(\.value.members)).subtracting([uid]))
            shareMyPostsWithFriends()
            env.refreshBadges()
        })
    }

    private func friendshipPath(_ other: String) -> String {
        "friendships/" + [uid, other].sorted().joined(separator: "_")
    }

    // MARK: Posts

    /// One post the way it is saved in Firestore.
    struct PostDocument: Codable {
        var authorID: String
        var text: String
        var date: Date
        var audience: PostAudience
        var attachedWorkoutID: String?
        var attachedBadgeID: String?
        var groupID: String?
        var challengeID: String?
        var sharedWorkout: SharedWorkout?
        var imageURL: URL?
        var editedAt: Date?
        var likedBy: [String]?
        var comments: [String: PostComment]?
        /// The author's friends. A search can only find posts whose rule it proves, so the list is on the post.
        var visibleTo: [String]?
        /// The comment changed last: the rules check that it belongs to the person who changed it.
        var touched: String?
    }

    /// Loads the posts I may see: public ones, my friends' and my own.
    private func watchPosts() {
        /// Opens one of the post lists.
        func posts(_ name: String, _ filter: CloudQuery.Filter) {
            listeners.append(context.watch(CloudQuery(path: "posts", filters: [filter]), as: PostDocument.self) { [weak self] in
                self?.show($0, from: name)
            })
        }
        posts("public", .equal("audience", PostAudience.publicPost.rawValue))
        posts("mine", .equal("authorID", uid))
        posts("friends", .arrayContains("visibleTo", uid))
    }

    /// Keeps the posts of one list and shows all lists together.
    private func show(_ documents: [(id: String, value: PostDocument)], from source: String) {
        found[source] = documents.map { post(id: $0.id, $0.value) }
        for (id, document) in documents where document.authorID == uid && document.audience == .friends {
            savedAudience[id] = Set(document.visibleTo ?? [])
        }
        showPosts()
        if source == "mine" { shareMyPostsWithFriends() }
    }

    /// Joins the lists. A post that is in two of them is shown once.
    private func showPosts() {
        var all: [String: Post] = [:]
        for post in found.values.flatMap({ $0 }) { all[post.id] = post }
        env.social.apply(posts: Array(all.values))
        env.community.syncMyPostCount(from: env.social.posts)
        env.refreshBadges()
    }

    /// Turns the Firestore document into the app's own Post.
    private func post(id: String, _ document: PostDocument) -> Post {
        let likes = document.likedBy ?? []
        var comments = (document.comments ?? [:]).map(\.value)
        for index in comments.indices { comments[index].authorID = context.local(comments[index].authorID) }
        return Post(id: id, authorID: context.local(document.authorID), text: document.text, date: document.date,
                    audience: document.audience, attachedWorkoutID: document.attachedWorkoutID,
                    attachedBadgeID: document.attachedBadgeID, groupID: document.groupID,
                    likedByMe: likes.contains(uid), likeCount: likes.count, comments: comments.sorted { $0.date < $1.date },
                    challengeID: document.challengeID, sharedWorkout: document.sharedWorkout,
                    imageURL: document.imageURL, editedAt: document.editedAt)
    }

    private func path(of post: Post) -> String {
        post.groupID.map { "groups/\($0)/posts/\(post.id)" } ?? "posts/\(post.id)"
    }

    /// A new friend sees my earlier friends-only posts; someone I am no longer friends with doesn't.
    private func shareMyPostsWithFriends() {
        let friends = env.social.friendIDs
        let outdated = savedAudience.filter { $0.value != friends }
        guard !outdated.isEmpty else { return }
        for id in outdated.keys { savedAudience[id] = friends }
        context.send(outdated.keys.sorted().map { .update("posts/\($0)", ["visibleTo": friends.sorted()]) }, quietly: true)
    }

    // MARK: Groups

    /// One request to join a group the way it is saved in Firestore.
    struct GroupRequestDocument: Codable {
        var groupID: String
        var memberID: String
        var hostID: String
        var date: Date
    }

    /// Loads all groups and the requests to join them.
    private func watchGroups() {
        listeners.append(context.watch(CloudQuery(path: "groups"), as: CommunityGroup.self) { [weak self] documents in
            guard let self else { return }
            env.community.apply(groups: documents.map { $0.value.with(ids: self.context.local) })
            watchGroupPosts()
            env.refreshBadges()
        })

        let mine = CloudQuery(path: "groupRequests", filters: [.equal("memberID", uid)])
        listeners.append(context.watch(mine, as: GroupRequestDocument.self) { [weak self] documents in
            self?.env.community.apply(myRequests: Set(documents.map(\.value.groupID)))
        })

        let toAnswer = CloudQuery(path: "groupRequests", filters: [.equal("hostID", uid)])
        listeners.append(context.watch(toAnswer, as: GroupRequestDocument.self) { [weak self] documents in
            self?.env.community.apply(joinRequests: documents.map { id, request in
                GroupJoinRequest(id: id, groupID: request.groupID, memberID: request.memberID, date: request.date)
            })
        })
    }

    /// Listens only to the posts of the groups I am in.
    private func watchGroupPosts() {
        let joined = env.community.joinedGroupIDs
        for (id, listener) in groupListeners where !joined.contains(id) {
            listener.stop()
            groupListeners[id] = nil
            found["group \(id)"] = nil
            showPosts()
        }
        for id in joined where groupListeners[id] == nil {
            // Right after joining, the server may still be saving my membership: try a few times.
            groupListeners[id] = context.watch(CloudQuery(path: "groups/\(id)/posts"), as: PostDocument.self,
                                               required: false, retries: 5) { [weak self] in
                self?.show($0, from: "group \(id)")
            }
        }
    }

    // MARK: Sending what the member did

    /// Sends one change to friends, posts or comments.
    private func send(_ change: SocialChange) {
        let myName = context.displayName
        switch change {
        case .requested(let other):
            context.send([.set("friendRequests/\(uid)_\(other)",
                               ["fromUid": uid, "toUid": other, "createdAt": CloudValue.serverTime])])
            context.notify(other, id: "request-\(uid)", kind: .friendRequest, title: "\(myName) sent you a friend request",
                           body: "Open Friend Requests to answer.", targetID: nil)

        case .cancelledRequest(let other):
            guard outgoing.contains(where: { $0.memberID == other }) else { return }
            context.send([.delete("friendRequests/\(uid)_\(other)")])

        case .accepted(let other):
            var writes: [CloudWrite] = [
                .set(friendshipPath(other), ["members": [uid, other].sorted(), "since": CloudValue.serverTime]),
                .delete("friendRequests/\(other)_\(uid)"),
            ]
            if outgoing.contains(where: { $0.memberID == other }) { writes.append(.delete("friendRequests/\(uid)_\(other)")) }
            context.send(writes)
            context.notify(other, id: "accepted-\(uid)", kind: .friendRequest, title: "\(myName) accepted your friend request",
                           body: "You now see each other's friends-only posts.", targetID: nil)

        case .declined(let other):
            context.send([.delete("friendRequests/\(other)_\(uid)")])

        case .removedFriend(let other):
            context.send([.delete(friendshipPath(other))])

        case .created(let post):
            let visibleTo = post.audience == .friends ? env.social.friendIDs : []
            let document = PostDocument(authorID: uid, text: post.text, date: post.date, audience: post.audience,
                                        attachedWorkoutID: post.attachedWorkoutID, attachedBadgeID: post.attachedBadgeID,
                                        groupID: post.groupID, challengeID: post.challengeID, sharedWorkout: post.sharedWorkout,
                                        imageURL: post.imageURL, likedBy: [], comments: [:], visibleTo: visibleTo.sorted())
            guard let fields = CloudCoder.encode(document) else { return }
            context.send([.set(path(of: post), fields)])

        case .edited(let post):
            context.send([.update(path(of: post), ["text": post.text, "editedAt": post.editedAt ?? Date()])])

        case .deleted(let post):
            savedAudience[post.id] = nil
            context.send([.delete(path(of: post))])

        case .liked(let post, let isLiked):
            context.send([.update(path(of: post), ["likedBy": isLiked ? CloudValue.addToArray([uid]) : .removeFromArray([uid])])])
            if isLiked {
                context.notify(post.authorID, id: "like-\(post.id)-\(uid)", kind: .postActivity, title: "\(myName) liked your post",
                               body: String(post.text.prefix(80)), targetID: post.id)
            }

        case .savedComment(let comment, let post):
            var saved = comment
            saved.authorID = uid
            guard let fields = CloudCoder.encode(saved) else { return }
            context.send([.update(path(of: post), ["comments.\(comment.id)": fields, "touched": comment.id])])
            if comment.editedAt == nil {
                context.notify(post.authorID, id: "comment-\(comment.id)", kind: .postActivity,
                               title: "\(myName) commented on your post", body: String(comment.text.prefix(80)), targetID: post.id)
            }

        case .deletedComment(let comment, let post):
            context.send([.update(path(of: post), ["comments.\(comment.id)": CloudValue.deleteField, "touched": comment.id])])
        }
    }

    /// Sends one change to a group.
    private func send(_ change: GroupChange) {
        let myName = context.displayName
        switch change {
        case .created(let group):
            guard let fields = CloudCoder.encode(group.with(ids: context.cloud)) else { return }
            context.send([.set("groups/\(group.id)", fields)])

        case .updated(let group):
            // Not the whole group: someone may be joining at this moment.
            context.send([.update("groups/\(group.id)", [
                "name": group.name, "category": group.category, "about": group.about, "guidelines": group.guidelines,
                "isPrivate": group.isPrivate, "imageURL": group.imageURL.map { $0.absoluteString as Any } ?? CloudValue.deleteField,
            ])])

        case .deleted(let group):
            context.send(writesToDelete(group))

        case .joined(let group):
            context.send([.update("groups/\(group.id)", ["memberIDs": CloudValue.addToArray([uid])])])

        case .left(let group):
            context.send([.update("groups/\(group.id)", ["memberIDs": CloudValue.removeFromArray([uid])])])

        case .requested(let group):
            context.send([.set("groupRequests/\(group.id)_\(uid)",
                               ["groupID": group.id, "memberID": uid, "hostID": group.hostID, "date": CloudValue.serverTime])])
            context.notify(group.hostID, id: "join-\(group.id)-\(uid)", kind: .groupActivity,
                           title: "\(myName) wants to join \(group.name)",
                           body: "Open the member list to approve or decline.", targetID: group.id)

        case .cancelledRequest(let groupID):
            context.send([.delete("groupRequests/\(groupID)_\(uid)")])

        case .answered(let request, let approved, let group):
            var writes: [CloudWrite] = [.delete("groupRequests/\(group.id)_\(request.memberID)")]
            if approved { writes.append(.update("groups/\(group.id)", ["memberIDs": CloudValue.addToArray([request.memberID])])) }
            context.send(writes)
            context.notify(request.memberID, id: "answer-\(request.id)-\(Int(request.date.timeIntervalSince1970))", kind: .groupActivity,
                           title: approved ? "Request approved" : "Request declined",
                           body: approved ? "The host of \(group.name) approved your request."
                                          : "The host of \(group.name) didn't approve your request.",
                           targetID: group.id)

        case .removedMember(let memberID, let group):
            context.send([.update("groups/\(group.id)", ["memberIDs": CloudValue.removeFromArray([memberID])])])

        case .removedPost(let postID, let group):
            context.send([.update("groups/\(group.id)", ["removedPostIDs": CloudValue.addToArray([postID])])])
        }
    }

    /// The group itself goes last: the rules look at it to allow the rest.
    private func writesToDelete(_ group: CommunityGroup) -> [CloudWrite] {
        env.social.posts.filter { $0.groupID == group.id }.map { .delete(path(of: $0)) }
            + env.community.joinRequests.filter { $0.groupID == group.id }.map { .delete("groupRequests/\(group.id)_\($0.memberID)") }
            + [.delete("groups/\(group.id)")]
    }

    // MARK: Deleting the account

    /// Everything to remove when the member deletes the account.
    func writesToDeleteEverything() async throws -> [CloudWrite] {
        guard context.role == .member else { return [] }
        let social = env.social
        var writes: [CloudWrite] = []

        for post in social.posts {
            let isInMyGroup = post.groupID.flatMap { env.community.group(id: $0) }?.hostID == CommunityStore.meID
            if post.authorID == SocialStore.meID {
                if !isInMyGroup { writes.append(.delete(path(of: post))) }
                continue
            }
            if isInMyGroup { continue }   // deleted with the group
            if post.likedByMe { writes.append(.update(path(of: post), ["likedBy": CloudValue.removeFromArray([uid])])) }
            for comment in post.comments where comment.authorID == SocialStore.meID {
                writes.append(.update(path(of: post), ["comments.\(comment.id)": CloudValue.deleteField, "touched": comment.id]))
            }
        }
        writes += social.friendIDs.map { .delete(friendshipPath($0)) }
        writes += incoming.map { .delete("friendRequests/\($0.memberID)_\(uid)") }
        writes += outgoing.map { .delete("friendRequests/\(uid)_\($0.memberID)") }
        writes += env.community.pendingGroupIDs.map { .delete("groupRequests/\($0)_\(uid)") }
        for group in env.community.groups {
            switch env.community.membership(of: group.id) {
            case .host: writes += writesToDelete(group)
            case .member: writes.append(.update("groups/\(group.id)", ["memberIDs": CloudValue.removeFromArray([uid])]))
            case .none, .pending: break
            }
        }
        return writes
    }
}

/// Changes the ids between the app's own and the cloud's.
private extension CommunityGroup {
    /// The same group with every person's id translated.
    func with(ids translate: (String) -> String) -> CommunityGroup {
        var copy = self
        copy.hostID = translate(hostID)
        copy.memberIDs = memberIDs.map(translate)
        return copy
    }
}
