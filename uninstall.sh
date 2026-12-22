#!/bin/bash
# Usage: ./uninstall.sh [agent...]   (no arguments removes every agent; logs and Homebrew tools are kept)
set -euo pipefail
cd "$(dirname "$0")"

[ $# -gt 0 ] || set -- external-mouse-monitor lid-bluetooth-monitor network-link-monitor

for agent in "$@"; do
    name=$(echo "$agent" | tr '-' ' ' | awk '{for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2)} 1')
    label="com.user.$agent"
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/$label.plist" "$HOME/.local/bin/$name"
    rm -rf "$HOME/.local/state/$agent"
    echo "removed $name"
done
