import Carbon
import Foundation

final class HotkeyManager {
    enum HotkeyID: UInt32 {
        case quick = 1
        case edit = 2
    }

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [HotkeyID: EventHotKeyRef] = [:]
    private let signature: OSType = 0x4C534352 // 'LSCR'

    var onQuick: (() -> Void)?
    var onEdit: (() -> Void)?

    init() {
        installHandler()
    }

    deinit {
        unregisterAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    private func installHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetEventDispatcherTarget(),
            { (_, event, userData) -> OSStatus in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr else { return err }
                manager.handle(id: hotKeyID.id)
                return noErr
            },
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )
        if status != noErr {
            NSLog("LinScreen: failed to install hotkey handler (\(status))")
        }
    }

    private func handle(id: UInt32) {
        guard let hotkeyID = HotkeyID(rawValue: id) else { return }
        DispatchQueue.main.async { [weak self] in
            switch hotkeyID {
            case .quick:
                self?.onQuick?()
            case .edit:
                self?.onEdit?()
            }
        }
    }

    @discardableResult
    func register(shortcut: Shortcut, for id: HotkeyID) -> Bool {
        unregister(id)
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: signature, id: id.rawValue)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let hotKeyRef {
            hotKeyRefs[id] = hotKeyRef
            return true
        }
        NSLog("LinScreen: failed to register hotkey \(shortcut.displayString) (\(status))")
        return false
    }

    func unregister(_ id: HotkeyID) {
        if let ref = hotKeyRefs.removeValue(forKey: id) {
            UnregisterEventHotKey(ref)
        }
    }

    func unregisterAll() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }
}
