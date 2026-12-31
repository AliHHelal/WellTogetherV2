import Foundation

/// Tiny JSON-in-UserDefaults helper used by the stores.
///
/// Online (Firebase configured): the database holds everything, so only `deviceKeys` (small preferences)
/// are kept here, separately for each account.
/// Demo mode (no Firebase config in the build): everything is kept on the device.
enum Persistence {
    /// Set once at launch by `AppModel`.
    static var isOnline = false
    /// Firebase user id of the signed-in person. Keeps one person's preferences away from the next.
    static var accountID: String?

    /// Stores show their sample data only in demo mode.
    static var usesDemoData: Bool { !isOnline }

    private static let deviceKeys: Set<String> = [
        "recommendations.hidden", "recommendations.ratings", "recommendations.sharesTotals",
    ]

    private static let root = "wt."
    private static var prefix: String { isOnline ? "\(root)online.\(accountID ?? "none")." : root }
    private static func isKept(_ key: String) -> Bool { !isOnline || deviceKeys.contains(key) }

    /// Saves a value on the device.
    static func save<T: Encodable>(_ value: T, key: String) {
        guard isKept(key), let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: prefix + key)
    }

    /// Reads a saved value. nil when there is none.
    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard isKept(key), let data = UserDefaults.standard.data(forKey: prefix + key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func remove(key: String) {
        UserDefaults.standard.removeObject(forKey: prefix + key)
    }

    /// Wipes everything saved for this mode / account, except `keys`. Used by Delete Account and the Developer menu.
    static func resetAll(keeping keys: Set<String> = []) {
        let kept = Set(keys.map { prefix + $0 })
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) && !kept.contains(key) {
            defaults.removeObject(forKey: key)
        }
    }
}
