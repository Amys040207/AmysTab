import Foundation

enum PuppyMood: CaseIterable {
    case happy
    case playful
    case excited
    case curious
    case love
    case sad
    case sleepy
    case sleeping
    /// The battery is nearly empty
    case weak
}

/// Decides what the puppy feels. See `PuppySpecs.md`.
enum PuppyMoodResolver {
    static let crowdedWindowCount = 15
    static let tidiedWindowCount = 3
    static let longBreak: TimeInterval = 30 * 60
    static let excitedMoveCount = 5
    static let excitedWindow: TimeInterval = 1.5
    static let playDuration: TimeInterval = 1.2
    static let fallAsleepDelay: TimeInterval = 5

    static func onSummon(windowCount: Int, previousWindowCount: Int?, sinceLastSummon: TimeInterval?, hour: Int, isBatteryLow: Bool = false) -> PuppyMood {
        if isBatteryLow { return .weak }
        if windowCount == 0 { return .curious }
        if let previousWindowCount, previousWindowCount - windowCount >= tidiedWindowCount { return .love }
        if windowCount >= crowdedWindowCount { return .sad }
        if let sinceLastSummon, sinceLastSummon >= longBreak { return .sleepy }
        return hour >= 23 || hour < 5 ? .sleepy : .happy
    }

    static func onMove(_ moves: [TimeInterval], now: TimeInterval) -> PuppyMood {
        recentMoves(moves, now: now).count >= excitedMoveCount ? .excited : .playful
    }

    static func recentMoves(_ moves: [TimeInterval], now: TimeInterval) -> [TimeInterval] {
        moves.filter { now - $0 <= excitedWindow }
    }
}
