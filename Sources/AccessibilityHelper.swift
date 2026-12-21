import Cocoa
import Carbon
import ApplicationServices

final class AccessibilityHelper {
    static let shared = AccessibilityHelper()

    /// Apps whose main editor canvas does not reliably support inline AppKit Writing Tools,
    /// even if AppKit auto-inserts a menu entry under Edit -> Writing Tools.
    private let nonInlineBundleIdentifiers: Set<String> = [
        "org.mozilla.firefox",
        "org.mozilla.nightly",
        "com.microsoft.VSCode",
        "com.microsoft.VSCodeInsiders",
        "com.google.antigravity",
        "com.google.antigravity-ide",
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "com.mitchellh.ghostty",
        "com.github.wez.wezterm",
        "com.hnc.Discord",
        "Mattermost.Desktop",
        "com.tinyspeck.slackmacgap",
        "com.microsoft.Excel",
        "com.microsoft.Powerpoint",
        "com.microsoft.Word",
        "com.adobe.Photoshop",
        "com.goodnotesapp.x",
        "com.itimeteo.webssh",
        "org.blenderfoundation.blender",
        "net.scribus.Scribus",
        "md.obsidian"
    ]

    private let writingToolsMenuTitles: Set<String> = [
        "Schreibtools anzeigen",
        "Show Writing Tools"
    ]

    private let writingToolsSubmenuTitles: Set<String> = [
        "Schreibtools",
        "Writing Tools"
    ]

    private let editMenuTitles: Set<String> = [
        "Bearbeiten",
        "Edit"
    ]

    var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    func requestAccessibilityPrompt() -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openKeyboardShortcutsSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Tries to trigger the native inline "Schreibtools anzeigen" / "Show Writing Tools" menu item
    /// in the frontmost application if it is genuinely supported and enabled.
    func tryTriggerNativeInlineWritingTools(for app: NSRunningApplication) -> Bool {
        guard isTrusted else { return false }
        if let bundleID = app.bundleIdentifier, nonInlineBundleIdentifiers.contains(bundleID) {
            return false
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.25)

        var menuBarRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXMenuBarAttribute as CFString, &menuBarRef) == .success,
              let menuBar = menuBarRef else {
            return false
        }

        let menuBarAX = menuBar as! AXUIElement
        guard let topItems = copyChildren(menuBarAX) else { return false }

        // Prioritize Edit / Bearbeiten menu, then scan first few top-level menus if needed
        let orderedMenus = topItems.sorted { lhs, rhs in
            let lTitle = copyStringAttribute(lhs, kAXTitleAttribute as CFString) ?? ""
            let rTitle = copyStringAttribute(rhs, kAXTitleAttribute as CFString) ?? ""
            let lIsEdit = editMenuTitles.contains(lTitle)
            let rIsEdit = editMenuTitles.contains(rTitle)
            return lIsEdit && !rIsEdit
        }

        for menuBarItem in orderedMenus.prefix(6) {
            guard let itemTitle = copyStringAttribute(menuBarItem, kAXTitleAttribute as CFString),
                  editMenuTitles.contains(itemTitle) else {
                continue
            }
            if let wtActionItem = findWritingToolsMenuItem(inMenuBarItem: menuBarItem) {
                if isElementEnabled(wtActionItem) {
                    let pressResult = AXUIElementPerformAction(wtActionItem, kAXPressAction as CFString)
                    if pressResult == .success {
                        return true
                    }
                }
                return false
            }
        }

