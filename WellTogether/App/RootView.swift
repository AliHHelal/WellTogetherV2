import SwiftUI

/// Chooses what the user sees: the auth flow, or the dashboard for their assigned role.
///
///   signed out      → Welcome → Login / Sign Up → Onboarding
///   member          → five-tab shell, starting on Home (or Account Suspended while a suspension runs)
///   fitness coach   → Fitness Coach Dashboard
///   advisor         → Advisor Dashboard
///   admin           → Admin Dashboard (no bottom tabs)
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @Environment(AppEnvironment.self) private var env
    @Environment(ModerationStore.self) private var moderation
    @Environment(CloudStatus.self) private var cloud

    var body: some View {
        Group {
            switch session.phase {
            case .signedOut:
                AuthFlowView()
            case .loading:
                LoadingAccountView()
            case .ready(let role):
                switch role {
                case .member:
                    if let until = moderation.activeSuspension(for: SocialStore.meID) {
                        SuspendedAccountView(until: until)
                    } else {
                        MemberTabView()
                    }
                case .fitnessCoach:
                    StaffRootView(root: FitnessCoachDashboardView())
                case .advisor:
                    StaffRootView(root: AdvisorDashboardView())
                case .admin:
                    StaffRootView(root: AdminDashboardView())
                }
            }
        }
        .onChange(of: session.phase) { oldPhase, newPhase in
            router.reset()
            env.refreshBadges()
            if newPhase == .signedOut && oldPhase != .loading {
                env.recommendations.clearConversation()   // the next person must not see this chat
                // Logging out lands on Login (design doc: Settings → Log Out → Login).
                router.authPath = [.auth(.login)]
            }
        }
        .task {
            env.refreshBadges()
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if cloud.isOffline && session.isSignedIn { OfflineBanner() }
        }
        .overlay(alignment: .top) {
            ZStack {
                if let confirmation = router.confirmation { ConfirmationBanner(confirmation: confirmation) }
            }
            .animation(.snappy, value: router.confirmation)
        }
        .sensoryFeedback(trigger: router.confirmation) { _, new in new == nil ? nil : .success }
        .alert("Not saved", isPresented: Binding(get: { cloud.problem != nil }, set: { if !$0 { cloud.problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(cloud.problem ?? "")
        }
    }
}

/// Shown after login while the first data arrives.
private struct LoadingAccountView: View {
    var body: some View {
        ZStack {
            WTColor.background.ignoresSafeArea()
            VStack(spacing: WTSpace.m) {
                ProgressView().controlSize(.large)
                Text("Loading your data…").wtSecondaryText()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Goal saved" for a few seconds. Shown by `router.confirm(_:)`.
private struct ConfirmationBanner: View {
    let confirmation: Router.Confirmation
    @Environment(Router.self) private var router

    var body: some View {
        Label(confirmation.text, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(WTColor.textPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(WTColor.success.opacity(0.25), in: Capsule())
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(WTColor.success.opacity(0.5), lineWidth: 1))
            .padding(.top, 6)
            .padding(.horizontal, WTSpace.l)
            .transition(.move(edge: .top).combined(with: .opacity))
            .onTapGesture { router.clearConfirmation(confirmation) }
            .task(id: confirmation.id) {
                AccessibilityNotification.Announcement(confirmation.text).post()
                try? await Task.sleep(for: .seconds(2.5))
                if !Task.isCancelled { router.clearConfirmation(confirmation) }
            }
    }
}

/// The small bar shown while there is no internet.
private struct OfflineBanner: View {
    var body: some View {
        Label("You're offline. Changes are sent when you reconnect.", systemImage: "wifi.slash")
            .font(.footnote.weight(.medium))
            .foregroundStyle(WTColor.textPrimary)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(WTColor.warning.opacity(0.25))
    }
}
