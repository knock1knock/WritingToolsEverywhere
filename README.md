<div align="center">

<img src="docs/images/hero-banner.png" alt="Writing Tools Everywhere — Use Apple's local Writing Tools in every macOS app" width="100%" />

<br /><br />

# Writing Tools Everywhere

**Use Apple's local Apple Intelligence Writing Tools in *every* macOS app with one keyboard shortcut.**

[![macOS 15.2+](https://img.shields.io/badge/macOS-15.2%2B-007AFF?style=flat-square&logo=apple&logoColor=white)](../../releases/latest)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1%2B-6E56CF?style=flat-square&logo=apple&logoColor=white)](../../releases/latest)
[![100% Local](https://img.shields.io/badge/AI-100%25%20On--Device-22C55E?style=flat-square)](#privacy--security)
[![EN / DE UI](https://img.shields.io/badge/UI-English%20%2F%20Deutsch-EC4899?style=flat-square)](#how-it-works)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=flat-square)](LICENSE)

<h3>
  <a href="../../releases/latest">Download DMG</a>
  &nbsp;&middot;&nbsp;
  <a href="#why-this-app-exists">Why This App Exists</a>
  &nbsp;&middot;&nbsp;
  <a href="#how-it-works">How It Works</a>
  &nbsp;&middot;&nbsp;
  <a href="#dmg-installation">DMG Installation</a>
</h3>

</div>

---

## Why This App Exists

Starting with macOS Sequoia (15.1+), **Apple Intelligence Writing Tools** brings fast, on-device AI text tools directly to your Mac — **Proofread**, **Rewrite**, **Friendly / Professional / Concise** tones, **Summarize**, **Key Points**, **Lists**, **Tables**, and **Compose**.

In everyday work, however, there are two big limitations:

1. **No built-in global keyboard shortcut:** By default you have to right-click or navigate `Edit → Writing Tools → Show Writing Tools` (`Bearbeiten → Schreibtools → Schreibtools anzeigen`).
2. **Doesn't work in every app:** Apple's native Writing Tools only appear in text views backed by AppKit (`NSTextView` / `NSTextCheckingClient`) such as Notes, Mail, Safari, Pages, and TextEdit. In many essential desktop apps — **Firefox**, **Visual Studio Code**, **Microsoft Excel / PowerPoint**, **Terminal**, **Discord**, **Goodnotes**, **Google Docs**, or **read-only text** (PDFs, web articles) — the menu item is missing, disabled, or non-functional in the main editor.

**Writing Tools Everywhere** solves both problems cleanly: it is a lightweight native Swift menu bar utility with **no third-party LLM servers and no API keys** — it invokes **Apple's own local Writing Tools** everywhere.

---

## How It Works

<div align="center">
  <img src="docs/images/how-it-works.jpg" alt="macOS Text Routing Workflow: One Shortcut to Inline Writing Tools or Floating Native Editor" width="100%" />
</div>

### Smart Routing Across Every App

| Trigger | Behavior |
| :--- | :--- |
| **`⌃⇧W`** *(Smart Shortcut)* | Automatically checks if the active app supports Apple's native `Edit → Writing Tools → Show Writing Tools` (`Bearbeiten → Schreibtools → Schreibtools anzeigen`). If supported, it triggers **inline Writing Tools** right inside that app. In every other app (Firefox, VS Code, Terminal, Excel, PowerPoint, Discord, Google Docs, PDFs, etc.), it captures your selection, opens a floating native `NSTextView` panel, and automatically triggers Apple's local Writing Tools popover. |
| **`⌃⌥⇧W`** *(Floating Editor)* | Always opens the floating Writing Tools panel directly — great for composing from scratch with **Compose**, summarizing read-only web pages/PDFs, or drafting without modifying your document until ready. |
| **Menu Bar & macOS `Services`** | Available anytime via the menu bar icon (`✨` / Apple Intelligence symbol) or `Right-Click → Services → Open with Apple Writing Tools` (works even without Accessibility permission). |

### Inside the Floating Native Window

<div align="center">
  <img src="docs/images/window-preview.png" alt="Floating Native Apple Writing Tools Editor Preview" width="85%" />
</div>

- **Automatic capture & trigger:** Selected text is loaded automatically and Apple's native Writing Tools popover launches immediately.
- **`⌘↩` (Apply Back):** Closes the window, refocuses your previous app, and pastes the updated text right over your selection (preserving your prior clipboard contents afterward).
- **Copy (`Copy`):** Copies the result to the clipboard — handy when summarizing read-only PDFs, terminal output, or articles.
- **`Esc`:** Dismisses the active Writing Tools popover first; pressing `Esc` again closes the floating window without touching your original text.
- **Selectable UI Language (`English` / `Deutsch` / `Automatic`):** Follows your macOS system language by default and can be switched live anytime under **Language / Sprache** in the menu bar.

---

## DMG Installation

<div align="center">
  <img src="docs/images/dmg-install.png" alt="Drag Writing Tools Everywhere.app into Applications from the DMG" width="85%" />
</div>

1. Download the latest `.dmg` from **[GitHub Releases](../../releases/latest)** and double-click to mount it.
2. Drag **`Writing Tools Everywhere.app`** into **`Applications`**.
3. Launch **Writing Tools Everywhere** from Applications.
4. **First launch (macOS Gatekeeper note):** Because the app is ad-hoc signed without a paid Apple Developer ID certificate, macOS may show a warning on first launch after downloading from the internet:
   - Open **System Settings → Privacy & Security**, scroll down to *"Writing Tools Everywhere"*, and click **Open Anyway**, **or**
   - Run once in Terminal:
     ```zsh
     xattr -cr "/Applications/Writing Tools Everywhere.app"
     ```
5. **Enable Accessibility:** On first launch, macOS prompts for Accessibility access under **System Settings → Privacy & Security → Accessibility**. Enable **Writing Tools Everywhere** so `⌃⇧W` can automatically capture selections and paste edits back into any app.

### Global macOS Menu Shortcuts
The app also keeps macOS `NSGlobalDomain NSUserKeyEquivalents` synced for `"Show Writing Tools"` and `"Schreibtools anzeigen"` (default `⌃⇧W`), so native macOS apps support the shortcut even if the helper isn't running. You can switch presets (`⌃⇧W`, `⌃⇧S`, `⌃⇧E`, `⌃⌘W`), switch UI language (**English** / **Deutsch** / **Automatic**), toggle *Always open floating Writing Tools window*, or toggle *Launch at Login* directly from the menu bar icon.

---

## Requirements

- **Apple Silicon Mac** (M1 or newer)
- **macOS 15.2 (Sequoia)** or newer
- **Apple Intelligence** enabled in System Settings

---

## Privacy & Security

- **100% Apple On-Device Integration:** No external AI providers, API keys, or cloud wrappers — everything runs through AppKit's built-in `NSTextView` and `NSResponder.showWritingTools(_:)`.
- **Zero Network Calls & Zero Telemetry:** The binary makes no outbound network connections.
- **Clipboard-Safe:** Existing clipboard contents are snapshotted before capturing/pasting and automatically restored afterward.

---

## Build From Source & Package DMG

Requires Xcode Command Line Tools (`swiftc`).

```zsh
git clone https://github.com/knock1knock/WritingToolsEverywhere.git
cd WritingToolsEverywhere

# Build app bundle into ./build
./build.sh

# Build and verify compressed DMG installer into ./build
./build_dmg.sh 1.0.0

# Optional: install locally with global shortcuts and LaunchAgent autostart
./install.sh
```

To cleanly uninstall everything (including the LaunchAgent):
```zsh
./uninstall.sh
```

---

## License

MIT License — see [LICENSE](LICENSE).
