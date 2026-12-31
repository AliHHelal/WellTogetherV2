import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ FoodLibraryService — the Online Food Database.                           │
// │ OWNER: Amjad Hussain (additional feature: food API)                      │
// │                                                                          │
// │ Data: USDA FoodData Central (public domain). It needs a key, so the app  │
// │ asks our Cloudflare Worker (backend/ai-proxy, GET /foods) and the key    │
// │ stays there as a secret.                                                 │
// └──────────────────────────────────────────────────────────────────────────┘

protocol FoodSearching: Sendable {
    func search(_ text: String) async throws -> [Food]
}

/// Searches the USDA food database through our own Worker, which hides the API key.
struct WorkerFoodService: FoodSearching {
    /// nil when the app is built without a Worker address: the search then reports "unavailable".
    var endpoint: URL? = AppConfig.aiProxyURL
    var clientToken: String? = AppConfig.aiClientToken

    private struct Answer: Decodable { let foods: [OnlineFood] }

    /// Finds foods by name.
    func search(_ text: String) async throws -> [Food] {
        guard let url = Self.url(endpoint: endpoint, text: text) else { throw OnlineSearchError.unavailable }
        let answer = try await OnlineRequest.get(Answer.self, from: url, headers: clientToken.map { ["x-wt-client": $0] } ?? [:])
        return answer.foods.compactMap(\.food)
    }

    /// Builds the search address.
    static func url(endpoint: URL?, text: String) -> URL? {
        guard let endpoint else { return nil }
        var parts = URLComponents(url: endpoint.appendingPathComponent("foods"), resolvingAgainstBaseURL: false)
        parts?.queryItems = [URLQueryItem(name: "q", value: text.trimmingCharacters(in: .whitespacesAndNewlines))]
        return parts?.url
    }
}

/// One food as the Worker sends it. Values are for one serving.
struct OnlineFood: Decodable, Sendable {
    let id: String
    let name: String
    let brand: String?
    let serving: String
    let grams: Double
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double

    /// Turns the answer into the app's own Food. nil when a number is missing or not realistic.
    var food: Food? {
        guard !name.isEmpty, grams > 0, [calories, protein, carbs, fat].allSatisfy({ (0...5_000).contains($0) }) else { return nil }
        return Food(id: "\(Food.onlinePrefix)\(id)", name: brand.map { "\(name) (\($0))" } ?? name,
                    servingDescription: serving, servingGrams: grams,
                    calories: calories, protein: protein, carbs: carbs, fat: fat)
    }
}
