import Cocoa
import Carbon

enum ShortcutPreset: String, CaseIterable {
    case ctrlShiftW = "ctrl_shift_w"
    case ctrlShiftS = "ctrl_shift_s"
    case ctrlShiftE = "ctrl_shift_e"
    case ctrlCmdW   = "ctrl_cmd_w"

    var displayTitle: String {
        switch self {
        case .ctrlShiftW: return "⌃⇧W (Control + Shift + W)"
        case .ctrlShiftS: return "⌃⇧S (Control + Shift + S)"
        case .ctrlShiftE: return "⌃⇧E (Control + Shift + E)"
        case .ctrlCmdW:   return "⌃⌘W (Control + Command + W)"
        }
    }

    var shortLabel: String {
        switch self {
        case .ctrlShiftW: return "⌃⇧W"
        case .ctrlShiftS: return "⌃⇧S"
        case .ctrlShiftE: return "⌃⇧E"
        case .ctrlCmdW:   return "⌃⌘W"
        }
    }

    var carbonKeyCode: UInt32 {
        switch self {
        case .ctrlShiftW, .ctrlCmdW: return UInt32(kVK_ANSI_W)
        case .ctrlShiftS: return UInt32(kVK_ANSI_S)
        case .ctrlShiftE: return UInt32(kVK_ANSI_E)
        }
    }

    var carbonModifiers: UInt32 {
        switch self {
        case .ctrlShiftW, .ctrlShiftS, .ctrlShiftE:
            return UInt32(controlKey | shiftKey)
        case .ctrlCmdW:
            return UInt32(controlKey | cmdKey)
        }
    }

    var nsUserKeyEquivalent: String {
        switch self {
        case .ctrlShiftW: return "^$w"
        case .ctrlShiftS: return "^$s"
        case .ctrlShiftE: return "^$e"
        case .ctrlCmdW:   return "^@w"
        }
    }
}

enum HotkeyBehaviorMode: String, CaseIterable {
    case auto = "auto"
    case alwaysFloating = "always_floating"

    var displayTitle: String {
        switch self {
        case .auto:
            return L10n.modeAutoTitle
        case .alwaysFloating:
            return L10n.modeFloatingTitle
        }
    }
}

final class AppSettings {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard
    private let presetKey = "shortcutPreset"
    private let modeKey = "hotkeyBehaviorMode"
    private let autoTriggerKey = "autoTriggerWritingTools"
    private let promptedAXKey = "didPromptAccessibilityOnce"
    private let languageKey = "appLanguage"

    var language: AppLanguage {
        get {
            guard let raw = defaults.string(forKey: languageKey),
                  let val = AppLanguage(rawValue: raw) else {
                return .system
            }
            return val
        }
        set {
            defaults.set(newValue.rawValue, forKey: languageKey)
        }
    }

    var shortcutPreset: ShortcutPreset {
        get {
            guard let raw = defaults.string(forKey: presetKey),
                  let val = ShortcutPreset(rawValue: raw) else {
                return .ctrlShiftW
            }
            return val
        }
        set {
            defaults.set(newValue.rawValue, forKey: presetKey)
            syncGlobalMenuKeyEquivalents(for: newValue)
        }
    }

    var behaviorMode: HotkeyBehaviorMode {
        get {
            guard let raw = defaults.string(forKey: modeKey),
                  let val = HotkeyBehaviorMode(rawValue: raw) else {
                return .auto
            }
            return val
        }
        set {
            defaults.set(newValue.rawValue, forKey: modeKey)
        }
    }

    var autoTriggerWritingTools: Bool {
        get {
            if defaults.object(forKey: autoTriggerKey) == nil { return true }
            return defaults.bool(forKey: autoTriggerKey)
        }
        set {
            defaults.set(newValue, forKey: autoTriggerKey)
        }
    }

    var didPromptAccessibilityOnce: Bool {
        get { defaults.bool(forKey: promptedAXKey) }
        set { defaults.set(newValue, forKey: promptedAXKey) }
    }

    /// Updates NSGlobalDomain NSUserKeyEquivalents for native "Schreibtools anzeigen" and "Show Writing Tools".
    func syncGlobalMenuKeyEquivalents(for preset: ShortcutPreset) {
        let keyEq = preset.nsUserKeyEquivalent
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        task.arguments = ["write", "NSGlobalDomain", "NSUserKeyEquivalents", "-dict-add", "Schreibtools anzeigen", keyEq]
        try? task.run()
        task.waitUntilExit()

        let taskEn = Process()
        taskEn.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        taskEn.arguments = ["write", "NSGlobalDomain", "NSUserKeyEquivalents", "-dict-add", "Show Writing Tools", keyEq]
        try? taskEn.run()
        taskEn.waitUntilExit()
    }
}

struct CapturedContext {
    let sourceApp: NSRunningApplication?
    let sourceAppName: String
    let text: String
    let hadSelection: Bool
}
