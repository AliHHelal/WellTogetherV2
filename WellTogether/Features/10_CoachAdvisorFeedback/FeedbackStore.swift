import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ FeedbackStore — feedback messages from coaches / advisors to members.    │
// │ OWNER: Sayed Hadi (Feature 10).                                          │
// │ Foundation written by Ali so Home, Notifications and Badges can link.    │
// │                                                                          │
// │ ACCESS RULES (design doc):                                               │
// │  • Coach   → sees TRAINING data only; sends training feedback.           │
// │  • Advisor → sees NUTRITION + WELLNESS data only; sends advice.          │
// │  • Neither can widen their own access: `send` only accepts the role's   │
// │    own categories and members on that role's roster (StaffRoster).      │
// │  • A member only sees their own inbox (`inbox(for:)`).                   │
// │ Saved with Persistence (`wt.feedback.v1`).                               │
// └──────────────────────────────────────────────────────────────────────────┘

/// The categories a role may use. Coach = training only; advisor = nutrition, hydration, sleep.
enum FeedbackCategory: String, CaseIterable, Identifiable, Hashable {
    // Coach (training)
    case form = "Form"
    case progress = "Progress"
    case plan = "Plan"
    // Advisor (nutrition + wellness)
    case nutrition = "Nutrition"
    case hydration = "Hydration"
    case sleep = "Sleep"

    var id: String { rawValue }

    static func allowed(for context: StaffContext) -> [FeedbackCategory] {
        switch context {
        case .coach: return [.form, .progress, .plan]
        case .advisor: return [.nutrition, .hydration, .sleep]
        }
    }
}

extension StaffContext {
    /// The staff role that owns this context.
    var role: UserRole { self == .coach ? .fitnessCoach : .advisor }

    init?(role: UserRole) {
        switch role {
        case .fitnessCoach: self = .coach
        case .advisor: self = .advisor
        default: return nil
        }
    }
}

struct FeedbackMessage: Identifiable, Codable, Hashable {
    var id: String
    var senderName: String
    var senderRole: UserRole          // .fitnessCoach or .advisor
    var category: String              // FeedbackCategory raw value ("Form", "Nutrition"…)
    var subject: String
    var body: String
    var date: Date
    var isRead: Bool
    /// Who it was sent to. The signed-in member is `SocialStore.meID` ("me").
    var memberID: String = SocialStore.meID

    /// "Training" for coach messages, otherwise the advisor's category.
    var area: String { senderRole == .fitnessCoach ? "Training" : category }
    var roleLabel: String { senderRole == .fitnessCoach ? "Coach" : "Advisor" }
}

enum FeedbackError: Error, Equatable, LocalizedError {
    case subjectTooShort
    case subjectTooLong
    case bodyTooShort
    case bodyTooLong
    case notStaff
    case categoryNotAllowed
    case memberNotAssigned

    var errorDescription: String? {
        switch self {
        case .subjectTooShort: return "Subject needs at least \(FeedbackStore.minSubject) characters."
        case .subjectTooLong: return "Keep the subject to \(FeedbackStore.maxSubject) characters."
        case .bodyTooShort: return "Guidance needs at least \(FeedbackStore.minBody) characters."
        case .bodyTooLong: return "Keep the guidance to \(FeedbackStore.maxBody) characters."
        case .notStaff: return "Only a fitness coach or an advisor can send feedback."
        case .categoryNotAllowed: return "That category is not available for your role."
        case .memberNotAssigned: return "This member is not assigned to you."
        }
    }
}

@Observable
final class FeedbackStore {
    static let minSubject = 3
    static let maxSubject = 80
    static let minBody = 10
    static let maxBody = 1000

    private(set) var messages: [FeedbackMessage]

    private static let key = "feedback.v1"

    init() {
        if let saved = Persistence.load([FeedbackMessage].self, key: Self.key) {
            messages = saved
        } else {
            messages = FeedbackSeed.messages()
        }
    }

    func message(id: String) -> FeedbackMessage? { messages.first { $0.id == id } }

    /// The signed-in member's inbox, newest first.
    var sorted: [FeedbackMessage] { inbox(for: SocialStore.meID) }
    var unreadCount: Int { inbox(for: SocialStore.meID).filter { !$0.isRead }.count }

    /// One member's inbox, newest first. Members never see other members' messages.
    func inbox(for memberID: String) -> [FeedbackMessage] {
        messages.filter { $0.memberID == memberID }.sorted { $0.date > $1.date }
    }

