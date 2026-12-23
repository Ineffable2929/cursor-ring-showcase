import AppKit
import Carbon
import OSLog

@MainActor
final class GlobalShortcut {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var onPress: (() -> Void)?
    func register(preset: Int) -> Bool {
        unregister()
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        let install = InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let data, let event else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard status == noErr, identifier.signature == 0x4352494E, identifier.id == 1 else {
                return OSStatus(eventNotHandledErr)
            }
            let owner = Unmanaged<GlobalShortcut>.fromOpaque(data).takeUnretainedValue()
            MainActor.assumeIsolated {
                Logger(subsystem: "org.example.CursorRingShowcase", category: "Shortcut").info("Global shortcut invoked")
                owner.onPress?()
            }
            return noErr
        }, 1, &eventType, pointer, &handler)
        guard install == noErr else { return false }
        let key = preset == 1 ? UInt32(kVK_ANSI_R) : UInt32(kVK_Space)
        let modifiers = preset == 2 ? UInt32(cmdKey | shiftKey) : UInt32(controlKey | optionKey)
        let identifier = EventHotKeyID(signature: 0x4352494E, id: 1)
        let status = RegisterEventHotKey(key, modifiers, identifier, GetApplicationEventTarget(), 0, &hotKey)
        if status != noErr { unregister(); return false }
        return true
    }
    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey); self.hotKey = nil }
        if let handler { RemoveEventHandler(handler); self.handler = nil }
    }
}
