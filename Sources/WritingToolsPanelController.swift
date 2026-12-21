import Cocoa

final class WritingToolsTextView: NSTextView {
    var onCommitShortcut: (() -> Void)?
    var onCancelShortcut: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // Cmd + Return -> apply and paste back
        if flags == .command && (event.keyCode == 36 || event.keyCode == 76) {
            onCommitShortcut?()
            return
        }

        // Esc -> if Apple Writing Tools popover is active, let NSTextView dismiss it first; otherwise close window
        if event.keyCode == 53 {
            if self.isWritingToolsActive {
                super.keyDown(with: event)
                return
            }
            onCancelShortcut?()
            return
        }

        super.keyDown(with: event)
    }
}

final class WritingToolsPanelController: NSObject, NSWindowDelegate, NSTextViewDelegate {
    private var panel: NSPanel!
    private var textView: WritingToolsTextView!
    private var titleLabel: NSTextField!
    private var sourceLabel: NSTextField!
    private var statusBadge: NSTextField!
    private var openWTBtn: NSButton!
    private var pasteClipBtn: NSButton!
    private var axBanner: NSView!
    private var axLabel: NSTextField!
    private var axButton: NSButton!
    private var axBannerHeightConstraint: NSLayoutConstraint!
    private var hintLabel: NSTextField!
    private var cancelBtn: NSButton!
    private var copyBtn: NSButton!
    private var applyButton: NSButton!

    private var currentContext: CapturedContext?
    private var isWritingToolsOpen = false

    override init() {
        super.init()
        buildPanel()
    }

