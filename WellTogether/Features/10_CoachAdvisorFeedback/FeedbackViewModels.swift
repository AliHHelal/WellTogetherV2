import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Coach, Advisor & Feedback.  OWNER: Sayed Hadi (F10)     │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Member inbox

/// The filters above the inbox.
enum InboxFilter: String, CaseIterable, Hashable {
    case all = "All"
    case unread = "Unread"
    case coach = "Coach"
    case advisor = "Advisor"

    /// The messages that fit the filter.
    func apply(_ messages: [FeedbackMessage]) -> [FeedbackMessage] {
        switch self {
        case .all: return messages
        case .unread: return messages.filter { !$0.isRead }
        case .coach: return messages.filter { $0.senderRole == .fitnessCoach }
        case .advisor: return messages.filter { $0.senderRole == .advisor }
        }
    }
}

// MARK: - Staff dashboards

/// The search on the staff dashboard.
@MainActor
@Observable
final class StaffDashboardViewModel {
    var query = ""

    /// The members whose name matches the search.
    func filter(_ members: [AssignedMember]) -> [AssignedMember] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return members }
        return members.filter { $0.name.lowercased().contains(q) }
    }
}

// MARK: - Feedback form

/// The form for writing feedback.
@MainActor
@Observable
final class FeedbackFormViewModel {
    let memberID: String
    let context: StaffContext

    var category: FeedbackCategory? = nil
    var subject = ""
    var message = ""
    private(set) var showErrors = false
    private(set) var sendError: String? = nil
    private(set) var sent: FeedbackMessage? = nil

    /// Remembers who the feedback is for and who writes it.
    init(memberID: String, context: StaffContext) {
        self.memberID = memberID
        self.context = context
    }

    var categories: [FeedbackCategory] { FeedbackCategory.allowed(for: context) }

    /// The message shown when no category is chosen.
    var categoryError: String? {
        guard showErrors, category == nil else { return nil }
        return "Choose a category."
    }

    /// The message under the subject.
    var subjectError: String? {
        guard showErrors else { return nil }
        let count = subject.trimmingCharacters(in: .whitespacesAndNewlines).count
        if count < FeedbackStore.minSubject { return "Subject needs at least \(FeedbackStore.minSubject) characters." }
        if count > FeedbackStore.maxSubject { return "Keep the subject to \(FeedbackStore.maxSubject) characters." }
        return nil
    }

    /// The message under the text.
    var messageError: String? {
        guard showErrors else { return nil }
        let count = message.trimmingCharacters(in: .whitespacesAndNewlines).count
        if count < FeedbackStore.minBody { return "Guidance needs at least \(FeedbackStore.minBody) characters." }
        if count > FeedbackStore.maxBody { return "Keep the guidance to \(FeedbackStore.maxBody) characters." }
        return nil
    }

    var messageCounter: String {
        "\(message.trimmingCharacters(in: .whitespacesAndNewlines).count) / \(FeedbackStore.maxBody)"
    }

    var guidancePrompt: String {
        context == .coach ? "Add role-appropriate training guidance…" : "Add nutrition, hydration or sleep guidance…"
    }

    var hasEdits: Bool { category != nil || !subject.isEmpty || !message.isEmpty }

    /// Chooses the category.
    func select(_ category: FeedbackCategory) {
        guard categories.contains(category) else { return }   // never another role's categories
        self.category = category
    }

    /// Sends through the store (which re-checks role, roster and category). Returns true when sent.
    func send(role: UserRole?, senderName: String, store: FeedbackStore, notifications: NotificationStore) -> Bool {
        showErrors = true
        sendError = nil
        guard let category, categoryError == nil, subjectError == nil, messageError == nil else { return false }
        guard let role else {
            sendError = FeedbackError.notStaff.localizedDescription
            return false
        }
        do {
            sent = try store.send(from: role, senderName: senderName, to: memberID, category: category,
                                  subject: subject, body: message, notifications: notifications)
            return true
        } catch {
            sendError = error.localizedDescription
            return false
        }
    }
}

// MARK: - Helpers

/// Numbers as text for the staff screens.
enum StaffFormat {
    /// "week of 12 Oct"
    static func weekOf(_ date: Date = Date()) -> String {
        "week of \(date.weekInterval.start.dayMonth)"
    }

    /// 1800 -> "1.8 L"
    static func litres(_ ml: Double?) -> String {
        guard let ml else { return "–" }
        return Format.number(ml / 1000, decimals: 1)
    }

    /// Hours, or a dash when nothing was logged.
    static func hours(_ h: Double?) -> String {
        guard let h else { return "–" }
        return Format.number(h, decimals: 1)
    }

    /// Calories, or a dash when nothing was logged.
    static func calories(_ kcal: Double?) -> String {
        guard let kcal else { return "–" }
        return Format.number(kcal)
    }
}
