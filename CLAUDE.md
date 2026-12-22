# docked

Per-user macOS LaunchAgents that react to desk peripherals. This is a public repo; `README.md`
covers what each agent does for users.

## WHAT

- One directory per agent: `main.swift` or `main.sh` (the whole program) plus `launchd.plist`, a template
  in which `install.sh` replaces `__HOME__` with `$HOME`.
- No Swift package and no dependencies: each Swift file is built alone with `swiftc` against system
  frameworks. The exception is Lid Bluetooth Monitor, a bash script on top of Homebrew's
  `blueutil` and `sleepwatcher`, which `install.sh` installs.
- `install.sh` derives everything from the directory name: label `com.user.<dir>`, and binary
  `~/.local/bin/<Title Case Name>` (with spaces, deliberately), which also names the log in `~/Library/Logs/`.
- Adding an agent: a new directory with both files, then add it to the default list in
  `install.sh:7` and `uninstall.sh:6`.

## WHY (intentional, do not "fix")

- **Event-driven only.** IOKit match/terminate notifications and SCDynamicStore keys. Never
  poll, and never use launchd `WatchPaths`; `man launchd.plist` calls it race-prone, and it
  replaced an earlier bash version for that reason.
- **No privacy permissions.** External Mouse Monitor reads the IOKit registry and never opens
  an HID device, so it needs no Input Monitoring. Keep it that way.
- `open -g -j` launches LinearMouse hidden; without `-j` its settings window pops up.
- Mouse removal waits 3 s and quits LinearMouse only when no external mouse remains, which rides
  out wake-from-sleep re-enumeration. One physical mouse can appear as several HID devices.
- Thunderbolt ports (`en1`, `en2`) report type Ethernet; they are excluded by their IOKit parent
  `AppleThunderboltIPPort`, not by name.
- The internet check is a TCP connect pinned to `.wiredEthernet`, not ICMP, so a working Wi-Fi
  route cannot make a dead cable look online.
- Stats is restarted with SIGTERM, not a graceful quit, which could save its old value over ours.
- Lid Bluetooth Monitor is bash by choice; do not port it to Swift. It switches off on sleep, not on
  lid close, so a Bluetooth mouse keeps working with the lid closed on an external display. Its
  2 s lid check is the one exception to "never poll": it runs only while a restore is pending.
- Network Link Monitor's own Wi-Fi toggles fire new link events: `evaluate()` must stay
  idempotent, and runs are serialised by the `pending` flag in `trigger()`.

## HOW

- Typecheck: `swiftc -typecheck <agent>/main.swift`, or `bash -n <agent>/main.sh`
- Build and reload: `./install.sh [agent]`. Re-run it after every edit; launchd keeps the old binary.
- Status: `launchctl print gui/$(id -u)/com.user.<agent>`
- There is no test suite. Verify by plugging and unplugging the real device and reading the log.
  Say which behaviours were not physically tested.
- Public repo: never commit absolute home paths, logs, IP addresses, serial numbers or MAC
  addresses. Commits use the GitHub noreply email.
