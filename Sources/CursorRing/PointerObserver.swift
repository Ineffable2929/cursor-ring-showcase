import AppKit
import CursorRingCore

@MainActor
final class PointerObserver {
    private var global: Any?
    private var local: Any?
    private var recognizer = CircleRecognizer()
    var enabled = true { didSet { recognizer.reset() } }
    var sensitivity: Double = 0.5 { didSet { recognizer.sensitivity = sensitivity } }
    var shouldRecognize: () -> Bool = { true }
    var onCircle: (() -> Void)?
    func start() -> Bool {
        stop()
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        global = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        local = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
            return event
        }
        return global != nil && local != nil
    }
    private func handle(_ event: NSEvent) {
        guard enabled, shouldRecognize(), event.type == .mouseMoved, NSEvent.pressedMouseButtons == 0 else {
            recognizer.reset(); return
        }
        if recognizer.add(NSEvent.mouseLocation, at: ProcessInfo.processInfo.systemUptime) { onCircle?() }
    }
    func reset() { recognizer.reset() }
    func stop() {
        if let global { NSEvent.removeMonitor(global); self.global = nil }
        if let local { NSEvent.removeMonitor(local); self.local = nil }
        recognizer.reset()
    }
}
