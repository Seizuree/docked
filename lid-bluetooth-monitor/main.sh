#!/bin/bash
# Turns Bluetooth off before the Mac sleeps, and back on only once the lid is open, so the
# brief DarkWakes of a closed MacBook cannot grab a headset.
# Without arguments it runs sleepwatcher, which calls it back with "sleep" and "wake".
PATH="$PATH:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/local/sbin:/usr/sbin"
state="$HOME/.local/state/lid-bluetooth-monitor"
mkdir -p "$state"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') | $1"; }

lid_open() { ioreg -r -k AppleClamshellState -d 1 | grep -q '"AppleClamshellState" = No'; }

case "${1:-}" in
sleep)
    # Already off: keep the marker, since a DarkWake going back to sleep also lands here.
    [ "$(blueutil --power)" = 1 ] || exit 0
    touch "$state/restore"
    if blueutil --power 0; then log "sleep: bluetooth off"; else log "sleep: bluetooth off FAILED"; fi
    ;;
wake)
    [ -e "$state/restore" ] || exit 0
    # In the background so sleepwatcher is not blocked; lockf keeps it to one waiter.
    lockf -s -t 0 "$state/lock" "$0" wait-for-lid &
    ;;
wait-for-lid)
    # A DarkWake may be the only wake event sent, so wait here until the lid opens.
    until lid_open; do sleep 2; done
    if blueutil --power 1; then
        rm -f "$state/restore"
        log "lid open: bluetooth on"
    else
        log "lid open: bluetooth on FAILED"
    fi
    ;;
*)
    # Picks up a restore left pending by a restart.
    "$0" wake
    exec sleepwatcher -s "\"$0\" sleep" -w "\"$0\" wake"
    ;;
esac
