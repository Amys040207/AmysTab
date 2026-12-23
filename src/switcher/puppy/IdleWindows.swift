import Foundation

/// Finds a window nobody has used for a whole day. See `PuppySpecs.md`.
struct IdleWindows {
    static let idleTime: TimeInterval = 24 * 3600
    static let timeBetweenQuestions: TimeInterval = 4 * 3600
    private var seen = [UInt32: (mark: TimeInterval, at: Date)]()
    private var kept = Set<UInt32>()
    private var askedAt: Date?

    /// `mark` changes whenever the window gets used. A window met for the first time counts as used now.
    mutating func note(_ windows: [(id: UInt32, mark: TimeInterval)], now: Date) {
        let old = seen
        seen = [:]
        for window in windows {
            let before = old[window.id]
            seen[window.id] = before?.mark == window.mark ? before : (window.mark, now)
        }
        kept.formIntersection(seen.keys)
    }

    /// The window unused for the longest among `shown`, or none when it is too soon to ask again.
    mutating func pick(_ shown: [UInt32], now: Date) -> UInt32? {
        if let askedAt, now.timeIntervalSince(askedAt) < Self.timeBetweenQuestions { return nil }
        let idle = shown.filter { !kept.contains($0) && seen[$0].map { now.timeIntervalSince($0.at) >= Self.idleTime } ?? false }
        guard let id = idle.min(by: { seen[$0]!.at < seen[$1]!.at }) else { return nil }
        askedAt = now
        return id
    }

    mutating func keep(_ id: UInt32) { kept.insert(id) }
}
