import Foundation

public struct FavoriteApp: Codable, Identifiable, Equatable, Sendable {
    public var bundleID: String
    public var name: String
    public var path: String
    public var id: String { bundleID.isEmpty ? path : bundleID }
    public init(bundleID: String, name: String, path: String) {
        self.bundleID = bundleID; self.name = name; self.path = path
    }
}

public struct Preferences: Codable, Equatable {
    public var favorites: [FavoriteApp] = [
        FavoriteApp(bundleID: "com.apple.Safari", name: "Safari", path: "/Applications/Safari.app"),
        FavoriteApp(bundleID: "com.apple.finder", name: "Finder", path: "/System/Library/CoreServices/Finder.app"),
        FavoriteApp(bundleID: "com.apple.MobileSMS", name: "Messages", path: "/System/Applications/Messages.app"),
        FavoriteApp(bundleID: "com.apple.iCal", name: "Calendar", path: "/System/Applications/Calendar.app"),
        FavoriteApp(bundleID: "com.apple.mail", name: "Mail", path: "/System/Applications/Mail.app")
    ]
    public var gestureEnabled = true
    public var sensitivity = 0.5
    public var shortcut = 1
    public init() {}
    @discardableResult public mutating func add(_ app: FavoriteApp) -> Bool {
        guard favorites.count < 12, !app.path.isEmpty,
              !favorites.contains(where: { $0.id == app.id || $0.path == app.path }) else { return false }
        favorites.append(app)
        return true
    }
    public mutating func remove(id: String) { favorites.removeAll { $0.id == id } }
    public mutating func move(id: String, to index: Int) {
        guard let source = favorites.firstIndex(where: { $0.id == id }),
              favorites.indices.contains(index) else { return }
        favorites.insert(favorites.remove(at: source), at: index)
    }
    public mutating func sanitize() {
        let existing = favorites
        favorites = []
        for app in existing { _ = add(app) }
        sensitivity = sensitivity.isFinite ? min(1, max(0, sensitivity)) : 0.5
        if !(0...2).contains(shortcut) { shortcut = 1 }
    }
}

public final class PreferenceStore {
    private let defaults: UserDefaults
    private let key = "preferences.v1"
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func load() -> Preferences {
        guard let data = defaults.data(forKey: key),
              var value = try? JSONDecoder().decode(Preferences.self, from: data) else { return Preferences() }
        value.sanitize()
        return value
    }
    public func save(_ preferences: Preferences) throws {
        var value = preferences
        value.sanitize()
        defaults.set(try JSONEncoder().encode(value), forKey: key)
    }
}
