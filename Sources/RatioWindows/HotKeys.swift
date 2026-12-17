import Carbon.HIToolbox
import Foundation

/// System-wide keyboard shortcuts through Carbon's RegisterEventHotKey.
/// It is old, but it is still what most Mac utilities use, and it needs no extra permission.
@MainActor
final class HotKeys {
    struct Shortcut {
        let keyCode: Int
        let modifiers: Int // Carbon flags: controlKey, optionKey, shiftKey, cmdKey
    }

    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1
    private(set) var failed: [String] = []

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            guard status == noErr else { return status }
            let center = Unmanaged<HotKeys>.fromOpaque(userData).takeUnretainedValue()
            let id = hotKeyID.id
            Task { @MainActor in center.fire(id) }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    /// Returns false if another app already owns the shortcut.
    @discardableResult
    func register(_ name: String, _ shortcut: Shortcut, handler: @escaping () -> Void) -> Bool {
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x5257_494E), id: id) // "RWIN"
        let status = RegisterEventHotKey(UInt32(shortcut.keyCode), UInt32(shortcut.modifiers), hotKeyID,
                                         GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            failed.append(name)
            return false
        }
        refs.append(ref)
        handlers[id] = handler
        return true
    }

    private func fire(_ id: UInt32) {
        handlers[id]?()
    }
}
