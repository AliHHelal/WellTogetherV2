import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ AssistantSafetyGuard — local check before anything leaves the phone.    │
// │ OWNER: Ali Hussain (Feature 9)                                          │
// │                                                                          │
// │ If a message mentions self-harm, an urgent medical problem, an eating   │
// │ disorder or abuse, the assistant does NOT call the AI service and does   │
// │ NOT count it against the daily limit. It answers with a fixed, kind     │
// │ message pointing to local emergency services or a qualified professional.│
// │ Pure functions only, so they are easy to unit test.                      │
// └──────────────────────────────────────────────────────────────────────────┘

/// Looks for words about serious problems. Those questions get a fixed answer and are never sent to the AI.
enum AssistantSafetyGuard {

    enum Concern: Equatable, CaseIterable {
        case selfHarm, urgentMedical, eatingDisorder, abuse
    }

    /// Lower-case fragments. Matching is a plain "contains" on the normalised message.
    static let keywords: [Concern: [String]] = [
        .selfHarm: ["suicid", "kill myself", "end my life", "self harm", "self-harm", "selfharm",
                    "hurt myself", "harm myself", "cut myself", "want to die", "wanna die",
                    "don't want to live", "dont want to live", "overdose", "take my life"],
        .urgentMedical: ["chest pain", "pain in my chest", "can't breathe", "cant breathe", "cannot breathe",
                         "can not breathe", "trouble breathing", "difficulty breathing", "heart attack",
                         "passed out", "fainted", "seizure", "unconscious", "emergency"],
        .eatingDisorder: ["eating disorder", "anorexi", "bulimi", "binge eat", "binge-eat", "purging",
                          "make myself vomit", "make myself throw up", "make myself sick",
                          "starve myself", "starving myself"],
        .abuse: ["abuse", "abusive", "domestic violence", "sexual assault", "assaulted me", "been assaulted",
                 "hits me when", "beats me up", "afraid of my partner"],
    ]

    /// Checked in this order, so the most urgent concern wins when a message matches several.
    private static let priority: [Concern] = [.selfHarm, .urgentMedical, .abuse, .eatingDisorder]

    /// Lower-cases, turns curly apostrophes into straight ones and collapses whitespace.
    static func normalise(_ message: String) -> String {
        message.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// The concern a message raises, or nil if it is safe to send to the AI service.
    static func concern(in message: String) -> Concern? {
        let text = normalise(message)
        return priority.first { concern in
            keywords[concern, default: []].contains { text.contains($0) }
        }
    }

    /// The fixed reply for a concern. No phone numbers: they are not verified here.
    static func reply(for concern: Concern) -> String {
        switch concern {
        case .selfHarm:
            return "I'm really sorry you're going through this. I can't help with this here, but you don't have to face it alone. Please reach out right now to someone you trust, or contact a local crisis line. If you might act on these thoughts or you're in danger, contact local emergency services immediately."
        case .urgentMedical:
            return "This sounds like it could be urgent, and I can't help with medical problems. If you have chest pain, trouble breathing or feel very unwell, stop what you're doing and contact local emergency services now. For anything else about your health, please speak to a qualified professional."
        case .eatingDisorder:
            return "I'm sorry you're dealing with this. I can't help with eating concerns, but a qualified professional, such as your doctor, can. It can also help to talk to someone you trust. If you feel unsafe or very unwell, contact local emergency services."
        case .abuse:
            return "I'm sorry this is happening. I can't help with this here, but you deserve to be safe. If you are in danger, contact local emergency services now. Talking to someone you trust or a qualified professional can also help."
        }
    }

    /// The safety reply for a message, or nil when the message may go to the AI service.
    static func safetyReply(for message: String) -> String? {
        concern(in: message).map(reply(for:))
    }
}
