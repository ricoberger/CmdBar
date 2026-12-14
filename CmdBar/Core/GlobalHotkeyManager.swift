import Carbon.HIToolbox
import Foundation

/// Registers one or more system-wide global hotkeys via Carbon's RegisterEventHotKey.
final class GlobalHotkeyManager {
    private struct Registration {
        let ref: EventHotKeyRef
        let handler: () -> Void
        let onRelease: (() -> Void)?
    }

    private var registrations: [UInt32: Registration] = [:]
    private var eventHandlerRef: EventHandlerRef?

    private static let signature: OSType = 0x434D_4442 // 'CMDB'

    init() {
        installEventHandler()
    }

    deinit {
        unregisterAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    @discardableResult
    func register(
        id: UInt32,
        hotkey: HotkeyCombo,
        onRelease: (() -> Void)? = nil,
        handler: @escaping () -> Void
    ) -> Bool {
        unregister(id: id)

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        guard status == noErr, let ref else {
            return false
        }

        registrations[id] = Registration(ref: ref, handler: handler, onRelease: onRelease)
        return true
    }

    func unregister(id: UInt32) {
        if let existing = registrations.removeValue(forKey: id) {
            UnregisterEventHotKey(existing.ref)
        }
    }

    func unregisterAll() {
        for (_, reg) in registrations {
            UnregisterEventHotKey(reg.ref)
        }
        registrations.removeAll()
    }

    private func handleHotKey(id: UInt32, isRelease: Bool) {
        if isRelease {
            registrations[id]?.onRelease?()
        } else {
            registrations[id]?.handler()
        }
    }

    private func installEventHandler() {
        var eventTypes = [
            EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            ),
            EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyReleased)
            )
        ]

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, eventRef, userData in
            guard let eventRef, let userData else { return noErr }

            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )

            guard status == noErr,
                  hotKeyID.signature == GlobalHotkeyManager.signature
            else {
                return noErr
            }

            let id = hotKeyID.id
            let isRelease = GetEventKind(eventRef) == UInt32(kEventHotKeyReleased)
            let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                manager.handleHotKey(id: id, isRelease: isRelease)
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            eventTypes.count,
            &eventTypes,
            userData,
            &eventHandlerRef
        )
    }
}
