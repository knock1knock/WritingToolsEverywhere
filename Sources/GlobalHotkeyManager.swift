import Cocoa
import Carbon

final class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()

    private var smartHotKeyRef: EventHotKeyRef?
    private var floatingHotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    var onSmartHotkey: (() -> Void)?
    var onFloatingHotkey: (() -> Void)?

    private let hotKeySignature: OSType = 0x57544557 // 'WTEW'
    private let smartHotkeyID: UInt32 = 1
    private let floatingHotkeyID: UInt32 = 2

    private init() {
        installEventHandler()
    }

    deinit {
        unregisterAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    private func installEventHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let userData = userData, let event = event else { return noErr }
                let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                if status == noErr {
                    DispatchQueue.main.async {
                        if hotKeyID.id == manager.smartHotkeyID {
                            manager.onSmartHotkey?()
                        } else if hotKeyID.id == manager.floatingHotkeyID {
                            manager.onFloatingHotkey?()
                        }
                    }
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )
    }

    /// Registers hotkeys based on whether Accessibility permission is active.
    /// When Accessibility is disabled, leaves the primary preset unbound so macOS native NSUserKeyEquivalents
    /// continues to trigger Writing Tools directly in Cocoa/Chrome apps, while keeping Ctrl+Opt+Shift+W active.
    func updateRegistrations(preset: ShortcutPreset, accessibilityTrusted: Bool) {
        unregisterAll()

        if accessibilityTrusted {
            let smartID = EventHotKeyID(signature: hotKeySignature, id: smartHotkeyID)
            RegisterEventHotKey(
                preset.carbonKeyCode,
                preset.carbonModifiers,
                smartID,
                GetApplicationEventTarget(),
                0,
                &smartHotKeyRef
            )
        }

        // Always register Control+Option+Shift+W as direct floating-window trigger
        let floatingID = EventHotKeyID(signature: hotKeySignature, id: floatingHotkeyID)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_W),
            UInt32(controlKey | optionKey | shiftKey),
            floatingID,
            GetApplicationEventTarget(),
            0,
            &floatingHotKeyRef
        )
    }

    func unregisterAll() {
        if let ref = smartHotKeyRef {
            UnregisterEventHotKey(ref)
            smartHotKeyRef = nil
        }
        if let ref = floatingHotKeyRef {
            UnregisterEventHotKey(ref)
            floatingHotKeyRef = nil
        }
    }
}
