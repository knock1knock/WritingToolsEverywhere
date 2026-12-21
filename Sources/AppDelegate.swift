import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var panelController: WritingToolsPanelController!
    private var trustPollTimer: Timer?
    private var lastTrustedState: Bool = false

    private let launchAgentLabel = "com.local.WritingToolsEverywhere"

    private var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupApplicationMainMenu()
        panelController = WritingToolsPanelController()

        NSApp.servicesProvider = self
        NSUpdateDynamicServices()

        setupStatusItem()
        setupHotkeys()

        // Ensure macOS App Shortcuts are synced for native apps
        AppSettings.shared.syncGlobalMenuKeyEquivalents(for: AppSettings.shared.shortcutPreset)

        // Prompt once on first launch if Accessibility is not granted yet
        if !AccessibilityHelper.shared.isTrusted && !AppSettings.shared.didPromptAccessibilityOnce {
            AppSettings.shared.didPromptAccessibilityOnce = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                AccessibilityHelper.shared.requestAccessibilityPrompt()
            }
        }

        startAccessibilityWatcher()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openEmptyFloatingEditor()
        return true
    }

    // MARK: - macOS Service Provider ("Dienste -> Mit Apple Schreibtools öffnen")

    @objc func openWithWritingToolsService(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let text = pboard.string(forType: .string) ?? ""
        let sourceApp = NSWorkspace.shared.frontmostApplication
        let context = CapturedContext(
            sourceApp: sourceApp,
            sourceAppName: sourceApp?.localizedName ?? L10n.fallbackService,
            text: text,
            hadSelection: !text.isEmpty
        )
        DispatchQueue.main.async {
            self.panelController.present(
                with: context,
                autoOpenWritingTools: AppSettings.shared.autoTriggerWritingTools
            )
        }
    }

    // MARK: - Hotkeys

    private func setupHotkeys() {
        lastTrustedState = AccessibilityHelper.shared.isTrusted
        GlobalHotkeyManager.shared.onSmartHotkey = { [weak self] in
            self?.handleSmartHotkey()
        }
        GlobalHotkeyManager.shared.onFloatingHotkey = { [weak self] in
            self?.handleFloatingHotkey()
        }
        GlobalHotkeyManager.shared.updateRegistrations(
            preset: AppSettings.shared.shortcutPreset,
            accessibilityTrusted: lastTrustedState
        )
    }

    private func startAccessibilityWatcher() {
        trustPollTimer?.invalidate()
        trustPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            let current = AccessibilityHelper.shared.isTrusted
            if current != self.lastTrustedState {
                self.lastTrustedState = current
                GlobalHotkeyManager.shared.updateRegistrations(
                    preset: AppSettings.shared.shortcutPreset,
                    accessibilityTrusted: current
                )
                self.panelController.updateAccessibilityBanner()
                self.updateStatusIcon()
            }
        }
    }

    private func handleSmartHotkey() {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            openEmptyFloatingEditor()
            return
        }

        // If our own floating window is frontmost, just trigger Apple Writing Tools inside it
        if frontApp.bundleIdentifier == Bundle.main.bundleIdentifier {
            panelController.triggerWritingToolsAction()
            return
        }

        if AppSettings.shared.behaviorMode == .auto {
            if AccessibilityHelper.shared.tryTriggerNativeInlineWritingTools(for: frontApp) {
                return
            }
        }

        captureAndPresentFloating(from: frontApp)
    }

    private func handleFloatingHotkey() {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            openEmptyFloatingEditor()
            return
        }
        if frontApp.bundleIdentifier == Bundle.main.bundleIdentifier {
            panelController.triggerWritingToolsAction()
            return
        }
        captureAndPresentFloating(from: frontApp)
    }

    private func captureAndPresentFloating(from app: NSRunningApplication) {
        AccessibilityHelper.shared.captureSelectionAsync(from: app) { [weak self] context in
            self?.panelController.present(
                with: context,
                autoOpenWritingTools: AppSettings.shared.autoTriggerWritingTools
            )
        }
    }

    @objc private func openEmptyFloatingEditor() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let source = (frontApp?.bundleIdentifier == Bundle.main.bundleIdentifier) ? nil : frontApp
        let context = CapturedContext(
            sourceApp: source,
            sourceAppName: source?.localizedName ?? L10n.fallbackDirectInput,
            text: "",
            hadSelection: false
        )
        panelController.present(with: context, autoOpenWritingTools: false)
    }

    // MARK: - Menu Bar UI

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        updateStatusIcon()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    private func updateStatusIcon() {
        guard let button = statusItem.button else { return }
        let symbolName = AccessibilityHelper.shared.isTrusted ? "apple.intelligence" : "sparkles"
        let fallback = NSImage(systemSymbolName: "sparkles", accessibilityDescription: L10n.windowTitle)
        let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: L10n.windowTitle) ?? fallback
        img?.isTemplate = true
        button.image = img
        button.toolTip = L10n.statusTooltip(trusted: AccessibilityHelper.shared.isTrusted)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let preset = AppSettings.shared.shortcutPreset
        let trusted = AccessibilityHelper.shared.isTrusted
        let isGerman = L10n.isGerman

        let header = NSMenuItem(
            title: L10n.menuHeader(trusted: trusted),
            action: nil,
            keyEquivalent: ""
        )
        header.isEnabled = false
        menu.addItem(header)

        if !trusted {
            let axItem = NSMenuItem(
                title: L10n.menuEnableAX,
                action: #selector(requestAXFromMenu),
                keyEquivalent: ""
            )
            axItem.target = self
            menu.addItem(axItem)
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: L10n.menuOpenWindow,
            action: #selector(openEmptyFloatingEditor),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        let infoShortcuts = NSMenuItem(
            title: L10n.menuShortcutSummary(trusted: trusted, shortLabel: preset.shortLabel),
            action: nil,
            keyEquivalent: ""
        )
        infoShortcuts.isEnabled = false
        menu.addItem(infoShortcuts)

        menu.addItem(.separator())

        // Shortcut preset submenu
        let shortcutMenuItem = NSMenuItem(title: L10n.menuChooseShortcut, action: nil, keyEquivalent: "")
        let shortcutSub = NSMenu()
        for option in ShortcutPreset.allCases {
            let item = NSMenuItem(title: option.displayTitle, action: #selector(selectShortcutPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            item.state = (option == preset) ? .on : .off
            shortcutSub.addItem(item)
        }
        shortcutMenuItem.submenu = shortcutSub
        menu.addItem(shortcutMenuItem)

        // Behavior mode submenu
        let modeMenuItem = NSMenuItem(title: L10n.menuBehavior(shortLabel: preset.shortLabel), action: nil, keyEquivalent: "")
        let modeSub = NSMenu()
        let currentMode = AppSettings.shared.behaviorMode
        for mode in HotkeyBehaviorMode.allCases {
            let item = NSMenuItem(title: mode.displayTitle, action: #selector(selectBehaviorMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = (mode == currentMode) ? .on : .off
            modeSub.addItem(item)
        }
        modeMenuItem.submenu = modeSub
        menu.addItem(modeMenuItem)

        // Auto-open Writing Tools popover toggle
        let autoWTItem = NSMenuItem(
            title: L10n.menuAutoTriggerWT,
            action: #selector(toggleAutoWritingTools),
            keyEquivalent: ""
        )
        autoWTItem.target = self
        autoWTItem.state = AppSettings.shared.autoTriggerWritingTools ? .on : .off
        menu.addItem(autoWTItem)

        // Language selector submenu (System / English / Deutsch)
        let langMenuItem = NSMenuItem(title: L10n.menuLanguage, action: nil, keyEquivalent: "")
        let langSub = NSMenu()
        let currentLang = AppSettings.shared.language
        for lang in AppLanguage.allCases {
            let item = NSMenuItem(
                title: lang.menuDisplayTitle(isGerman: isGerman),
                action: #selector(selectLanguage(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = lang.rawValue
            item.state = (lang == currentLang) ? .on : .off
            langSub.addItem(item)
        }
        langMenuItem.submenu = langSub
        menu.addItem(langMenuItem)

        // Launch at login toggle
        let launchItem = NSMenuItem(
            title: L10n.menuLaunchAtLogin,
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchItem.target = self
        launchItem.state = isLaunchAgentEnabled() ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())

        let sysKeyboard = NSMenuItem(
            title: L10n.menuKeyboardSettings,
            action: #selector(openKeyboardSettings),
            keyEquivalent: ""
        )
        sysKeyboard.target = self
        menu.addItem(sysKeyboard)

        let quitItem = NSMenuItem(title: L10n.menuQuit, action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func requestAXFromMenu() {
        AccessibilityHelper.shared.requestAccessibilityPrompt()
        AccessibilityHelper.shared.openAccessibilitySettings()
    }

    @objc private func selectShortcutPreset(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let preset = ShortcutPreset(rawValue: raw) else { return }
        AppSettings.shared.shortcutPreset = preset
        GlobalHotkeyManager.shared.updateRegistrations(
            preset: preset,
            accessibilityTrusted: AccessibilityHelper.shared.isTrusted
        )
    }

    @objc private func selectBehaviorMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = HotkeyBehaviorMode(rawValue: raw) else { return }
        AppSettings.shared.behaviorMode = mode
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let lang = AppLanguage(rawValue: raw) else { return }
        AppSettings.shared.language = lang
        setupApplicationMainMenu()
        panelController.refreshLocalization()
        updateStatusIcon()
    }

    @objc private func toggleAutoWritingTools() {
        AppSettings.shared.autoTriggerWritingTools.toggle()
    }

    @objc private func openKeyboardSettings() {
        AccessibilityHelper.shared.openKeyboardShortcutsSettings()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - LaunchAgent Management

    private func isLaunchAgentEnabled() -> Bool {
        FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    @objc private func toggleLaunchAtLogin() {
        if isLaunchAgentEnabled() {
            try? FileManager.default.removeItem(at: launchAgentURL)
        } else {
            let execPath = Bundle.main.executablePath ?? "/Applications/Writing Tools Everywhere.app/Contents/MacOS/WritingToolsEverywhere"
            let plist: [String: Any] = [
                "Label": launchAgentLabel,
                "ProgramArguments": [execPath],
                "RunAtLoad": true,
                "KeepAlive": false
            ]
            let dir = launchAgentURL.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
                try? data.write(to: launchAgentURL)
            }
        }
    }

    // MARK: - Application Main Menu (enables Cmd+C/V/X/Z/A + native Writing Tools inside floating panel)

    private func setupApplicationMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: L10n.mainCloseWindow, action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L10n.menuQuit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem(title: L10n.mainEdit, action: nil, keyEquivalent: "")
        let editMenu = NSMenu(title: L10n.mainEdit)
        editMenu.automaticallyInsertsWritingToolsItems = true
        editMenu.addItem(withTitle: L10n.mainUndo, action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: L10n.mainRedo, action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L10n.mainCut, action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L10n.mainCopy, action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L10n.mainPaste, action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L10n.mainSelectAll, action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())

        let wtItem = NSMenuItem(title: L10n.mainShowWT, action: #selector(NSResponder.showWritingTools(_:)), keyEquivalent: "w")
        wtItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(wtItem)

        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
