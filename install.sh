#!/bin/bash
# Usage: ./install.sh [agent...]   (no arguments installs every agent)
# Builds (Swift) or copies (bash) each agent into ~/.local/bin and (re)loads it as a per-user LaunchAgent.
set -euo pipefail
cd "$(dirname "$0")"

[ $# -gt 0 ] || set -- external-mouse-monitor lid-bluetooth-monitor network-link-monitor

BIN="$HOME/.local/bin"
AGENTS="$HOME/Library/LaunchAgents"
DOMAIN="gui/$(id -u)"
mkdir -p "$BIN" "$AGENTS" "$HOME/Library/Logs"

for agent in "$@"; do
    [ -f "$agent/launchd.plist" ] || { echo "unknown agent: $agent" >&2; exit 64; }
    name=$(echo "$agent" | tr '-' ' ' | awk '{for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2)} 1')
    label="com.user.$agent"
    plist="$AGENTS/$label.plist"

    echo "==> $name"
    if [ -f "$agent/main.swift" ]; then
        swiftc -O "$agent/main.swift" -o "$BIN/$name"
    else
        for tool in blueutil sleepwatcher; do
            brew list "$tool" >/dev/null 2>&1 || brew install "$tool"
        done
        install -m 755 "$agent/main.sh" "$BIN/$name"
    fi
    sed "s|__HOME__|$HOME|g" "$agent/launchd.plist" > "$plist"
    plutil -lint -s "$plist"
    launchctl bootout "$DOMAIN/$label" 2>/dev/null || true
    # bootout can return before the old agent is gone, and bootstrap then fails with error 5.
    for _ in {1..50}; do launchctl print "$DOMAIN/$label" >/dev/null 2>&1 || break; sleep 0.1; done
    launchctl bootstrap "$DOMAIN" "$plist"
    echo "    running as $label, log: ~/Library/Logs/$name.log"
done