    /// Messages ONE staff role sent to a member (a coach never sees the advisor's advice and vice versa).
    func sent(by role: UserRole, to memberID: String) -> [FeedbackMessage] {
        messages.filter { $0.senderRole == role && $0.memberID == memberID }.sorted { $0.date > $1.date }
    }

    /// A review is due when this role has not sent the member anything in the last 7 days.
    func isReviewDue(by role: UserRole, for memberID: String, now: Date = Date()) -> Bool {
        guard let last = sent(by: role, to: memberID).first?.date else { return true }
        return now.timeIntervalSince(last) > 7 * 24 * 3600
    }

    func markRead(_ id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }), !messages[index].isRead else { return }
        messages[index].isRead = true
        persist()
    }

    // MARK: Sending (Feature 10)

    static func validate(subject: String, body: String) -> FeedbackError? {
        let s = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count < minSubject { return .subjectTooShort }
        if s.count > maxSubject { return .subjectTooLong }
        if b.count < minBody { return .bodyTooShort }
        if b.count > maxBody { return .bodyTooLong }
        return nil
    }

    /// Saves a role-tagged message for the member and posts an in-app notification for them.
    /// Rejects: a non-staff role, a category outside the role's scope, a member not on the role's roster,
    /// a subject under 3 characters or a message under 10.
    @discardableResult
    func send(from role: UserRole, senderName: String, to memberID: String,
              category: FeedbackCategory, subject: String, body: String,
              notifications: NotificationStore? = nil) throws -> FeedbackMessage {
        guard let context = StaffContext(role: role) else { throw FeedbackError.notStaff }
        guard FeedbackCategory.allowed(for: context).contains(category) else { throw FeedbackError.categoryNotAllowed }
        guard StaffRoster.isAssigned(memberID, to: context) else { throw FeedbackError.memberNotAssigned }
        if let error = Self.validate(subject: subject, body: body) { throw error }

        let message = FeedbackMessage(
            id: "fb-" + UUID().uuidString.prefix(8).lowercased(),
            senderName: senderName, senderRole: role, category: category.rawValue,
            subject: subject.trimmingCharacters(in: .whitespacesAndNewlines),
            body: body.trimmingCharacters(in: .whitespacesAndNewlines),
            date: Date(), isRead: false, memberID: memberID)
        messages.append(message)
        persist()

        // The member on this device gets an in-app notification (opens Feedback Details).
        if memberID == SocialStore.meID {
            notifications?.add(AppNotification(
                kind: .trainingFeedback,
                title: role == .fitnessCoach ? "New training feedback" : "New advice from your advisor",
                body: "\(senderName): \(message.subject)",
                targetID: message.id))
        }
        return message
    }

    private func persist() {
        Persistence.save(messages, key: Self.key)
    }
}

// MARK: - Seed data

enum FeedbackSeed {
    static func messages() -> [FeedbackMessage] {
        [
            FeedbackMessage(id: "fb-1", senderName: "Coach Rana", senderRole: .fitnessCoach, category: "Form",
                            subject: "Great start — keep your form steady",
                            body: "Nice work on your first sessions. Your squat depth looks good. Next week, try adding one more set to your row before increasing the load.",
                            date: Date().addingTimeInterval(-1800), isRead: false, memberID: SocialStore.meID),
            FeedbackMessage(id: "fb-2", senderName: "Advisor Dana", senderRole: .advisor, category: "Hydration",
                            subject: "Spread your water through the day",
                            body: "You're close to your water target most days. Try a glass with each meal so you don't need to catch up in the evening.",
                            date: Date().daysAgo(2), isRead: true, memberID: SocialStore.meID),
            FeedbackMessage(id: "fb-3", senderName: "Coach Rana", senderRole: .fitnessCoach, category: "Plan",
                            subject: "Three sessions this week",
                            body: "You hit all three planned sessions. Keep the same plan next week and add five minutes of mobility at the end.",
                            date: Date().daysAgo(3), isRead: true, memberID: "u-omar"),
            FeedbackMessage(id: "fb-4", senderName: "Advisor Dana", senderRole: .advisor, category: "Nutrition",
                            subject: "Breakfast ideas",
                            body: "Your mornings look light. A simple breakfast with some protein could help you feel more even until lunch. This is general guidance.",
                            date: Date().daysAgo(4), isRead: false, memberID: "u-omar"),
        ]
    }
}
