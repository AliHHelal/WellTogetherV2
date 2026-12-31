import Foundation

/// Account, profile, settings, notifications and blocked people, online.
/// OWNER: Ali Hussain (Account, Profile & Analytics)
final class AccountCloudSync: FeatureSync {
    private let env: AppEnvironment
    private let context: CloudContext

    private let account: SyncedDocument<AccountDocument>
    private let publicProfile: SyncedDocument<PublicProfile>
    private let settings: SyncedDocument<AppSettings>
    private let training: SyncedDocument<TrainingTarget>
    private let blocks: SyncedDocument<IDList>
    private let notifications: SyncedCollection<AppNotification>

    /// The only profile value a coach may read (users/{uid}/preferences/training).
    struct TrainingTarget: Codable, Equatable { var weeklyTarget: Int }

    /// Connects the account, the public profile and the settings with Firestore.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
        account = SyncedDocument("users/\(context.uid)", context: context)
        publicProfile = SyncedDocument("publicProfiles/\(context.uid)", context: context)
        settings = SyncedDocument(context.mine("preferences/settings"), context: context)
        training = SyncedDocument(context.mine("preferences/training"), context: context)
        blocks = SyncedDocument(context.mine("preferences/blocks"), context: context)
        notifications = SyncedCollection(context.mine("notifications"), context: context)
    }

    /// Loads the account and settings, then sends every later change.
    func start() {
        account.start(onOffline: { [weak self] isOffline in
            self?.env.cloudStatus.isOffline = isOffline
        }, onChange: { [weak self] saved in
            guard let self, let saved else { return }
            env.profile.apply(saved.profile)
            context.displayName = saved.displayName
            env.session.staffName = saved.displayName
        })
        publicProfile.start { _ in }
        settings.start { [weak self] saved in
            if let saved { self?.env.settings.apply(saved) }
        }
        training.start { [weak self] saved in
            if saved == nil { self?.pushTrainingTarget() }
        }
        blocks.start { [weak self] saved in
            self?.env.blocks.apply(Set(saved?.ids ?? []))
        }
        notifications.start { [weak self] saved in
            guard let self else { return }
            env.notifications.apply(saved.values.filter { self.env.settings.isEnabled($0.kind) })
        }

        env.profile.onChange = { [weak self] in
            guard let self, var changed = account.value else { return }
            changed.apply(env.profile.profile)
            account.push(changed)
            context.displayName = changed.displayName
            env.session.staffName = changed.displayName
            pushTrainingTarget()
            pushPublicProfile()
        }
        env.settings.onChange = { [weak self] in
            guard let self else { return }
            settings.push(env.settings.settings)
            pushPublicProfile()
        }
        env.blocks.onChange = { [weak self] in
            guard let self else { return }
            blocks.push(IDList(ids: env.blocks.blockedIDs.sorted()))
        }
        env.notifications.onChange = { [weak self] in
            guard let self else { return }
            notifications.push(env.notifications.items, id: \.id)
        }
        env.onBadgesChecked = { [weak self] in self?.pushPublicProfile() }
    }

    private func pushTrainingTarget() {
        training.push(TrainingTarget(weeklyTarget: max(1, env.profile.profile.weeklyTarget)))
    }

    /// A private account shares its name and photo only, so comments and leaderboards still make sense.
    private func pushPublicProfile() {
        guard publicProfile.isLoaded, account.value != nil else { return }
        let mine = env.profile.profile
        let isPrivate = env.settings.settings.visibility == .onlyMe
        var shared = publicProfile.value ?? PublicProfile(displayName: mine.displayName)
        shared.displayName = mine.displayName
        shared.username = mine.username
        shared.avatarSymbol = mine.avatarSymbol
        shared.avatarURL = mine.avatarURL
        shared.visibility = env.settings.settings.visibility
        shared.bio = isPrivate ? "" : mine.bio
        shared.badges = isPrivate ? [] : env.achievements.earnedDates.keys.sorted()
        publicProfile.push(shared)
    }

    /// Stops listening for changes.
    func stop() {
        account.stop()
        publicProfile.stop()
        settings.stop()
        training.stop()
        blocks.stop()
        notifications.stop()
    }

    func writesToDeleteEverything() async throws -> [CloudWrite] {
        try await context.deletesForMine(["notifications", "preferences"])
    }
}
