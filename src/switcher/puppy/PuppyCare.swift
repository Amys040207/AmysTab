import Foundation

/// When to suggest a break. Only a dark or locked screen counts as one. See `PuppySpecs.md`.
struct RestClock {
    static let workTime: TimeInterval = 60 * 60
    static let restTime: TimeInterval = 5 * 60
    static let laterTime: TimeInterval = 15 * 60
    private var next: Date
    private var leftAt: Date?

    init(now: Date) { next = now + Self.workTime }

    /// Several notices may tell the same: the first one counts.
    mutating func left(now: Date) { leftAt = leftAt ?? now }

    mutating func cameBack(now: Date) {
        if let leftAt, now.timeIntervalSince(leftAt) >= Self.restTime { next = now + Self.workTime }
        leftAt = nil
    }

    /// Asking once is enough for the next hour, whatever the answer.
    mutating func shouldAsk(now: Date) -> Bool {
        guard now >= next else { return false }
        next = now + Self.workTime
        return true
    }

    mutating func askLater(now: Date) { next = now + Self.laterTime }
}

struct Battery: Equatable { let percent: Int, isCharging: Bool }

/// What the puppy says about the battery: once at 20%, once more at 10%, and once when the power is back.
struct BatteryWatch {
    enum News: Equatable { case low, charged }
    private static let steps = [10, 20]
    private var told: Int?

    static func isWeak(_ battery: Battery?) -> Bool { battery.map { !$0.isCharging && $0.percent <= steps.last! } ?? false }

    mutating func note(_ battery: Battery?) -> News? {
        guard let battery else { return nil }
        if battery.isCharging {
            defer { told = nil }
            return told == nil ? nil : .charged
        }
        guard let step = Self.steps.first(where: { battery.percent <= $0 }) else {
            told = nil
            return nil
        }
        guard told.map({ step < $0 }) ?? true else { return nil }
        told = step
        return .low
    }
}
