import Cocoa

/// "Nhắc t uống nước sau 20 phút": kept when the app quits, told by the right pet.
enum QuickReminders {
    struct Reminder: Codable { let at: Date, text: String }

    private static let key = "quickReminders"
    private static let snooze: TimeInterval = 5 * 60
    /// Later than this, the computer was asleep or off
    private static let missedAfter: TimeInterval = 120
    private static var timer: DispatchSourceTimer?
    private static var waiting: [Reminder] {
        get { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode([Reminder].self, from: $0) } ?? [] }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: key) }
    }

    static func add(_ text: String, after seconds: TimeInterval) {
        waiting += [Reminder(at: Date().addingTimeInterval(seconds), text: text)]
        schedule()
    }

    static func cancelAll() {
        waiting = []
        schedule()
    }

    /// Also when the app starts.
    static func schedule() {
        timer?.cancel()
        timer = nil
        guard let next = waiting.map({ $0.at }).min() else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: .now() + max(0, next.timeIntervalSinceNow))
        timer.setEventHandler { tell() }
        timer.activate()
        self.timer = timer
    }

    private static func tell() {
        let now = Date(), due = waiting.filter { $0.at <= now }
        waiting.removeAll { $0.at <= now }
        schedule()
        guard !due.isEmpty else { return }
        let texts = QuickActions.answers
        let said = due.map { reminder -> String in
            if reminder.text.isEmpty { return texts.text("timesUp") }
            return texts.text(now.timeIntervalSince(reminder.at) > missedAfter ? "missed" : "reminded", reminder.text)
        }
        NSSound(named: "Glass")?.play()
        PetNote.show(said.joined(separator: "\n"), mood: .excited, [(texts.text("okay"), {}), (texts.text("snooze"), { due.forEach { add($0.text, after: snooze) } })])
    }
}
