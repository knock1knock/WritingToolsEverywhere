#!/bin/zsh
set -euo pipefail

AGENT_DST="$HOME/Library/LaunchAgents/com.local.WritingToolsEverywhere.plist"
DST_APP="/Applications/Writing Tools Everywhere.app"

launchctl bootout "gui/$(id -u)/com.local.WritingToolsEverywhere" 2>/dev/null || true
pkill -x "WritingToolsEverywhere" 2>/dev/null || true
rm -f "$AGENT_DST"
rm -rf "$DST_APP"

# Also clean up legacy naming if present
launchctl bootout "gui/$(id -u)/de.local.SchreibtoolsUeberall" 2>/dev/null || true
pkill -x "SchreibtoolsUeberall" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/de.local.SchreibtoolsUeberall.plist"
rm -rf "/Applications/Schreibtools Überall.app"

/System/Library/CoreServices/pbs -update >/dev/null 2>&1 || true

echo "Writing Tools Everywhere has been removed."
