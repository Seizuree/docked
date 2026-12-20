# docked

Small macOS LaunchAgents that react when a MacBook is plugged into its desk setup.
Each is a single Swift file with no dependencies. They wait for system notifications
instead of polling, so they idle at 0% CPU, and they need no privacy permissions.

| Agent | What it does |
|---|---|
| **External Mouse Monitor** | Launches [LinearMouse](https://linearmouse.app) when an external mouse connects (USB, wireless receiver or Bluetooth), and quits it 3 seconds after the last one is unplugged. The built-in trackpad is ignored. |
| **Network Link Monitor** | Turns Wi-Fi off once a wired Ethernet connection has working internet, and back on when the cable is unplugged. A cable without internet leaves Wi-Fi alone. If [Stats](https://github.com/exelban/stats) is installed, its network module follows along; Stats restarts briefly when that changes. |

## Requirements

- macOS; tested only on macOS 27 on Apple silicon
- Xcode Command Line Tools: `xcode-select --install`
- LinearMouse, for External Mouse Monitor

## Install

```sh
git clone https://github.com/Seizuree/docked.git
cd docked
./install.sh                          # both agents
./install.sh external-mouse-monitor   # or just one
```

Agents are built to `~/.local/bin/`, start at login, and restart if they exit.

## Uninstall

```sh
./uninstall.sh                        # both agents
./uninstall.sh network-link-monitor   # or just one
```

## Logs

```
~/Library/Logs/External Mouse Monitor.log
~/Library/Logs/Network Link Monitor.log
```
