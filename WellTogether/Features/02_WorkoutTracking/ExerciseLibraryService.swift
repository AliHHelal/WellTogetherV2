import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ExerciseLibraryService — the Online Exercise Library.                    │
// │ OWNER: Amjad Hussain (additional feature: exercise API)                  │
// │                                                                          │
// │ wger.de is a free, open exercise database. Searching needs no key and no │
// │ account. Texts and pictures are Creative Commons, so the author is       │
// │ always shown with the exercise (`Exercise.credit`).                      │
// └──────────────────────────────────────────────────────────────────────────┘

protocol ExerciseSearching: Sendable {
    func search(_ text: String, muscleGroup: MuscleGroup?) async throws -> [Exercise]
}

/// Searches wger.de, a free online exercise database.
struct WgerExerciseService: ExerciseSearching {
    /// Finds exercises by name, muscle group or both.
    func search(_ text: String, muscleGroup: MuscleGroup?) async throws -> [Exercise] {
        guard let url = Self.url(text: text, muscleGroup: muscleGroup) else { throw OnlineSearchError.unavailable }
        return Self.exercises(from: try await OnlineRequest.get(WgerPage.self, from: url))
    }

    /// Builds the search address. It asks for English exercises only.
    static func url(text: String, muscleGroup: MuscleGroup?) -> URL? {
        var parts = URLComponents(string: "https://wger.de/api/v2/exerciseinfo/")
        var items = [URLQueryItem(name: "limit", value: "40"), URLQueryItem(name: "language__code", value: "en")]
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !words.isEmpty { items.append(URLQueryItem(name: "name__search", value: words)) }
        if let muscleGroup { items.append(URLQueryItem(name: "category", value: String(categoryID(of: muscleGroup)))) }
        parts?.queryItems = items
        return parts?.url
    }

    /// Exercises without English instructions are left out; those with a picture come first.
    static func exercises(from page: WgerPage) -> [Exercise] {
        let all = page.results.compactMap(\.exercise)
        return all.filter { $0.imageURL != nil } + all.filter { $0.imageURL == nil }
    }

    // wger's own numbers for its categories.
    private static func categoryID(of group: MuscleGroup) -> Int {
        switch group {
        case .chest: return 11
        case .back: return 12
        case .legs: return 9
        case .shoulders: return 13
        case .arms: return 8
        case .core: return 10
        case .fullBody: return 15   // "Cardio"
        }
    }
}

// MARK: - What wger sends

struct WgerPage: Decodable, Sendable {
    let results: [WgerExercise]
}

/// One exercise the way wger sends it.
struct WgerExercise: Decodable, Sendable {
    struct Named: Decodable, Sendable { let id: Int }
    struct License: Decodable, Sendable { let short_name: String? }
    struct Translation: Decodable, Sendable { let language: Int; let name: String; let description: String? }
    /// One picture of the exercise.
    struct Picture: Decodable, Sendable {
        struct Sizes: Decodable, Sendable { let medium: String? }
        let image: String
        let thumbnails: Sizes?
        let is_main: Bool?
        let license_author: String?
    }

    let id: Int
    let category: Named
    let equipment: [Named]
    let license: License?
    let license_author: String?
    let images: [Picture]
    let translations: [Translation]

    /// Turns it into the app's own Exercise. nil when the name or the steps are missing.
    var exercise: Exercise? {
        guard let english = translations.first(where: { $0.language == 2 }) else { return nil }
        let name = english.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let steps = HTMLText.steps(from: english.description ?? "")
        guard !name.isEmpty, !steps.isEmpty else { return nil }

        let picture = images.first { $0.is_main == true } ?? images.first
        return Exercise(id: "\(Exercise.onlinePrefix)\(id)", name: name, muscleGroup: muscleGroup, equipment: mainEquipment,
                        level: .beginner, steps: steps,
                        imageURL: (picture?.thumbnails?.medium ?? picture?.image).flatMap { URL(string: $0) },
                        credit: credit(pictureAuthor: picture?.license_author))
    }

    /// Changes wger's category number into the app's muscle group.
    private var muscleGroup: MuscleGroup {
        switch category.id {
        case 11: return .chest
        case 12: return .back
        case 9, 14: return .legs
        case 13: return .shoulders
        case 8: return .arms
        case 10: return .core
        default: return .fullBody
        }
    }

    /// Changes wger's equipment numbers into the app's equipment.
    private var mainEquipment: Equipment {
        let ids = Set(equipment.map(\.id))
        if !ids.isDisjoint(with: [1, 2]) { return .barbell }
        if ids.contains(3) { return .dumbbells }
        if ids.contains(10) { return .kettlebell }
        if ids.contains(11) { return .bands }
        return ids.contains(12) ? .machines : .bodyweight
    }

    /// Names the authors and the licence, which the Creative Commons licence asks for.
    private func credit(pictureAuthor: String?) -> String {
        let authors = [license_author, pictureAuthor]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let names = authors.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let license = license?.short_name.map { ", \($0)" } ?? ""
        return names.isEmpty ? "From wger.de\(license)" : "From wger.de, by \(names.joined(separator: " and "))\(license)"
    }
}

/// wger's instructions are small pieces of HTML.
enum HTMLText {
    /// Turns wger's HTML text into a list of plain steps.
    static func steps(from html: String) -> [String] {
        var text = html.replacingOccurrences(of: "(?i)</(li|p|div|h[1-6])>|<br ?/?>", with: "\n", options: .regularExpression)
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (code, character) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"),
                                  ("&rsquo;", "’"), ("&amp;", "&"), ("\u{FFFD}", " ")] {
            text = text.replacingOccurrences(of: code, with: character)
        }
        var lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        // One long paragraph is hard to follow while exercising: one sentence per step.
        if lines.count == 1, lines[0].count > 120 {
            lines = lines[0].replacingOccurrences(of: "(?<=[.!?]) +(?=[A-Z])", with: "\n", options: .regularExpression)
                .components(separatedBy: "\n")
        }
        return Array(lines.prefix(10))
    }
}
