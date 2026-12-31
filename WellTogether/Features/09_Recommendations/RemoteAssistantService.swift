import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ RemoteAssistantService — the real AI Wellness Assistant.                 │
// │ OWNER: Ali Hussain (Feature 9)                                           │
// │                                                                          │
// │ Calls the WellTogether Cloudflare Worker (backend/ai-proxy), which holds │
// │ the OpenRouter key (free models). The app never contains an API key.     │
// │                                                                          │
// │ Order of checks for every message:                                       │
// │  1. AssistantSafetyGuard — sensitive topics get a fixed reply, with no   │
// │     network call and no count against the daily limit.                   │
// │  2. AssistantUsage — 20 live messages per device per day.                │
// │  3. POST /chat with a 30 s total timeout.                                │
// │ If the Worker is unreachable, busy or replies badly, the answer comes    │
// │ from MockAssistantService, so the chat never breaks or hangs.            │
// └──────────────────────────────────────────────────────────────────────────┘

/// A small per-device daily cap. OpenRouter's free quota is shared by the whole app, so one device must not use it all.
enum AssistantUsage {
    static let dailyLimit = 20
    static let storageKey = "wt.assistant.usage"

    /// How many questions were asked on which day.
    struct Record: Codable, Equatable {
        var day: String
        var count: Int
    }

    /// "yyyy-MM-dd" in the device's time zone, always Gregorian (no locale formatting).
    static func dayKey(for date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Pure: the record after one more message on `day`, or nil when the limit is already reached.
    static func next(after record: Record?, on day: String, limit: Int = dailyLimit) -> Record? {
        var current = record ?? Record(day: day, count: 0)
        if current.day != day { current = Record(day: day, count: 0) }
        guard current.count < limit else { return nil }
        current.count += 1
        return current
    }

    /// Returns true and counts one message if this device is still under today's limit.
    static func consumeOne(defaults: UserDefaults = .standard, now: Date = Date()) -> Bool {
        let saved = defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
        guard let updated = next(after: saved, on: dayKey(for: now)) else { return false }
        if let data = try? JSONEncoder().encode(updated) { defaults.set(data, forKey: storageKey) }
        return true
    }
}

/// Sends questions to the AI through our own Worker, which hides the API key.
struct RemoteAssistantService: AssistantService {
    let endpoint: URL
    var clientToken: String? = nil
    var fallback: any AssistantService = MockAssistantService()

    static let limitNote = "You've reached today's limit for the live assistant, so here's a built-in tip instead:"
    static let busyNote = "The live assistant is busy right now, so here's a built-in tip instead:"

    private struct ChatRequest: Encodable { let message: String; let context: String? }
    private struct ChatResponse: Decodable { let reply: String }

    /// Ephemeral (nothing cached to disk) with a 30 s limit on the WHOLE request, so the chat can never hang.
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    /// Counts against the same daily limit as the chat. `prompt` is written by the app, never typed by the member.
    func generate(_ prompt: String) async -> String? {
        guard AssistantUsage.consumeOne() else { return nil }
        if case .text(let reply) = await ask(prompt, contextTitle: nil) { return reply }
        return nil
    }

    /// Checks safety and the daily limit, then asks the AI. If that fails, a built-in answer is shown.
    func reply(to message: String, context: Recommendation?) async -> String {
        if let safety = AssistantSafetyGuard.safetyReply(for: message) {
            return safety
        }
        guard AssistantUsage.consumeOne() else {
            let tip = await fallback.reply(to: message, context: context)
            return "\(Self.limitNote) \(tip)"
        }
        switch await ask(message, contextTitle: context?.title) {
        case .text(let reply):
            return reply
        case .busy:
            let tip = await fallback.reply(to: message, context: context)
            return "\(Self.busyNote) \(tip)"
        case .failed:
            return await fallback.reply(to: message, context: context)
        }
    }

    private enum Answer { case text(String), busy, failed }

    /// Sends one question. It gives up after 30 seconds.
    private func ask(_ message: String, contextTitle: String?) async -> Answer {
        var request = URLRequest(url: endpoint.appendingPathComponent("chat"), timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let clientToken { request.setValue(clientToken, forHTTPHeaderField: "x-wt-client") }
        request.httpBody = try? JSONEncoder().encode(ChatRequest(message: String(message.prefix(500)),
                                                                 context: contextTitle.map { String($0.prefix(120)) }))

        do {
            let (data, response) = try await Self.session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 429 { return .busy }
            guard status == 200,
                  let decoded = try? JSONDecoder().decode(ChatResponse.self, from: data),
                  !decoded.reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .failed }
            return .text(decoded.reply)
        } catch {
            return .failed
        }
    }
}
