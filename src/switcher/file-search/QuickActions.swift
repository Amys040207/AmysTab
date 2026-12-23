import Cocoa
import CoreAudio
import CoreWLAN

/// Does what a quick answer offers, and keeps the exchange rates. See `FileSearchSpecs.md`.
enum QuickActions {
    static let answers: QuickAnswers = {
        let file = Bundle.main.url(forResource: "quick-answers", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let isVietnamese = Bundle.main.preferredLocalizations.first == "vi"
        return QuickAnswers(file, isVietnamese: isVietnamese, locale: .current, home: isVietnamese ? "VND" : Locale.current.currencyCode ?? "USD")
    }()

    /// What goes before the files, and what goes after the best of them.
    static func find(_ query: String) -> (first: [QuickAnswer], later: [QuickAnswer]) {
        if let exchange = answers.exchange(query) { return (money(exchange).map { [$0] } ?? [], []) }
        if let sum = answers.sum(query) { return ([sum], []) }
        let (isSure, commands) = answers.command(query)
        return isSure ? (commands, []) : ([], commands)
    }

    static func perform(_ act: QuickAnswer.Act) {
        switch act {
            case .copy(let text):
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            case .run(let id):
                // letting go of Return would wake the screen again
                let delay = ["screenOff", "sleep", "lock"].contains(id) ? 0.6 : 0
                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) { if !run(id) { DispatchQueue.main.async { NSSound.beep() } } }
        }
    }

    private static func run(_ id: String) -> Bool {
        switch id {
            case "wifiOn", "wifiOff": return (try? CWWiFiClient.shared().interface()?.setPower(id == "wifiOn")) != nil
            case "mute", "unmute": return setMuted(id == "mute")
            case "dark", "light": return setDark(id == "dark")
            case "lock": return lock()
            case "sleep": return power("sleepnow")
            case "screenOff": return power("displaysleepnow")
            default: return false
        }
    }

    private static func power(_ what: String) -> Bool { (try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: [what])) != nil }

    private static func symbol<T>(_ framework: String, _ name: String, _ type: T.Type) -> T? {
        guard let library = dlopen("/System/Library/PrivateFrameworks/" + framework, RTLD_LAZY), let symbol = dlsym(library, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    /// What the lock in the Apple menu does. There is no public way.
    private static func lock() -> Bool {
        guard let lock = symbol("login.framework/Versions/Current/login", "SACLockScreenImmediate", (@convention(c) () -> Int32).self) else { return false }
        return lock() == 0
    }

    /// The public way, AppleScript, would first ask for the permission to control System Events.
    private static func setDark(_ isDark: Bool) -> Bool {
        guard let set = symbol("SkyLight.framework/SkyLight", "SLSSetAppearanceThemeLegacy", (@convention(c) (Bool) -> Void).self) else { return false }
        set(isDark)
        return true
    }

    private static func setMuted(_ isMuted: Bool) -> Bool {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0), size = UInt32(MemoryLayout<AudioDeviceID>.size), value = UInt32(isMuted ? 1 : 0)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr else { return false }
        address.mSelector = kAudioDevicePropertyMute
        address.mScope = kAudioDevicePropertyScopeOutput
        return AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value) == noErr
    }

    // MARK: - Exchange rates

    private static let source = URL(string: "https://open.er-api.com/v6/latest/USD")!
    private static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AmysTab/rates.json")
    /// New ones come once a day
    private static let freshTime: TimeInterval = 24 * 3600
    private static var table = (try? Data(contentsOf: file)).flatMap { ExchangeRates($0) }
    private static var askedAt = Date.distantPast
    private static let dates: DateFormatter = { let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .short; f.doesRelativeDateFormatting = true; return f }()

    private static func money(_ exchange: Exchange) -> QuickAnswer? {
        refreshRates()
        return table.flatMap { answers.answer(exchange, $0, date: dates.string(from: $0.date)) }
    }

    /// The whole table comes at once, so nobody learns what was typed.
    private static func refreshRates() {
        let isOld = table.map { $0.date.timeIntervalSinceNow < -freshTime } ?? true
        guard isOld, askedAt.timeIntervalSinceNow < (table == nil ? -60 : -3600) else { return }
        askedAt = Date()
        URLSession(configuration: .ephemeral).dataTask(with: source) { data, _, _ in
            guard let data, let new = ExchangeRates(data) else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
            DispatchQueue.main.async {
                table = new
                FileResults.answersChanged()
            }
        }.resume()
    }
}
