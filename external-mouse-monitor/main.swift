// Launches LinearMouse when a non-built-in HID mouse appears (USB, receiver or Bluetooth),
// and quits it once the last such mouse is gone.
// Reads the IOKit registry only and never opens a device, so it needs no Input Monitoring permission.
import AppKit
import IOKit
import IOKit.hid

let bundleID = "com.lujjjh.LinearMouse"
var lastLaunch = Date.distantPast

func log(_ msg: String) {
    let ts = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withInternetDateTime])
    print("\(ts) \(msg)")
    fflush(stdout)
}

func prop(_ service: io_service_t, _ key: String) -> Any? {
    IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
}

// A fresh dictionary per call: each IOKit matching call consumes the one it is given.
func mouseMatching() -> NSMutableDictionary {
    let matching = IOServiceMatching(kIOHIDDeviceKey) as NSMutableDictionary
    matching[kIOHIDPrimaryUsagePageKey] = kHIDPage_GenericDesktop
    matching[kIOHIDPrimaryUsageKey] = kHIDUsage_GD_Mouse
    return matching
}

func externalMice(_ iterator: io_iterator_t) -> [String] {
    var names: [String] = []
    while case let service = IOIteratorNext(iterator), service != 0 {
        defer { IOObjectRelease(service) }
        if (prop(service, kIOHIDBuiltInKey) as? Bool) == true { continue }
        let name = prop(service, kIOHIDProductKey) as? String ?? "?"
        let transport = prop(service, kIOHIDTransportKey) as? String ?? "?"
        names.append("\(name) [\(transport)]")
    }
    return names
}

func connectedExternalMice() -> [String] {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, mouseMatching(), &iterator) == KERN_SUCCESS else { return [] }
    defer { IOObjectRelease(iterator) }
    return externalMice(iterator)
}

func runningLinearMouse() -> NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
}

func added(_ iterator: io_iterator_t) {
    guard let device = externalMice(iterator).last else { return }
    if runningLinearMouse() != nil {
        log("mouse \(device): LinearMouse already running")
        return
    }
    // One mouse can register several HID devices at once (the Fantech shows up as two);
    // a second `open` before the app registers would reopen it and pop its settings window.
    if Date().timeIntervalSince(lastLaunch) < 5 { return }
    lastLaunch = Date()
    log("mouse \(device): launching LinearMouse")
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    // -j launches it hidden: started outside a login item, LinearMouse would otherwise show its settings window.
    p.arguments = ["-g", "-j", "-b", bundleID]
    try? p.run()
}

func removed(_ iterator: io_iterator_t) {
    guard let device = externalMice(iterator).last else { return }
    log("mouse \(device): removed")
    // Wait out brief drop-and-reattach (wake from sleep, a loose cable) before deciding.
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
        let remaining = connectedExternalMice()
        guard remaining.isEmpty else { return }
        guard let app = runningLinearMouse() else { return }
        log("no external mouse left: quitting LinearMouse")
        app.terminate()
        lastLaunch = .distantPast
    }
}

let port = IONotificationPortCreate(kIOMainPortDefault)!
CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)

var addedIterator: io_iterator_t = 0
var removedIterator: io_iterator_t = 0
guard IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, mouseMatching(), { _, it in added(it) }, nil, &addedIterator) == KERN_SUCCESS,
      IOServiceAddMatchingNotification(port, kIOTerminatedNotification, mouseMatching(), { _, it in removed(it) }, nil, &removedIterator) == KERN_SUCCESS
else { log("IOServiceAddMatchingNotification failed"); exit(1) }

// Draining each iterator arms its notification; the first also covers mice already plugged in at login.
added(addedIterator)
_ = externalMice(removedIterator)
CFRunLoopRun()
