import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ OnlineSearch — loading, results and error state for an online lookup.    │
// │ SHARED (Sprint 5, Ali). Used by the exercise library and food search.    │
// │                                                                          │
// │     .task(id: vm.query) { await online.run(query) { try await … } }      │
// │                                                                          │
// │ It waits until typing stops, so one word is one request, not five.       │
// └──────────────────────────────────────────────────────────────────────────┘

/// Every way an online search can fail.
enum OnlineSearchError: LocalizedError {
    case noConnection, busy, unavailable

    /// The message shown to the user for each failure.
    var errorDescription: String? {
        switch self {
        case .noConnection: return "You seem to be offline. The built-in list still works."
        case .busy: return "Too many searches right now. Please wait a minute and try again."
        case .unavailable: return "The online list can't be reached right now. The built-in list still works."
        }
    }

    /// Turns any error into one of the three the user can understand.
    init(_ error: Error) {
        let offline: [URLError.Code] = [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed]
        if let known = error as? OnlineSearchError {
            self = known
        } else if let code = (error as? URLError)?.code, offline.contains(code) {
            self = .noConnection
        } else {
            self = .unavailable
        }
    }
}

/// Runs an online search and keeps its state. Used for both exercises and foods.
@Observable
@MainActor
final class OnlineSearch<Item: Sendable> {
    /// What the screen should show now.
    enum Phase {
        case idle, loading
        case results([Item])
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    /// Changed by "Try Again", so the view's `.task(id:)` runs once more.
    private(set) var attempt = 0
    private let delay: Duration

    init(delay: Duration = .milliseconds(450)) {
        self.delay = delay
    }

    func retry() { attempt += 1 }

    /// `isWanted` is false when the search is empty or too short.
    func run(isWanted: Bool, search: () async throws -> [Item]) async {
        guard isWanted else {
            phase = .idle
            return
        }
        phase = .loading
        do {
            try await Task.sleep(for: delay)
            let items = try await search()
            guard !Task.isCancelled else { return }
            phase = .results(items)
        } catch {
            // A new letter was typed: the next run takes over.
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            phase = .failed(OnlineSearchError(error).localizedDescription)
        }
    }
}

/// GET + decode for the free online lists. Nothing about the member is sent, only the search words.
enum OnlineRequest {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default   // keeps recent answers, so going back is instant
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 20
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    /// Downloads an answer and turns it into a Swift type.
    static func get<T: Decodable>(_ type: T.Type, from url: URL, headers: [String: String] = [:]) async throws -> T {
        var request = URLRequest(url: url)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 429 { throw OnlineSearchError.busy }
        guard status == 200 else { throw OnlineSearchError.unavailable }
        return try JSONDecoder().decode(type, from: data)
    }
}