        return false
    }

    private func findWritingToolsMenuItem(inMenuBarItem menuBarItem: AXUIElement) -> AXUIElement? {
        guard let subMenus = copyChildren(menuBarItem) else { return nil }
        for menu in subMenus {
            guard let items = copyChildren(menu) else { continue }
            for item in items {
                let title = copyStringAttribute(item, kAXTitleAttribute as CFString) ?? ""
                if writingToolsMenuTitles.contains(title) {
                    return item
                }
                if writingToolsSubmenuTitles.contains(title), let subChildren = copyChildren(item) {
                    for subMenu in subChildren {
                        guard let subItems = copyChildren(subMenu) else { continue }
                        for subItem in subItems {
                            let subTitle = copyStringAttribute(subItem, kAXTitleAttribute as CFString) ?? ""
                            if writingToolsMenuTitles.contains(subTitle) {
                                return subItem
                            }
                        }
                    }
                }
            }
        }
        return nil
    }

    /// Captures selected text from the frontmost application after waiting briefly for hotkey modifiers to release.
    func captureSelectionAsync(from app: NSRunningApplication?, completion: @escaping (CapturedContext) -> Void) {
        let appName = app?.localizedName ?? L10n.fallbackCurrentApp

        guard isTrusted else {
            completion(CapturedContext(sourceApp: app, sourceAppName: appName, text: "", hadSelection: false))
            return
        }

        waitForModifiersRelease(maxWaitSeconds: 0.45) { [weak self] in
            guard let self = self else { return }
            let result = self.performCopyCapture(sourceApp: app, appName: appName)
            completion(result)
        }
    }

    private func performCopyCapture(sourceApp: NSRunningApplication?, appName: String) -> CapturedContext {
        let pasteboard = NSPasteboard.general
        let savedSnapshot = snapshotPasteboard(pasteboard)
        let beforeCount = pasteboard.changeCount

        postCommandKey(keyCode: CGKeyCode(kVK_ANSI_C))

        // Poll up to 220ms for clipboard update
        var copiedText: String?
        let deadline = Date().addingTimeInterval(0.22)
        while Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.012))
            if pasteboard.changeCount != beforeCount {
                copiedText = pasteboard.string(forType: .string)
                break
            }
        }

        if let text = copiedText, !text.isEmpty {
            restorePasteboard(pasteboard, snapshot: savedSnapshot)
            return CapturedContext(sourceApp: sourceApp, sourceAppName: appName, text: text, hadSelection: true)
        }

        // Fallback: try AXSelectedText directly if app didn't respond to Cmd+C
        if let app = sourceApp, let axText = readAXSelectedText(for: app), !axText.isEmpty {
            return CapturedContext(sourceApp: sourceApp, sourceAppName: appName, text: axText, hadSelection: true)
        }

        return CapturedContext(sourceApp: sourceApp, sourceAppName: appName, text: "", hadSelection: false)
    }

    /// Pastes replacement text back into the source app while cleanly preserving the user's prior clipboard.
    func pasteBack(text: String, to targetApp: NSRunningApplication?) {
        let pasteboard = NSPasteboard.general
        let savedSnapshot = snapshotPasteboard(pasteboard)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        if let targetApp = targetApp {
            if #available(macOS 14.0, *) {
                targetApp.activate(options: [])
            } else {
                targetApp.activate(options: [.activateIgnoringOtherApps])
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.postCommandKey(keyCode: CGKeyCode(kVK_ANSI_V))

            // Give the target app (especially Electron / browsers) enough time to read clipboard before restoring
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                self?.restorePasteboard(pasteboard, snapshot: savedSnapshot)
            }
        }
    }

    private func readAXSelectedText(for app: NSRunningApplication) -> String? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.2)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focused = focusedRef else {
            return nil
        }
        return copyStringAttribute(focused as! AXUIElement, kAXSelectedTextAttribute as CFString)
    }

    private func waitForModifiersRelease(maxWaitSeconds: TimeInterval, completion: @escaping () -> Void) {
        let start = Date()
        func poll() {
            let flags = CGEventSource.flagsState(.hidSystemState)
            let holdingModifiers = flags.contains(.maskControl) || flags.contains(.maskShift) || flags.contains(.maskAlternate)
            if !holdingModifiers || Date().timeIntervalSince(start) >= maxWaitSeconds {
                completion()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) {
                    poll()
                }
            }
        }
        poll()
    }

    private func postCommandKey(keyCode: CGKeyCode) {
        let source = CGEventSource(stateID: .privateState)
        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    // MARK: - Pasteboard Snapshot / Restore

    private struct PasteboardItemSnapshot {
        let entries: [(NSPasteboard.PasteboardType, Data)]
    }

    private func snapshotPasteboard(_ pasteboard: NSPasteboard) -> [PasteboardItemSnapshot] {
        guard let items = pasteboard.pasteboardItems else { return [] }
        let maxBytesPerEntry = 5 * 1024 * 1024
        var result: [PasteboardItemSnapshot] = []
        for item in items {
            var entries: [(NSPasteboard.PasteboardType, Data)] = []
            for type in item.types {
                // Skip promised file types that could stall on lazy evaluation
                if type.rawValue.contains("promised") { continue }
                if let data = item.data(forType: type), data.count <= maxBytesPerEntry {
                    entries.append((type, data))
                }
            }
            if !entries.isEmpty {
                result.append(PasteboardItemSnapshot(entries: entries))
            }
        }
        return result
    }

    private func restorePasteboard(_ pasteboard: NSPasteboard, snapshot: [PasteboardItemSnapshot]) {
        guard !snapshot.isEmpty else { return }
        pasteboard.clearContents()
        var newItems: [NSPasteboardItem] = []
        for snap in snapshot {
            let pbItem = NSPasteboardItem()
            for (type, data) in snap.entries {
                pbItem.setData(data, forType: type)
            }
            newItems.append(pbItem)
        }
        pasteboard.writeObjects(newItems)
    }

    // MARK: - AX Helpers

    private func copyChildren(_ element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value)
        guard err == .success, let children = value as? [AXUIElement] else { return nil }
        return children
    }

    private func copyStringAttribute(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard err == .success else { return nil }
        return value as? String
    }

    private func isElementEnabled(_ element: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXEnabledAttribute as CFString, &value)
        guard err == .success, let num = value as? NSNumber else { return false }
        return num.boolValue
    }
}
