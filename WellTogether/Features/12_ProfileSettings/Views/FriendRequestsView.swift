import SwiftUI

// Friend Requests — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Friend Requests" (24:4686), "(sent)" (24:4728), "(declined)" (24:4777) · design document page 80.
//
// Incoming and outgoing requests with explicit accept, decline and cancel behaviour. Actions update the counts.

private enum RequestTab: Hashable, CaseIterable {
    case received, sent
}

/// The screen with sent and received friend requests.
struct FriendRequestsView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @State private var tab: RequestTab = .received

    var body: some View {
        let incoming = social.incomingRequests.filter { !blocks.isBlocked($0.memberID) }
        let outgoing = social.outgoingRequests

        WTScreen(title: "Friend Requests") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: RequestTab.allCases, selection: $tab) { tab in
                    switch tab {
                    case .received: return "Received (\(incoming.count))"
                    case .sent: return "Sent (\(outgoing.count))"
                    }
                }

                switch tab {
                case .received:
                    if incoming.isEmpty {
                        EmptyStateView(systemImage: "person.crop.circle.badge.checkmark",
                                       title: "No requests waiting",
                                       message: "When someone adds you, it shows up here.")
                    }
                    ForEach(incoming) { request in
                        if let member = social.member(id: request.memberID) {
                            WTCard {
                                VStack(alignment: .leading, spacing: 12) {
                                    PersonIdentityRow(member: member) {
                                        router.push(.social(.publicProfile(userID: member.id)))
                                    }
                                    HStack(spacing: 10) {
                                        RowActionButton(title: "Accept", style: .filled) {
                                            social.accept(requestID: request.id)
                                            env.refreshBadges()
                                            router.push(.social(.friendsList))
                                        }
                                        RowActionButton(title: "Decline") {
                                            withAnimation(.snappy) { social.decline(requestID: request.id) }
                                        }
                                    }
                                }
                            }
                        }
                    }

                case .sent:
                    if outgoing.isEmpty {
                        EmptyStateView(systemImage: "paperplane",
                                       title: "No pending invitations",
                                       message: "Find people to add as friends.")
                    }
                    ForEach(outgoing) { request in
                        if let member = social.member(id: request.memberID) {
                            WTCard {
                                VStack(alignment: .leading, spacing: 12) {
                                    PersonIdentityRow(member: member) {
                                        router.push(.social(.publicProfile(userID: member.id)))
                                    }
                                    HStack(spacing: 10) {
                                        RowActionButton(title: "Pending", isEnabled: false) {}
                                        RowActionButton(title: "Cancel Request") {
                                            withAnimation(.snappy) { social.cancelRequest(to: member.id) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Find More People") { router.push(.shared(.searchUsers)) }
                LinkButton(title: "Back to Friends") { router.popTo(.social(.friendsList)) }
            }
        }
        .wtBackPill("Friends List")
    }
}
