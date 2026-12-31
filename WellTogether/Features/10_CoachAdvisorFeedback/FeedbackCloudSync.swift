import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ FeedbackCloudSync — feedback, and the data a coach or advisor may see.   │
// │ OWNER: Sayed Hadi (Coach & Advisor Feedback)                             │
// │                                                                          │
// │  assignments/{staff}_{member}   made with assign-staff.mjs only          │
// │  feedback/{id}                  one message with both sides' replies     │
// │                                                                          │
// │  Coach   reads workouts and the weekly target, adds routines.            │
// │  Advisor reads meals, foods, check-ins and goals, sets daily targets.    │
// │  The security rules enforce the same split.                              │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the feedback the same for staff and members, and loads what staff may see.
final class FeedbackCloudSync: FeatureSync {
    /// One reply the way it is saved in Firestore.
    struct ReplyDocument: Codable {
        var text: String
        var name: String
        var date: Date
    }

    /// One feedback message the way it is saved in Firestore.
    struct FeedbackDocument: Codable {
        var staffID: String
        var memberID: String
        var senderName: String
        var senderRole: UserRole
        var category: String
        var subject: String
        var body: String
        var date: Date
        /// When each side last opened the conversation. Anything older has been read.
        var memberReadAt: Date?
        var staffReadAt: Date?
        /// Separate maps, so each side can only write its own.
        var memberReplies: [String: ReplyDocument]
        var staffReplies: [String: ReplyDocument]
    }

    /// Which staff member looks after which member.
    struct AssignmentDocument: Codable {
        var staffUid: String
        var memberUid: String
        var staffRole: UserRole
        var staffName: String
    }

    private let env: AppEnvironment
    private let context: CloudContext
    private var uid: String { context.uid }
    private var isMember: Bool { context.role == .member }

    private var listeners: [CloudListener] = []
    private var memberListeners: [String: [CloudListener]] = [:]
    private var live: StaffLiveData?
    private var documents: [String: FeedbackDocument] = [:]
    private var assignmentIDs: [String] = []

