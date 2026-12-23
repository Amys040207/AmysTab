import Foundation

/// The ways to lay windows out side by side that the Group button offers.
enum SplitLayout: Int, CaseIterable {
    case halves, wideLeft, thirds, mainAndStack, quarters, five, six

    /// Parts of the screen, y going down, in the order the windows are picked.
    var cells: [CGRect] {
        switch self {
            case .halves: return Self.row(2)
            case .wideLeft: return [CGRect(x: 0, y: 0, width: 2 / 3.0, height: 1), CGRect(x: 2 / 3.0, y: 0, width: 1 / 3.0, height: 1)]
            case .thirds: return Self.row(3)
            case .mainAndStack: return [CGRect(x: 0, y: 0, width: 0.5, height: 1)] + Self.row(1, x: 0.5, width: 0.5, y: 0, height: 0.5) + Self.row(1, x: 0.5, width: 0.5, y: 0.5, height: 0.5)
            case .quarters: return Self.row(2, y: 0, height: 0.5) + Self.row(2, y: 0.5, height: 0.5)
            case .five: return Self.row(2, y: 0, height: 0.5) + Self.row(3, y: 0.5, height: 0.5)
            case .six: return Self.row(3, y: 0, height: 0.5) + Self.row(3, y: 0.5, height: 0.5)
        }
    }

    /// Neighbors share their edge exactly, whatever the rounding.
    func frames(in area: CGRect) -> [CGRect] {
        cells.map { cell in
            let left = (area.minX + cell.minX * area.width).rounded(), right = (area.minX + cell.maxX * area.width).rounded()
            let top = (area.minY + cell.minY * area.height).rounded(), bottom = (area.minY + cell.maxY * area.height).rounded()
            return CGRect(x: left, y: top, width: right - left, height: bottom - top)
        }
    }

    private static func row(_ count: Int, x: CGFloat = 0, width: CGFloat = 1, y: CGFloat = 0, height: CGFloat = 1) -> [CGRect] {
        let step = width / CGFloat(count)
        return (0..<count).map { CGRect(x: x + CGFloat($0) * step, y: y, width: step, height: height) }
    }
}

/// Groups the user made by hand. They hold even when an app refuses to shrink as much as its place asks for,
/// and until one of their windows is moved, resized, minimized or closed.
struct SplitPins {
    /// Apps need a moment to move, and some take their time.
    private static let settling: TimeInterval = 3
    private static let near = CGFloat(40), tolerance = CGFloat(4)
    private var pins = [Pin]()

    private struct Pin {
        var frames: [UInt32: CGRect]
        let since: TimeInterval
        var isSettled = false
    }

    mutating func add(_ frames: [UInt32: CGRect], now: TimeInterval) {
        pins.removeAll { $0.frames.keys.contains { frames[$0] != nil } }
        pins.append(Pin(frames: frames, since: now))
    }

    mutating func current(_ tiles: [SplitTile], now: TimeInterval) -> [[UInt32]] {
        var shown = [[UInt32]]()
        pins = pins.compactMap { pin in
            let members = tiles.filter { pin.frames[$0.id] != nil }
            // all of them away: minimized or hidden together
            guard !members.isEmpty else { return pin }
            let hasTime = now - pin.since < Self.settling
            let isWhole = members.count == pin.frames.count && members.allSatisfy { $0.spaces == members[0].spaces }
            guard isWhole, hasTime || members.allSatisfy({ isAlike(pin.frames[$0.id]!, $0.frame, pin.isSettled) }) else { return hasTime ? pin : nil }
            shown.append(pin.frames.keys.sorted())
            guard !hasTime, !pin.isSettled else { return pin }
            return Pin(frames: Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0.frame) }), since: pin.since, isSettled: true)
        }
        return shown
    }

    /// An app may refuse its new size, so until it settled only the corner tells whether it is where it was put.
    private func isAlike(_ a: CGRect, _ b: CGRect, _ isSettled: Bool) -> Bool {
        guard isSettled else { return abs(a.minX - b.minX) <= Self.near && abs(a.minY - b.minY) <= Self.near }
        return [a.minX - b.minX, a.minY - b.minY, a.maxX - b.maxX, a.maxY - b.maxY].allSatisfy { abs($0) <= Self.tolerance }
    }
}
