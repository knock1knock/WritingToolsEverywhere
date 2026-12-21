import Foundation

enum AppLanguage: String, CaseIterable {
    case system = "system"
    case english = "en"
    case german = "de"

    var resolvedIsGerman: Bool {
        switch self {
        case .english: return false
        case .german: return true
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return preferred.hasPrefix("de")
        }
    }

    func menuDisplayTitle(isGerman: Bool) -> String {
        switch self {
        case .system:
            return isGerman ? "Automatisch (Systemsprache)" : "Automatic (System)"
        case .english:
            return "English"
        case .german:
            return "Deutsch"
        }
    }
}

struct L10n {
    static var isGerman: Bool {
        AppSettings.shared.language.resolvedIsGerman
    }

    // Window & Editor
    static var windowTitle: String {
        isGerman ? "Apple Schreibtools" : "Apple Writing Tools"
    }
    static func sourceAppPrefix(_ appName: String) -> String {
        isGerman ? "· aus \(appName)" : "· from \(appName)"
    }
    static var statusLocal: String {
        isGerman ? "Lokal" : "On-Device"
    }
    static var statusCopied: String {
        isGerman ? "Kopiert ✓" : "Copied ✓"
    }
    static var statusActive: String {
        isGerman ? "Schreibtools aktiv…" : "Writing Tools active…"
    }
    static var btnWritingTools: String {
        isGerman ? "✨ Schreibtools" : "✨ Writing Tools"
    }
    static var tipWritingTools: String {
        isGerman ? "Apple Schreibtools auf den Text anwenden" : "Open Apple Writing Tools for this text"
    }
    static var btnClipboard: String {
        isGerman ? "Zwischenablage" : "Clipboard"
    }
    static var tipClipboard: String {
        isGerman ? "Aktuelle Zwischenablage in den Editor laden" : "Load current clipboard into editor"
    }
    static var axBannerText: String {
        isGerman
            ? "Für automatisches Kopieren & Einfügen in jeder App bitte „Bedienungshilfen“ einmalig erlauben."
            : "Enable Accessibility access once to auto-copy and paste across every app."
    }
    static var btnEnableAX: String {
        isGerman ? "Aktivieren…" : "Enable…"
    }
    static var footerHint: String {
        isGerman
            ? "Tipp: Rechtsklick oder ✨ Schreibtools · Esc schließt"
            : "Tip: Right-click or ✨ Writing Tools · Esc closes"
    }
    static var btnCancel: String {
        isGerman ? "Abbrechen" : "Cancel"
    }
    static var btnCopy: String {
        isGerman ? "Kopieren" : "Copy"
    }
    static func btnApply(trusted: Bool) -> String {
        if trusted {
            return isGerman ? "Übernehmen (⌘↩)" : "Apply (⌘↩)"
        } else {
            return isGerman ? "Kopieren & Schließen (⌘↩)" : "Copy & Close (⌘↩)"
        }
    }

    // Fallback app names
    static var fallbackCurrentApp: String {
        isGerman ? "Aktuelle App" : "Current App"
    }
    static var fallbackService: String {
        isGerman ? "Dienst" : "Service"
    }
    static var fallbackDirectInput: String {
        isGerman ? "Direkteingabe" : "Direct Input"
    }

    // Menu Bar
    static func statusTooltip(trusted: Bool) -> String {
        if isGerman {
            return trusted
                ? "Writing Tools Everywhere (Aktiv)"
                : "Writing Tools Everywhere (Bedienungshilfen empfohlen)"
        } else {
            return trusted
                ? "Writing Tools Everywhere (Active)"
                : "Writing Tools Everywhere (Accessibility recommended)"
        }
    }
    static func menuHeader(trusted: Bool) -> String {
        if isGerman {
            return trusted ? "Writing Tools Everywhere · Aktiv" : "Writing Tools Everywhere · Eingeschränkt"
        } else {
            return trusted ? "Writing Tools Everywhere · Active" : "Writing Tools Everywhere · Limited"
        }
    }
    static var menuEnableAX: String {
        isGerman
            ? "⚠️ Bedienungshilfen für alle Apps aktivieren…"
            : "⚠️ Enable Accessibility for all apps…"
    }
    static var menuOpenWindow: String {
        isGerman ? "Schreibtools-Fenster öffnen" : "Open Writing Tools Window"
    }
    static func menuShortcutSummary(trusted: Bool, shortLabel: String) -> String {
        if isGerman {
            return trusted
                ? "Smart-Kurzbefehl: \(shortLabel)  |  Fenster: ⌃⌥⇧W"
                : "Nativ-Kurzbefehl: \(shortLabel)  |  Fenster: ⌃⌥⇧W"
        } else {
            return trusted
                ? "Smart Shortcut: \(shortLabel)  |  Window: ⌃⌥⇧W"
                : "Native Shortcut: \(shortLabel)  |  Window: ⌃⌥⇧W"
        }
    }
    static var menuChooseShortcut: String {
        isGerman ? "Kurzbefehl wählen" : "Choose Shortcut"
    }
    static func menuBehavior(shortLabel: String) -> String {
        isGerman ? "Verhalten von \(shortLabel)" : "Behavior for \(shortLabel)"
    }
    static var modeAutoTitle: String {
        isGerman
            ? "Automatisch (Inline wenn möglich, sonst Fenster)"
            : "Automatic (Inline when supported, else window)"
    }
    static var modeFloatingTitle: String {
        isGerman
            ? "Immer schwebendes Schreibtools-Fenster öffnen"
            : "Always open floating Writing Tools window"
    }
    static var menuAutoTriggerWT: String {
        isGerman
            ? "Schreibtools-Menü im Fenster sofort öffnen"
            : "Auto-open Writing Tools popover in window"
    }
    static var menuLanguage: String {
        isGerman ? "Sprache / Language" : "Language / Sprache"
    }
    static var menuLaunchAtLogin: String {
        isGerman ? "Bei Anmeldung starten" : "Launch at Login"
    }
    static var menuKeyboardSettings: String {
        isGerman
            ? "Systemeinstellungen → Tastaturkurzbefehle…"
            : "System Settings → Keyboard Shortcuts…"
    }
    static var menuQuit: String {
        isGerman ? "Beenden" : "Quit"
    }

    // Application Main Menu
    static var mainCloseWindow: String { isGerman ? "Fenster schließen" : "Close Window" }
    static var mainEdit: String { isGerman ? "Bearbeiten" : "Edit" }
    static var mainUndo: String { isGerman ? "Widerrufen" : "Undo" }
    static var mainRedo: String { isGerman ? "Wiederholen" : "Redo" }
    static var mainCut: String { isGerman ? "Ausschneiden" : "Cut" }
    static var mainCopy: String { isGerman ? "Kopieren" : "Copy" }
    static var mainPaste: String { isGerman ? "Einsetzen" : "Paste" }
    static var mainSelectAll: String { isGerman ? "Alles auswählen" : "Select All" }
    static var mainShowWT: String { isGerman ? "Schreibtools anzeigen" : "Show Writing Tools" }
}