    /// Nothing is loaded until start() is called.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
    }

    /// Loads the messages and the assignments. Admins do not use this feature.
    func start() {
        guard context.role != .admin else { return }

        let feedback = CloudQuery(path: "feedback", filters: [.equal(isMember ? "memberID" : "staffID", uid)])
        listeners.append(context.watch(feedback, as: FeedbackDocument.self) { [weak self] in self?.show($0) })

        if !isMember {
            let live = StaffLiveData()
            self.live = live
            StaffRoster.live = live
        }
        let assignments = CloudQuery(path: "assignments", filters: [.equal(isMember ? "memberUid" : "staffUid", uid)])
        listeners.append(context.watch(assignments, as: AssignmentDocument.self) { [weak self] found in
            guard let self else { return }
            assignmentIDs = found.map(\.id)
            if isMember {
                env.feedback.apply(supportTeam: found.map {
                    SupportPerson(id: $0.value.staffUid, name: $0.value.staffName, role: $0.value.staffRole)
                }.sorted { $0.role.rawValue > $1.role.rawValue })   // coach first
            } else {
                watchMembers(found.map(\.value.memberUid))
            }
        })
        env.feedback.onCloud = { [weak self] in self?.send($0) }
    }

    /// Stops listening for changes.
    func stop() {
        listeners.forEach { $0.stop() }
        memberListeners.values.joined().forEach { $0.stop() }
        listeners = []
        memberListeners = [:]
        live = nil
        if !isMember { StaffRoster.live = nil }
        env.feedback.onCloud = nil
    }

    // MARK: Messages

    /// Turns the documents into the messages and replies on screen.
    private func show(_ found: [(id: String, value: FeedbackDocument)]) {
        documents = Dictionary(found.map { ($0.id, $0.value) }, uniquingKeysWith: { _, last in last })
        var messages: [FeedbackMessage] = []
        var replies: [FeedbackReply] = []
        for (id, document) in found {
            messages.append(FeedbackMessage(
                id: id, senderName: document.senderName, senderRole: document.senderRole, category: document.category,
                subject: document.subject, body: document.body, date: document.date,
                isRead: document.memberReadAt != nil, memberID: context.local(document.memberID)))
            /// Adds the replies of one side of the conversation.
            func add(_ thread: [String: ReplyDocument], isFromMember: Bool, readAt: Date?) {
                replies += thread.map { replyID, reply in
                    FeedbackReply(id: replyID, feedbackID: id, isFromMember: isFromMember, senderName: reply.name,
                                  text: reply.text, date: reply.date, isRead: (readAt ?? .distantPast) >= reply.date)
                }
            }
            add(document.memberReplies, isFromMember: true, readAt: document.staffReadAt)
            add(document.staffReplies, isFromMember: false, readAt: document.memberReadAt)
        }
        env.feedback.apply(messages: messages, replies: replies)
    }

    /// Sends one change to Firestore and notifies the other person.
    private func send(_ change: FeedbackChange) {
        let myName = context.displayName
        switch change {
        case .sent(let message):
            let document = FeedbackDocument(staffID: uid, memberID: message.memberID, senderName: message.senderName,
                                            senderRole: message.senderRole, category: message.category,
                                            subject: message.subject, body: message.body, date: message.date,
                                            memberReplies: [:], staffReplies: [:])
            guard let fields = CloudCoder.encode(document) else { return }
            context.send([.set("feedback/\(message.id)", fields)])
            context.notify(message.memberID, id: "feedback-\(message.id)", kind: .trainingFeedback,
                           title: message.senderRole == .fitnessCoach ? "New training feedback" : "New advice from your advisor",
                           body: "\(message.senderName): \(message.subject)", targetID: message.id)

        case .replied(let reply, let message):
            let side = reply.isFromMember ? "memberReplies" : "staffReplies"
            guard let fields = CloudCoder.encode(ReplyDocument(text: reply.text, name: reply.senderName, date: reply.date)) else { return }
            context.send([.update("feedback/\(message.id)", ["\(side).\(reply.id)": fields])])
            if !reply.isFromMember {
                context.notify(message.memberID, id: "reply-\(reply.id)", kind: .trainingFeedback, title: "\(myName) replied",
                               body: message.subject, targetID: message.id)
            }

        case .opened(let message):
            context.send([.update("feedback/\(message.id)", [isMember ? "memberReadAt" : "staffReadAt": Date()])], quietly: true)

        case .planned(let routine, let firstDay, let memberID):
            guard let fields = CloudCoder.encode(routine) else { return }
            var writes: [CloudWrite] = [.set("users/\(memberID)/routines/\(routine.id)", fields)]
            if let firstDay {
                let day = ScheduledWorkout(routineID: routine.id, day: firstDay)
                if let fields = CloudCoder.encode(day) { writes.append(.set("users/\(memberID)/schedule/\(day.id)", fields)) }
            }
            context.send(writes)
            context.notify(memberID, id: "plan-\(routine.id)", kind: .planUpdate, title: "New workout plan from \(myName)",
                           body: routine.name, targetID: routine.id)

        case .setTargets(let targets, let memberID):
            guard let fields = CloudCoder.encode(NutritionStore.SavedTargets(targets: targets, setBy: .advisor)) else { return }
            context.send([.set("users/\(memberID)/preferences/targets", fields)])
            context.notify(memberID, id: "targets-\(UUID().uuidString)", kind: .planUpdate, title: "New nutrition targets",
                           body: "\(myName) set \(Format.number(targets.calories)) kcal a day.", targetID: nil)
        }
    }

    // MARK: The members' data (staff only)

    /// Starts listening to newly assigned members and stops for removed ones.
    private func watchMembers(_ ids: [String]) {
        guard let live else { return }
        for (id, listeners) in memberListeners where !ids.contains(id) {
            listeners.forEach { $0.stop() }
            memberListeners[id] = nil
            live.records[id] = nil
        }
        for id in ids where memberListeners[id] == nil {
            memberListeners[id] = context.role == .fitnessCoach ? watchTraining(of: id, in: live) : watchNutrition(of: id, in: live)
        }
        live.memberIDs = ids.sorted()
    }

    private func watch<T: Decodable>(_ memberID: String, _ path: String, as type: T.Type,
                                     onChange: @escaping ([(id: String, value: T)]) -> Void) -> CloudListener {
        context.watch(CloudQuery(path: "users/\(memberID)/\(path)", limit: 1_000), as: type, required: false, onChange: onChange)
    }

    /// A coach loads only training data.
    private func watchTraining(of id: String, in live: StaffLiveData) -> [CloudListener] {
        let workouts = WorkoutStore()
        live.records[id] = StaffLiveData.Record(workouts: workouts)
        return [
            watch(id, "workouts", as: WorkoutSession.self) { workouts.apply(sessions: $0.map(\.value)) },
            watch(id, "preferences/training", as: AccountCloudSync.TrainingTarget.self) { [weak live] in
                if let saved = $0.first { live?.records[id]?.weeklyTarget = saved.value.weeklyTarget }
            },
        ]
    }

    /// An advisor loads only nutrition and wellness data.
    private func watchNutrition(of id: String, in live: StaffLiveData) -> [CloudListener] {
        let nutrition = NutritionStore()
        let wellness = WellnessStore()
        live.records[id] = StaffLiveData.Record(nutrition: nutrition, wellness: wellness)
        return [
            watch(id, "foods", as: NutritionWellnessCloudSync.FoodRecord.self) {
                nutrition.apply(customFoods: NutritionWellnessCloudSync.customFoods(from: Self.byID($0)))
            },
            watch(id, "meals", as: NutritionEntry.self) { nutrition.apply(entries: $0.map(\.value)) },
            watch(id, "preferences/targets", as: NutritionStore.SavedTargets.self) { nutrition.apply(targets: $0.first?.value) },
            watch(id, "goals", as: WellnessGoal.self) { wellness.apply(goals: $0.map(\.value)) },
            watch(id, "checkIns", as: DailyCheckIn.self) { wellness.apply(checkIns: Self.byID($0)) },
        ]
    }

    private static func byID<T>(_ found: [(id: String, value: T)]) -> [String: T] {
        Dictionary(found.map { ($0.id, $0.value) }, uniquingKeysWith: { _, last in last })
    }

    // MARK: Deleting the account

    /// Everything to remove when the member deletes the account.
    func writesToDeleteEverything() async throws -> [CloudWrite] {
        guard isMember else { return [] }
        return documents.keys.sorted().map { .delete("feedback/\($0)") } + assignmentIDs.map { .delete("assignments/\($0)") }
    }
}
