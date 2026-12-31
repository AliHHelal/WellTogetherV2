import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ CloudDatabase — the few database operations the app needs.               │
// │ SHARED (Sprint 5, Ali). `FirestoreDatabase` is the real one.             │
// │                                                                          │
// │ Everything above this file is plain Swift: no feature imports Firebase.  │
// │ Callbacks always arrive on the main thread.                              │
// └──────────────────────────────────────────────────────────────────────────┘

/// One document. Dates inside `data` are `Date`.
struct CloudDocument {
    let id: String
    let data: [String: Any]
}

/// One answer from the database, and whether it came from the phone's own copy.
struct CloudSnapshot {
    var documents: [CloudDocument]
    /// True while the phone is offline or the first answer from the server has not arrived yet.
    var isFromCache: Bool
}

/// A collection (with optional filters) or a single document.
struct CloudQuery {
    /// The conditions a search can use.
    enum Filter {
        case equal(String, Any)
        case arrayContains(String, Any)
    }

    var path: String
    var filters: [Filter] = []
    /// Protects the free plan's daily read limit.
    var limit: Int = 300

    /// Document paths have an even number of parts ("users/abc"), collections an odd number.
    var isDocument: Bool { path.split(separator: "/").count % 2 == 0 }
}

/// Values the server fills in. Use them inside the `data` of a write.
enum CloudValue {
    case serverTime
    case addToArray([String])
    case removeFromArray([String])
    case deleteField
}

/// One change to a document: save, update or delete.
enum CloudWrite {
    /// Creates or replaces the whole document.
    case set(String, [String: Any])
    /// Changes only these fields. Fails if the document does not exist. "comments.abc" changes one entry of a map.
    case update(String, [String: Any])
    case delete(String)

    /// The address of the document that this change is for.
    var path: String {
        switch self {
        case .set(let path, _), .update(let path, _), .delete(let path): return path
        }
    }
}

protocol CloudListener: AnyObject {
    func stop()
}

/// What the app needs from a database. Firestore is the real one, and tests use one in memory.
protocol CloudDatabase: AnyObject {
    /// All writes succeed or none do. Works offline: the change shows at once and is sent later.
    func commit(_ writes: [CloudWrite], completion: @escaping (Error?) -> Void)
    func listen(_ query: CloudQuery,
                onChange: @escaping (CloudSnapshot) -> Void,
                onError: @escaping (Error) -> Void) -> CloudListener
    func fetch(_ query: CloudQuery, completion: @escaping (Result<[CloudDocument], Error>) -> Void)
}

/// Async versions of the calls above, for code that must wait for the result.
extension CloudDatabase {
    /// Waits for the server. Only use it where the next step needs the result (sign up, delete account).
    func commit(_ writes: [CloudWrite]) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            commit(writes) { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }

    /// The ids of the documents that match, and one document's decoded value, for async code.
    func fetchIDs(_ query: CloudQuery) async throws -> [String] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[String], Error>) in
            fetch(query) { continuation.resume(with: $0.map { $0.map(\.id) }) }
        }
    }

    /// Reads one document and turns it into a Swift type. nil when it does not exist.
    func fetchValue<T: Decodable & Sendable>(_ type: T.Type, at path: String) async throws -> T? {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<T?, Error>) in
            fetch(CloudQuery(path: path)) { result in
                continuation.resume(with: result.map { documents in
                    documents.first.flatMap { CloudCoder.decode(type, from: $0.data) }
                })
            }
        }
    }
}

// MARK: - Codable <-> document fields

/// Turns the app's Codable models into document fields and back. Dates stay real dates in the database.
enum CloudCoder {
    private static let dateTag = "\u{1}date:"

    /// Turns a Swift value into Firestore fields. Dates are marked so they are saved as real dates.
    static func encode<T: Encodable>(_ value: T) -> [String: Any]? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(tag(date))
        }
        guard let data = try? encoder.encode(value),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return object.mapValues(untagged)
    }

    /// Turns Firestore fields back into a Swift value. nil when the fields do not fit.
    static func decode<T: Decodable>(_ type: T.Type, from fields: [String: Any]) -> T? {
        guard let object = tagged(fields), JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            guard let date = date(from: text) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a date"))
            }
            return date
        }
        return try? decoder.decode(type, from: data)
    }

    private static func tag(_ date: Date) -> String {
        dateTag + String(format: "%.6f", date.timeIntervalSince1970)
    }

    /// Reads a marked date. nil for any other text.
    private static func date(from text: String) -> Date? {
        guard text.hasPrefix(dateTag) else { return nil }
        return Double(text.dropFirst(dateTag.count)).map { Date(timeIntervalSince1970: $0) }
    }

    /// Replaces every marked date with a real one, also inside lists and maps.
    private static func untagged(_ value: Any) -> Any {
        if let text = value as? String { return date(from: text) ?? text }
        if let list = value as? [Any] { return list.map(untagged) }
        if let map = value as? [String: Any] { return map.mapValues(untagged) }
        return value
    }

    /// nil for a value JSON can't hold; that field is then left out.
    private static func tagged(_ value: Any) -> Any? {
        switch value {
        case let date as Date: return tag(date)
        case let list as [Any]: return list.compactMap(tagged)
        case let map as [String: Any]: return map.compactMapValues(tagged)
        case is String, is NSNumber, is Int, is Double, is Bool, is NSNull: return value
        default: return nil
        }
    }
}
