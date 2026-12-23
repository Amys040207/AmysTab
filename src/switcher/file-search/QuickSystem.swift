import Cocoa
import AudioToolbox
import CoreAudio
import CoreWLAN
import IOKit.pwr_mgt

/// The switches of this Mac that a quick answer can turn. Several have no public way: each says whether it worked.
enum QuickSystem {
    private static func symbol<T>(_ library: String, _ name: String, _ type: T.Type) -> T? {
        guard let library = dlopen("/System/Library/" + library, RTLD_LAZY), let symbol = dlsym(library, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    static func setWifi(_ isOn: Bool) -> Bool {
        guard let wifi = CWWiFiClient.shared().interface() else { return false }
        return (try? wifi.setPower(isOn)) != nil
    }

    static func setBluetooth(_ isOn: Bool) -> Bool {
        guard let set = symbol("Frameworks/IOBluetooth.framework/IOBluetooth", "IOBluetoothPreferenceSetControllerPowerState", (@convention(c) (Int32) -> Void).self) else { return false }
        set(isOn ? 1 : 0)
        return true
    }

    static func power(_ what: String) -> Bool { (try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: [what])) != nil }

    /// What the lock in the Apple menu does.
    static func lock() -> Bool {
        guard let lock = symbol("PrivateFrameworks/login.framework/Versions/Current/login", "SACLockScreenImmediate", (@convention(c) () -> Int32).self) else { return false }
        return lock() == 0
    }

    /// The public way, AppleScript, would first ask for the permission to control System Events.
    static func setDark(_ isDark: Bool) -> Bool {
        guard let set = symbol("PrivateFrameworks/SkyLight.framework/SkyLight", "SLSSetAppearanceThemeLegacy", (@convention(c) (Bool) -> Void).self) else { return false }
        set(isDark)
        return true
    }

    static func showDesktop() -> Bool {
        guard let tell = symbol("Frameworks/ApplicationServices.framework/ApplicationServices", "CoreDockSendNotification", (@convention(c) (CFString, Int32) -> Void).self) else { return false }
        tell("com.apple.showdesktop.awake" as CFString, 0)
        return true
    }

    // MARK: - Sound and light

    private static var speaker: AudioDeviceID? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0), size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr else { return nil }
        return device
    }

    private static func output(_ what: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: what, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }

    static func setMuted(_ isMuted: Bool) -> Bool {
        guard let speaker else { return false }
        var address = output(kAudioDevicePropertyMute), value = UInt32(isMuted ? 1 : 0)
        return AudioObjectSetPropertyData(speaker, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value) == noErr
    }

    static var volume: Float? {
        guard let speaker else { return nil }
        var address = output(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), value = Float(0), size = UInt32(MemoryLayout<Float>.size)
        return AudioObjectGetPropertyData(speaker, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    static func setVolume(_ volume: Float) -> Bool {
        guard let speaker else { return false }
        var address = output(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), value = max(0, min(1, volume))
        guard AudioObjectSetPropertyData(speaker, &address, 0, nil, UInt32(MemoryLayout<Float>.size), &value) == noErr else { return false }
        if value > 0 { _ = setMuted(false) }
        return true
    }

    private static let display = "PrivateFrameworks/DisplayServices.framework/DisplayServices"

    static var brightness: Float? {
        guard let get = symbol(display, "DisplayServicesGetBrightness", (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32).self) else { return nil }
        var value = Float(0)
        return get(CGMainDisplayID(), &value) == 0 ? value : nil
    }

    static func setBrightness(_ brightness: Float) -> Bool {
        guard let set = symbol(display, "DisplayServicesSetBrightness", (@convention(c) (CGDirectDisplayID, Float) -> Int32).self) else { return false }
        return set(CGMainDisplayID(), max(0.02, min(1, brightness))) == 0
    }

    /// The keys above the numbers: 16 play, 17 next, 18 previous
    static func pressMediaKey(_ key: Int) -> Bool {
        for isDown in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: isDown ? 0xA00 : 0xB00)
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                data1: key << 16 | (isDown ? 0xA : 0xB) << 8, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
        }
        return true
    }

    // MARK: - Staying awake

    private static var assertion: IOPMAssertionID?

    static func stayAwake(_ seconds: TimeInterval?) -> Bool {
        sleepAsUsual()
        var id = IOPMAssertionID(0)
        let made = IOPMAssertionCreateWithDescription(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, "AmysTab" as CFString, nil, nil, nil, seconds ?? 0, kIOPMAssertionTimeoutActionRelease as CFString, &id)
        guard made == kIOReturnSuccess else { return false }
        assertion = id
        return true
    }

    static func sleepAsUsual() {
        assertion.map { _ = IOPMAssertionRelease($0) }
        assertion = nil
    }

    // MARK: - Asking other apps (macOS first asks whether AmysTab may)

    /// Apps with unsaved work still get to ask about it.
    static func tellLoginWindow(_ what: String) -> Bool {
        let code = what.utf8.reduce(AEEventID(0)) { $0 << 8 | AEEventID($1) }
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: code, targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: "com.apple.loginwindow"),
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        return (try? event.sendEvent(options: [.noReply, .canInteract], timeout: 60)) != nil
    }

    static func emptyTrash() -> Bool {
        var error: NSDictionary?
        NSAppleScript(source: "tell application id \"com.apple.finder\" to empty trash")?.executeAndReturnError(&error)
        // there was nothing in it
        return error == nil || error?[NSAppleScript.errorNumber] as? Int == -128
    }
}

/// Finds an app by what people call it.
enum InstalledApps {
    private static let folders = ["/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities", "/System/Library/CoreServices/Applications", NSHomeDirectory() + "/Applications"]
    private static let freshTime: TimeInterval = 60
    private static var all = [(name: String, url: URL)]()
    private static var readAt = Date.distantPast

    private static func installed() -> [(name: String, url: URL)] {
        guard readAt.timeIntervalSinceNow < -freshTime else { return all }
        readAt = Date()
        let files = FileManager.default
        all = folders.flatMap { folder in
            ((try? files.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".app") }.map { file in
                (name: files.displayName(atPath: folder + "/" + file).replacingOccurrences(of: ".app", with: ""), url: URL(fileURLWithPath: folder + "/" + file))
            }
        } + [(name: "Finder", url: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"))]
        return all
    }

    private static func running() -> [(name: String, app: NSRunningApplication)] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.bundleIdentifier != "com.apple.finder" }.map { ($0.localizedName ?? "", $0) }
    }

    static func name(_ asked: String, isOpen: Bool) -> String? {
        QuickAnswers.best(asked, among: isOpen ? running().map { $0.name } : installed().flatMap { [$0.name, $0.url.deletingPathExtension().lastPathComponent] })
    }

    static func open(_ name: String) -> Bool {
        guard let app = installed().first(where: { $0.name == name || $0.url.deletingPathExtension().lastPathComponent == name }) else { return false }
        return NSWorkspace.shared.open(app.url)
    }

    static func quit(_ name: String) -> Bool { running().first { $0.name == name }?.app.terminate() ?? false }
}
