import AppKit
import SwiftUI
import CursorRingCore
import OSLog

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = ApplicationModel()
    private lazy var ring = RingController(model: model)
    private let pointer = PointerObserver()
    private let shortcut = GlobalShortcut()
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var registeredPreset: Int?
    private let logger = Logger(subsystem: "org.example.CursorRingShowcase", category: "Lifecycle")
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMenu()
        model.preview = { [weak self] in self?.showRing() }
        model.openSettings = { [weak self] in self?.showSettings() }
        model.onChange = { [weak self] in self?.applySettings() }
        pointer.shouldRecognize = { [weak self] in self?.ring.isVisible == false }
        pointer.onCircle = { [weak self] in self?.showRing() }
        shortcut.onPress = { [weak self] in
            guard let self else { return }
            self.pointer.reset()
            self.ring.toggle()
        }
        model.monitoringAvailable = pointer.start()
        applySettings()
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in MainActor.assumeIsolated { self?.model.refreshRunning() }
            })
        }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.ring.dismiss(); self?.pointer.reset() } })
        logger.info("CursorRing started; pointer monitor available: \(self.model.monitoringAvailable)")
        if !UserDefaults.standard.bool(forKey: "hasOpenedSettings") || CommandLine.arguments.contains("--settings") {
            showSettings()
            UserDefaults.standard.set(true, forKey: "hasOpenedSettings")
        }
        if CommandLine.arguments.contains("--preview") { showRing() }
    }
    private func setupMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem?.button?.image = NSImage(systemSymbolName: "circle.dotted.circle", accessibilityDescription: "CursorRing")
        statusItem?.button?.toolTip = "CursorRing — your apps, within reach"
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Ring", action: #selector(menuShowRing), keyEquivalent: "")
        menu.addItem(withTitle: "Settings…", action: #selector(menuSettings), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit CursorRing", action: #selector(quit), keyEquivalent: "q")
        for item in menu.items { item.target = self }
        statusItem?.menu = menu
    }
    private func applySettings() {
        ring.dismiss()
        pointer.enabled = model.preferences.gestureEnabled
        pointer.sensitivity = model.preferences.sensitivity
        if registeredPreset != model.preferences.shortcut {
            model.shortcutAvailable = shortcut.register(preset: model.preferences.shortcut)
            registeredPreset = model.shortcutAvailable ? model.preferences.shortcut : nil
            if !model.shortcutAvailable { logger.error("Global shortcut could not be registered") }
        }
    }
    private func showRing() { pointer.reset(); ring.show() }
    @objc private func menuShowRing() { showRing() }
    @objc private func menuSettings() { showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
    func showSettings() {
        ring.dismiss()
        if settingsWindow == nil {
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 600, height: 680),
                styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            window.title = "CursorRing Settings"; window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: SettingsView(model: model))
            window.center(); settingsWindow = window
        }
        model.refreshRunning()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings(); return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        ring.dismiss(); pointer.stop(); shortcut.unregister()
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }
}

if CommandLine.arguments.contains("--diagnose") {
    let apps = Preferences().favorites.map { app -> [String: String] in
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID)
        return ["app": app.name, "bundleID": app.bundleID, "path": url?.path ?? "MISSING"]
    }
    let data = try JSONSerialization.data(withJSONObject: apps, options: [.prettyPrinted, .sortedKeys])
    print(String(decoding: data, as: UTF8.self))
} else {
    MainActor.assumeIsolated {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
