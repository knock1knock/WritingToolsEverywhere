#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Writing Tools Everywhere.app"
SRC_APP="$ROOT_DIR/build/$APP_NAME"
DST_APP="/Applications/$APP_NAME"
AGENT_SRC="$ROOT_DIR/Resources/com.local.WritingToolsEverywhere.plist"
AGENT_DST="$HOME/Library/LaunchAgents/com.local.WritingToolsEverywhere.plist"

if [ ! -d "$SRC_APP" ]; then
  echo "App bundle missing at $SRC_APP" >&2
  exit 1
fi

# Clean up earlier naming if present
launchctl bootout "gui/$(id -u)/de.local.SchreibtoolsUeberall" 2>/dev/null || true
pkill -x "SchreibtoolsUeberall" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/de.local.SchreibtoolsUeberall.plist"
rm -rf "/Applications/Schreibtools Überall.app"

pkill -x "WritingToolsEverywhere" 2>/dev/null || true

rm -rf "$DST_APP"
ditto "$SRC_APP" "$DST_APP"

defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "Schreibtools anzeigen" '^$w'
defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "Show Writing Tools" '^$w'

mkdir -p "$HOME/Library/LaunchAgents"
cp "$AGENT_SRC" "$AGENT_DST"

/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DST_APP"
/System/Library/CoreServices/pbs -flush >/dev/null 2>&1 || true
/System/Library/CoreServices/pbs -update >/dev/null 2>&1 || true

launchctl bootout "gui/$(id -u)/com.local.WritingToolsEverywhere" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$AGENT_DST" 2>/dev/null || open -a "$DST_APP"

echo "Installation complete."
