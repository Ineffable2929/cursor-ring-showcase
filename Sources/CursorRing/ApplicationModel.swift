import AppKit
import SwiftUI
import UniformTypeIdentifiers
import OSLog
import CursorRingCore

@MainActor
final class ApplicationModel: ObservableObject {
    @Published var preferences: Preferences {
        didSet {
            do { try store.save(preferences) }
            catch { errorMessage = "Your settings couldn’t be saved. \(error.localizedDescription)" }
            onChange?()
        }
    }
    @Published var runningIDs: Set<String> = []
    @Published var errorMessage: String?
    @Published var monitoringAvailable = true
    @Published var shortcutAvailable = true
    @Published var hoveredAppID: String?
    var onChange: (() -> Void)?
    var preview: (() -> Void)?
    var openSettings: (() -> Void)?
    private let store: PreferenceStore
    private var icons: [String: NSImage] = [:]
    private let logger = Logger(subsystem: "org.example.CursorRingShowcase", category: "Applications")

    init(store: PreferenceStore = PreferenceStore()) {
        self.store = store
        self.preferences = store.load()
        refreshRunning()
    }
    func url(for app: FavoriteApp) -> URL? {
        if !app.bundleID.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) { return url }
        let url = URL(fileURLWithPath: app.path)
        return Bundle(url: url) != nil ? url : nil
    }
    func icon(for app: FavoriteApp) -> NSImage {
        if let image = icons[app.id] { return image }
        let image = url(for: app).map { NSWorkspace.shared.icon(forFile: $0.path) }
            ?? NSImage(systemSymbolName: "app.dashed", accessibilityDescription: "App unavailable")!
        icons[app.id] = image
        return image
    }
    func refreshRunning() {
        runningIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    }
    func launch(_ app: FavoriteApp) {
        guard let url = url(for: app) else {
            errorMessage = "\(app.name) couldn’t be found. Remove it from the ring and add it again from Applications."
            openSettings?()
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] _, error in
            guard let error else { return }
            Task { @MainActor in
                self?.logger.error("Application launch failed: \(error.localizedDescription, privacy: .private)")
                self?.errorMessage = "Couldn’t open \(app.name). \(error.localizedDescription)"
                self?.openSettings?()
            }
        }
    }
    func chooseApps() {
        let picker = NSOpenPanel()
        picker.title = "Choose apps for your ring"
        picker.prompt = "Add to Ring"
        picker.directoryURL = URL(fileURLWithPath: "/Applications")
        picker.allowedContentTypes = [.applicationBundle]
        picker.canChooseDirectories = false
        picker.canChooseFiles = true
        picker.allowsMultipleSelection = true
        guard picker.runModal() == .OK else { return }
        var next = preferences
        var added = 0, duplicates = 0
        for url in picker.urls {
            guard url.pathExtension.lowercased() == "app", let bundle = Bundle(url: url),
                  bundle.executableURL != nil else { continue }
            let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            let app = FavoriteApp(bundleID: bundle.bundleIdentifier ?? "", name: name, path: url.path)
            if next.favorites.contains(where: { $0.id == app.id || $0.path == app.path }) {
                duplicates += 1
            } else if next.add(app) { added += 1 }
        }
        preferences = next
        if added == 0 && duplicates > 0 { errorMessage = "Those apps are already in your ring." }
        else if added + duplicates < picker.urls.count {
            errorMessage = "The ring holds up to 12 apps. Remove an app to make room for another."
        }
    }
    func remove(_ app: FavoriteApp) { preferences.remove(id: app.id) }
    func move(_ app: FavoriteApp, to index: Int) { preferences.move(id: app.id, to: index) }
    func move(from offsets: IndexSet, to destination: Int) {
        preferences.favorites.move(fromOffsets: offsets, toOffset: destination)
    }
}
