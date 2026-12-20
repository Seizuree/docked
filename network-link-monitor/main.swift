// Turns Wi-Fi off while a wired Ethernet link has working internet, and back on when it goes away.
// Also mirrors that state into Stats' Network_state setting. Re-evaluates on every enN link change.
import AppKit
import CoreWLAN
import Foundation
import IOKit
import Network
import SystemConfiguration

let statsID = "eu.exelban.Stats"

let store = SCDynamicStoreCreate(nil, "Network Link Monitor" as CFString, { _, _, _ in trigger() }, nil)!
let wifi = CWWiFiClient.shared().interface()

func log(_ msg: String) {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    print("\(f.string(from: Date())) | \(msg)")
    fflush(stdout)
}

// Thunderbolt ports (en1, en2) report type Ethernet too; only their IOKit parent tells them apart.
func isThunderboltIP(_ bsd: String) -> Bool {
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOBSDNameMatching(kIOMainPortDefault, 0, bsd))
    guard service != 0 else { return false }
    defer { IOObjectRelease(service) }
    var parent: io_registry_entry_t = 0
    guard IORegistryEntryGetParentEntry(service, kIOServicePlane, &parent) == KERN_SUCCESS else { return false }
    defer { IOObjectRelease(parent) }
    return IOObjectConformsTo(parent, "AppleThunderboltIPPort") != 0
}

func ethernetDevices() -> [String] {
    (SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []).compactMap { iface in
        guard SCNetworkInterfaceGetInterfaceType(iface) as String? == kSCNetworkInterfaceTypeEthernet as String,
              let name = SCNetworkInterfaceGetBSDName(iface) as String?,
              name.hasPrefix("en"), !isThunderboltIP(name) else { return nil }
        return name
    }
}

func linkActive(_ dev: String) -> Bool {
    let link = SCDynamicStoreCopyValue(store, "State:/Network/Interface/\(dev)/Link" as CFString) as? [String: Any]
    return link?["Active"] as? Bool == true
}

func ipv4(_ dev: String) -> String? {
    let v4 = SCDynamicStoreCopyValue(store, "State:/Network/Interface/\(dev)/IPv4" as CFString) as? [String: Any]
    return (v4?["Addresses"] as? [String])?.first
}

// A TCP connect pinned to wired Ethernet, so a working Wi-Fi route cannot make a dead cable look online.
let netQueue = DispatchQueue(label: "network-link-monitor.probe")
func internetReachable(timeout: Double = 1.5) -> Bool {
    let params = NWParameters.tcp
    params.requiredInterfaceType = .wiredEthernet
    let conn = NWConnection(host: "1.1.1.1", port: 443, using: params)
    let done = DispatchSemaphore(value: 0)
    var ok = false
    conn.stateUpdateHandler = { state in
        switch state {
        case .ready: ok = true; done.signal()
        case .failed, .waiting: done.signal()
        default: break
        }
    }
    conn.start(queue: netQueue)
    _ = done.wait(timeout: .now() + timeout)
    conn.cancel()
    return netQueue.sync { ok }
}

func statsNetwork() -> Bool? {
    CFPreferencesAppSynchronize(statsID as CFString)
    return CFPreferencesCopyAppValue("Network_state" as CFString, statsID as CFString) as? Bool
}

// Stats only reads this setting at launch, so a running Stats is restarted to pick it up.
func setStatsNetwork(_ on: Bool) -> Bool {
    guard statsNetwork() != on else { return false }
    CFPreferencesSetAppValue("Network_state" as CFString, on as CFBoolean, statsID as CFString)
    CFPreferencesAppSynchronize(statsID as CFString)
    guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: statsID).first else { return true }
    let pid = app.processIdentifier
    // SIGTERM, not a polite quit: a quitting Stats could save its old in-memory value over ours.
    kill(pid, SIGTERM)
    for _ in 0..<30 where kill(pid, 0) == 0 { usleep(100_000) }
    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: statsID) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: config)
    }
    return true
}

func setWiFi(_ on: Bool) {
    do { try wifi?.setPower(on) } catch { log("wifi setPower(\(on)) failed: \(error)") }
}

func evaluate() {
    let wifiOn = wifi?.powerOn() ?? false
    guard let dev = ethernetDevices().first(where: linkActive) else {
        let changed = setStatsNetwork(false)
        if !wifiOn {
            setWiFi(true)
            log("eth=disconnected | action=wifi_on | stats_network=\(changed ? "disabled" : "unchanged")")
        } else if changed {
            log("eth=disconnected | stats_network=disabled")
        }
        return
    }
    if !wifiOn && statsNetwork() == true { return }

    // DHCP can take several seconds after the link comes up.
    var ip: String?
    var online = false
    for _ in 0..<15 {
        guard linkActive(dev) else { break }
        ip = ipv4(dev)
        if ip != nil && internetReachable() { online = true; break }
        sleep(1)
    }
    if online {
        let changed = setStatsNetwork(true)
        if wifiOn { setWiFi(false) }
        log("dev=\(dev) | ip=\(ip ?? "none") | internet=true | stats_network=\(changed ? "enabled" : "unchanged")")
    } else {
        log("dev=\(dev) | ip=\(ip ?? "none") | internet=false | action=keep_wifi")
    }
}

// Events arrive in bursts (including our own Wi-Fi toggles), so evaluations are serialised:
// an event during a run sets `pending` and causes exactly one more run afterwards.
let runner = DispatchQueue(label: "network-link-monitor.runner")
var running = false
var pending = false

func trigger() {
    runner.async {
        if running { pending = true; return }
        running = true
        repeat { pending = false; evaluate() } while pending
        running = false
    }
}

SCDynamicStoreSetNotificationKeys(store, nil, ["State:/Network/Interface/en[0-9]+/Link"] as CFArray)
CFRunLoopAddSource(CFRunLoopGetMain(), SCDynamicStoreCreateRunLoopSource(nil, store, 0), .defaultMode)
trigger()
CFRunLoopRun()
