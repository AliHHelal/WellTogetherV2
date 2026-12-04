import Foundation

/// Tiny JSON-in-UserDefaults helper used by stores that should survive app restarts.
/// (Swap for SwiftData / a backend later — only the stores call this.)
enum Persistence {
    private static let prefix = "wt."

    static func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: prefix + key)
    }

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: prefix + key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func remove(key: String) {
        UserDefaults.standard.removeObject(forKey: prefix + key)
    }

    /// Wipes everything this app saved. Used by the Developer menu ("Reset local data").
    static func resetAll() {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
}
