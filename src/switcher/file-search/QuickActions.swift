import Cocoa

/// Does what a quick answer offers, and keeps the exchange rates. See `FileSearchSpecs.md`.
enum QuickActions {
    static let answers: QuickAnswers = {
        let file = Bundle.main.url(forResource: "quick-answers", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let isVietnamese = Bundle.main.preferredLocalizations.first == "vi"
        var answers = QuickAnswers(file, isVietnamese: isVietnamese, locale: .current, home: isVietnamese ? "VND" : Locale.current.currencyCode ?? "USD")
        answers.findApp = InstalledApps.name
        return answers
    }()
    private static let step = Float(0.1)

    /// What goes before the files, and what goes after the best of them.
    static func find(_ query: String) -> (first: [QuickAnswer], later: [QuickAnswer]) {
        if let exchange = answers.exchange(query) { return (money(exchange).map { [$0] } ?? [], []) }
        if let answer = answers.conversion(query) ?? answers.sum(query) { return ([answer], []) }
        let (isSure, commands) = answers.command(query)
        return isSure ? (commands, []) : ([], commands)
    }

    static func perform(_ act: QuickAnswer.Act) {
        switch act {
            case .copy(let text):
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            case .run(let id, let values):
                // letting go of Return would wake the screen again
                let delay = ["screenOff", "sleep", "lock"].contains(id) ? 0.6 : 0
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    if !run(id, values) { PetNote.show(answers.text("failed"), mood: .sad) }
                }
        }
    }

    private static func run(_ id: String, _ values: [String]) -> Bool {
        let value = values.first ?? "", number = Double(value) ?? 0
        switch id {
            case "wifiOn", "wifiOff": return QuickSystem.setWifi(id == "wifiOn")
            case "bluetoothOn", "bluetoothOff": return QuickSystem.setBluetooth(id == "bluetoothOn")
            case "mute", "unmute": return QuickSystem.setMuted(id == "mute")
            case "dark", "light": return QuickSystem.setDark(id == "dark")
            case "lock": return QuickSystem.lock()
            case "sleep": return QuickSystem.power("sleepnow")
            case "screenOff": return QuickSystem.power("displaysleepnow")
            case "volume": return QuickSystem.setVolume(Float(number / 100))
            case "volumeUp", "volumeDown": return QuickSystem.volume.map { QuickSystem.setVolume($0 + (id == "volumeUp" ? step : -step)) } ?? false
            case "brightness": return QuickSystem.setBrightness(Float(number / 100))
            case "brightnessUp", "brightnessDown": return QuickSystem.brightness.map { QuickSystem.setBrightness($0 + (id == "brightnessUp" ? step : -step)) } ?? false
            case "play": return QuickSystem.pressMediaKey(16)
            case "next": return QuickSystem.pressMediaKey(17)
            case "previous": return QuickSystem.pressMediaKey(18)
            case "showDesktop": return QuickSystem.showDesktop()
            case "screenshot": return NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"))
            case "awake", "awakeAlways": return say("awake", if: QuickSystem.stayAwake(id == "awake" ? number : nil))
            case "awakeOff":
                QuickSystem.sleepAsUsual()
                return say("done", if: true)
            case "remind":
                QuickReminders.add(values.last ?? "", after: number)
                return say("soon", if: true)
            case "timersOff":
                QuickReminders.cancelAll()
                return say("cancelled", if: true)
            case "openApp": return InstalledApps.open(value)
            case "quitApp": return InstalledApps.quit(value)
            case "url", "openSite", "openSiteMaybe": return URL(string: value).map { NSWorkspace.shared.open($0) } ?? false
            case "settings": return open("x-apple.systempreferences:" + value.split(separator: " ")[0])
            case "settingsAll": return open("x-apple.systempreferences:")
            case "openDownloads": return open(.downloadsDirectory)
            case "openDesktop": return open(.desktopDirectory)
            case "openDocuments": return open(.documentDirectory)
            case "openPictures": return open(.picturesDirectory)
            case "openTrash": return open(.trashDirectory)
            case "emptyTrash": return QuickSystem.emptyTrash()
            case "restart": return QuickSystem.tellLoginWindow("rest")
            case "shutdown": return QuickSystem.tellLoginWindow("shut")
            case "logout": return QuickSystem.tellLoginWindow("rlgo")
            default: return false
        }
    }

    private static func say(_ text: String, if isDone: Bool) -> Bool {
        if isDone { PetNote.show(answers.text(text)) }
        return isDone
    }

    private static func open(_ address: String) -> Bool { URL(string: address).map { NSWorkspace.shared.open($0) } ?? false }

    private static func open(_ folder: FileManager.SearchPathDirectory) -> Bool {
        FileManager.default.urls(for: folder, in: .userDomainMask).first.map { NSWorkspace.shared.open($0) } ?? false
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
