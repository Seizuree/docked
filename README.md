# docked

Small macOS LaunchAgents that react when a MacBook is plugged into its desk setup.
Each is a single file: two in Swift with no dependencies, one in bash using two Homebrew tools.
They wait for system notifications, so they idle at 0% CPU.

| Agent | What it does |
|---|---|
| **External Mouse Monitor** | Launches [LinearMouse](https://linearmouse.app) when an external mouse connects (USB, wireless receiver or Bluetooth), and quits it 3 seconds after the last one is unplugged. The built-in trackpad is ignored. |
| **Lid Bluetooth Monitor** | Turns Bluetooth off when the Mac goes to sleep, and back on once the lid is open, so a closed MacBook waking briefly in the background cannot grab your headset. If Bluetooth was already off, it stays off. If the Mac stays awake with the lid closed (external display), Bluetooth stays on. |
| **Network Link Monitor** | Turns Wi-Fi off once a wired Ethernet connection has working internet, and back on when the cable is unplugged. A cable without internet leaves Wi-Fi alone. If [Stats](https://github.com/exelban/stats) is installed, its network module follows along; Stats restarts briefly when that changes. |

## Requirements

- macOS; tested only on macOS 27 on Apple silicon
- Xcode Command Line Tools: `xcode-select --install`
- LinearMouse, for External Mouse Monitor
- [Homebrew](https://brew.sh), for Lid Bluetooth Monitor; `install.sh` uses it to install `blueutil` and
  `sleepwatcher`. If macOS asks to give `blueutil` Bluetooth access, allow it.

## Install

```sh
git clone https://github.com/Seizuree/docked.git
cd docked
./install.sh                          # all agents
./install.sh external-mouse-monitor   # or just one
```

Agents are installed to `~/.local/bin/`, start at login, and restart if they exit.

## Uninstall

```sh
./uninstall.sh                        # all agents
./uninstall.sh network-link-monitor   # or just one
```

## Logs

```
~/Library/Logs/External Mouse Monitor.log
~/Library/Logs/Lid Bluetooth Monitor.log
~/Library/Logs/Network Link Monitor.log
```