    private func buildPanel() {
        let rect = NSRect(x: 0, y: 0, width: 620, height: 390)
        panel = NSPanel(
            contentRect: rect,
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = L10n.windowTitle
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width: 480, height: 300)
        panel.delegate = self

        let rootEffect = NSVisualEffectView(frame: rect)
        rootEffect.material = .hudWindow
        rootEffect.state = .active
        rootEffect.blendingMode = .behindWindow
        panel.contentView = rootEffect

        // Header bar
        let headerStack = NSStackView()
        headerStack.orientation = .horizontal
        headerStack.alignment = .centerY
        headerStack.spacing = 8
        headerStack.translatesAutoresizingMaskIntoConstraints = false

        let iconView = NSImageView()
        if let sparkImg = NSImage(systemSymbolName: "apple.intelligence", accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil) {
            let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            iconView.image = sparkImg.withSymbolConfiguration(config)
            iconView.contentTintColor = .controlAccentColor
        }
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel = NSTextField(labelWithString: L10n.windowTitle)
        titleLabel.font = NSFont.systemFont(ofSize: 13.5, weight: .semibold)

        sourceLabel = NSTextField(labelWithString: "")
        sourceLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        sourceLabel.textColor = .secondaryLabelColor

        statusBadge = NSTextField(labelWithString: L10n.statusLocal)
        statusBadge.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        statusBadge.textColor = .secondaryLabelColor

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        openWTBtn = NSButton(title: L10n.btnWritingTools, target: self, action: #selector(triggerWritingToolsAction))
        openWTBtn.bezelStyle = .rounded
        openWTBtn.controlSize = .small
        openWTBtn.toolTip = L10n.tipWritingTools

        pasteClipBtn = NSButton(title: L10n.btnClipboard, target: self, action: #selector(loadClipboardAction))
        pasteClipBtn.bezelStyle = .rounded
        pasteClipBtn.controlSize = .small
        pasteClipBtn.toolTip = L10n.tipClipboard

        headerStack.addArrangedSubview(iconView)
        headerStack.addArrangedSubview(titleLabel)
        headerStack.addArrangedSubview(sourceLabel)
        headerStack.addArrangedSubview(spacer)
        headerStack.addArrangedSubview(statusBadge)
        headerStack.addArrangedSubview(pasteClipBtn)
        headerStack.addArrangedSubview(openWTBtn)

        // Accessibility info banner (collapsed when AX is trusted)
        axBanner = NSView()
        axBanner.isHidden = true
        axBanner.wantsLayer = true
        axBanner.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.14).cgColor
        axBanner.layer?.cornerRadius = 8
        axBanner.translatesAutoresizingMaskIntoConstraints = false

        axLabel = NSTextField(labelWithString: L10n.axBannerText)
        axLabel.font = NSFont.systemFont(ofSize: 11.5)
        axLabel.lineBreakMode = .byTruncatingTail
        axLabel.translatesAutoresizingMaskIntoConstraints = false

        axButton = NSButton(title: L10n.btnEnableAX, target: self, action: #selector(openAXSettingsAction))
        axButton.bezelStyle = .rounded
        axButton.controlSize = .small
        axButton.translatesAutoresizingMaskIntoConstraints = false

        axBanner.addSubview(axLabel)
        axBanner.addSubview(axButton)

        // Native NSTextView with full Apple Writing Tools support
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = NSColor.textBackgroundColor.withAlphaComponent(0.82)
        scrollView.wantsLayer = true
        scrollView.layer?.cornerRadius = 10
        scrollView.layer?.borderWidth = 0.5
        scrollView.layer?.borderColor = NSColor.separatorColor.cgColor
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        textView = WritingToolsTextView(frame: NSRect(x: 0, y: 0, width: 580, height: 240))
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: 580, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 12, height: 12)
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.font = NSFont.systemFont(ofSize: 14, weight: .regular)
        textView.drawsBackground = false
        textView.writingToolsBehavior = .complete
        textView.allowedWritingToolsResultOptions = [.plainText, .richText, .list, .table]
        textView.delegate = self

        textView.onCommitShortcut = { [weak self] in
            self?.applyAndPasteAction()
        }
        textView.onCancelShortcut = { [weak self] in
            self?.cancelAndCloseAction()
        }

        scrollView.documentView = textView

        // Footer bar
        let footerStack = NSStackView()
        footerStack.orientation = .horizontal
        footerStack.alignment = .centerY
        footerStack.spacing = 8
        footerStack.translatesAutoresizingMaskIntoConstraints = false

        hintLabel = NSTextField(labelWithString: L10n.footerHint)
        hintLabel.font = NSFont.systemFont(ofSize: 11.5)
        hintLabel.textColor = .secondaryLabelColor

        let footerSpacer = NSView()
        footerSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        cancelBtn = NSButton(title: L10n.btnCancel, target: self, action: #selector(cancelAndCloseAction))
        cancelBtn.bezelStyle = .rounded

        copyBtn = NSButton(title: L10n.btnCopy, target: self, action: #selector(copyResultAction))
        copyBtn.bezelStyle = .rounded

        applyButton = NSButton(title: L10n.btnApply(trusted: AccessibilityHelper.shared.isTrusted), target: self, action: #selector(applyAndPasteAction))
        applyButton.bezelStyle = .rounded
        applyButton.keyEquivalent = "\r"
        applyButton.keyEquivalentModifierMask = [.command]

        footerStack.addArrangedSubview(hintLabel)
        footerStack.addArrangedSubview(footerSpacer)
        footerStack.addArrangedSubview(cancelBtn)
        footerStack.addArrangedSubview(copyBtn)
        footerStack.addArrangedSubview(applyButton)

        rootEffect.addSubview(headerStack)
        rootEffect.addSubview(axBanner)
        rootEffect.addSubview(scrollView)
        rootEffect.addSubview(footerStack)

        axBannerHeightConstraint = axBanner.heightAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: rootEffect.topAnchor, constant: 14),
            headerStack.leadingAnchor.constraint(equalTo: rootEffect.leadingAnchor, constant: 16),
            headerStack.trailingAnchor.constraint(equalTo: rootEffect.trailingAnchor, constant: -16),

            axBanner.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 8),
            axBanner.leadingAnchor.constraint(equalTo: rootEffect.leadingAnchor, constant: 16),
            axBanner.trailingAnchor.constraint(equalTo: rootEffect.trailingAnchor, constant: -16),
            axBannerHeightConstraint,

            axLabel.leadingAnchor.constraint(equalTo: axBanner.leadingAnchor, constant: 10),
            axLabel.centerYAnchor.constraint(equalTo: axBanner.centerYAnchor),
            axLabel.trailingAnchor.constraint(lessThanOrEqualTo: axButton.leadingAnchor, constant: -8),

            axButton.trailingAnchor.constraint(equalTo: axBanner.trailingAnchor, constant: -8),
            axButton.centerYAnchor.constraint(equalTo: axBanner.centerYAnchor),

            scrollView.topAnchor.constraint(equalTo: axBanner.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: rootEffect.leadingAnchor, constant: 16),
            scrollView.trailingAnchor.constraint(equalTo: rootEffect.trailingAnchor, constant: -16),
            scrollView.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -12),

            footerStack.leadingAnchor.constraint(equalTo: rootEffect.leadingAnchor, constant: 16),
            footerStack.trailingAnchor.constraint(equalTo: rootEffect.trailingAnchor, constant: -16),
            footerStack.bottomAnchor.constraint(equalTo: rootEffect.bottomAnchor, constant: -14)
        ])
    }

    func refreshLocalization() {
        panel.title = L10n.windowTitle
        titleLabel.stringValue = L10n.windowTitle
        if let appName = currentContext?.sourceAppName {
            sourceLabel.stringValue = L10n.sourceAppPrefix(appName)
        }
        statusBadge.stringValue = isWritingToolsOpen ? L10n.statusActive : L10n.statusLocal
        openWTBtn.title = L10n.btnWritingTools
        openWTBtn.toolTip = L10n.tipWritingTools
        pasteClipBtn.title = L10n.btnClipboard
        pasteClipBtn.toolTip = L10n.tipClipboard
        axLabel.stringValue = L10n.axBannerText
        axButton.title = L10n.btnEnableAX
        hintLabel.stringValue = L10n.footerHint
        cancelBtn.title = L10n.btnCancel
        copyBtn.title = L10n.btnCopy
        applyButton.title = L10n.btnApply(trusted: AccessibilityHelper.shared.isTrusted)
    }

    func present(with context: CapturedContext, autoOpenWritingTools: Bool) {
        self.currentContext = context
        self.isWritingToolsOpen = false

        refreshLocalization()
        sourceLabel.stringValue = L10n.sourceAppPrefix(context.sourceAppName)
        updateAccessibilityBanner()

        textView.string = context.text
        textView.undoManager?.removeAllActions()

        if !panel.isVisible {
            centerPanelNearScreenCenter()
        }

        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }

        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(textView)

        let length = (textView.string as NSString).length
        if length > 0 {
            textView.setSelectedRange(NSRange(location: 0, length: length))
        } else {
            textView.setSelectedRange(NSRange(location: 0, length: 0))
        }

        if autoOpenWritingTools && (context.hadSelection || length > 0) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                guard let self = self, self.panel.isVisible else { return }
                self.triggerWritingToolsAction()
            }
        }
    }

    func updateAccessibilityBanner() {
        let trusted = AccessibilityHelper.shared.isTrusted
        axBanner.isHidden = trusted
        axBannerHeightConstraint.constant = trusted ? 0 : 36
        applyButton.isEnabled = true
        applyButton.title = L10n.btnApply(trusted: trusted)
    }

    private func centerPanelNearScreenCenter() {
        let mouseLoc = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) }) ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            let x = frame.midX - panel.frame.width / 2
            let y = frame.midY - panel.frame.height / 2 + 40
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            panel.center()
        }
    }

    @objc func triggerWritingToolsAction() {
        panel.makeFirstResponder(textView)
        let length = (textView.string as NSString).length
        if length > 0 && textView.selectedRange().length == 0 {
            textView.setSelectedRange(NSRange(location: 0, length: length))
        }
        NSApp.sendAction(#selector(NSResponder.showWritingTools(_:)), to: textView, from: nil)
    }

    @objc private func loadClipboardAction() {
        if let str = NSPasteboard.general.string(forType: .string), !str.isEmpty {
            textView.string = str
            let len = (str as NSString).length
            textView.setSelectedRange(NSRange(location: 0, length: len))
            panel.makeFirstResponder(textView)
        }
    }

    @objc private func openAXSettingsAction() {
        AccessibilityHelper.shared.requestAccessibilityPrompt()
        AccessibilityHelper.shared.openAccessibilitySettings()
    }

    @objc private func copyResultAction() {
        let result = textView.string
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(result, forType: .string)
        statusBadge.stringValue = L10n.statusCopied
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.statusBadge.stringValue = L10n.statusLocal
        }
    }

    @objc private func applyAndPasteAction() {
        let result = textView.string
        let targetApp = currentContext?.sourceApp

        panel.orderOut(nil)

        guard !result.isEmpty else {
            if let targetApp = targetApp, targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                if #available(macOS 14.0, *) {
                    targetApp.activate(options: [])
                } else {
                    targetApp.activate(options: [.activateIgnoringOtherApps])
                }
            }
            return
        }

        if AccessibilityHelper.shared.isTrusted, let targetApp = targetApp,
           targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            AccessibilityHelper.shared.pasteBack(text: result, to: targetApp)
        } else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(result, forType: .string)
            if let targetApp = targetApp, targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                if #available(macOS 14.0, *) {
                    targetApp.activate(options: [])
                } else {
                    targetApp.activate(options: [.activateIgnoringOtherApps])
                }
            }
        }
    }

    @objc private func cancelAndCloseAction() {
        let targetApp = currentContext?.sourceApp
        panel.orderOut(nil)
        if let targetApp = targetApp, targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            if #available(macOS 14.0, *) {
                targetApp.activate(options: [])
            } else {
                targetApp.activate(options: [.activateIgnoringOtherApps])
            }
        }
    }

    // MARK: - NSTextViewDelegate (Writing Tools lifecycle)

    func textViewWritingToolsWillBegin(_ textView: NSTextView) {
        isWritingToolsOpen = true
        statusBadge.stringValue = L10n.statusActive
    }

    func textViewWritingToolsDidEnd(_ textView: NSTextView) {
        isWritingToolsOpen = false
        statusBadge.stringValue = L10n.statusLocal
    }

    func windowWillClose(_ notification: Notification) {
        if let targetApp = currentContext?.sourceApp,
           targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            if #available(macOS 14.0, *) {
                targetApp.activate(options: [])
            } else {
                targetApp.activate(options: [.activateIgnoringOtherApps])
            }
        }
    }
}
