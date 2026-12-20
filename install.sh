#!/bin/bash
# Usage: ./install.sh [agent...]   (no arguments installs every agent)
# Builds each agent into ~/.local/bin and (re)loads it as a per-user LaunchAgent.
set -euo pipefail
cd "$(dirname "$0")"

[ $# -gt 0 ] || set -- external-mouse-monitor network-link-monitor

BIN="$HOME/.local/bin"
AGENTS="$HOME/Library/LaunchAgents"
DOMAIN="gui/$(id -u)"
mkdir -p "$BIN" "$AGENTS" "$HOME/Library/Logs"

for agent in "$@"; do
    [ -f "$agent/main.swift" ] || { echo "unknown agent: $agent" >&2; exit 64; }
    name=$(echo "$agent" | tr '-' ' ' | awk '{for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2)} 1')
    label="com.user.$agent"
    plist="$AGENTS/$label.plist"

    echo "==> $name"
    swiftc -O "$agent/main.swift" -o "$BIN/$name"
    sed "s|__HOME__|$HOME|g" "$agent/launchd.plist" > "$plist"
    plutil -lint -s "$plist"
    launchctl bootout "$DOMAIN/$label" 2>/dev/null || true
    launchctl bootstrap "$DOMAIN" "$plist"
    echo "    running as $label, log: ~/Library/Logs/$name.log"
done
