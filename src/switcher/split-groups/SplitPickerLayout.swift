import Foundation

enum SplitPickerLayout {
    /// The picker reaches into the tile a little, so the pointer never crosses a gap on its way up.
    static let overlap = CGFloat(8)
    static let pictureHeights = CGFloat(110)...CGFloat(170)
    private static let pictureWidths = CGFloat(120)...CGFloat(280)

    static func place(_ size: CGSize, above tile: CGRect, in screen: CGRect) -> CGRect {
        let x = min(max(tile.midX - size.width / 2, screen.minX), max(screen.minX, screen.maxX - size.width))
        let above = tile.maxY - overlap
        let y = above + size.height <= screen.maxY ? above : tile.minY + overlap - size.height
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    /// Where the search box goes when `box` would cover it: beside it, on the side it has to move the least.
    /// Nil when neither side has room.
    static func dodge(_ home: CGRect, _ box: CGRect, in bounds: CGRect) -> CGRect? {
        guard home.intersects(box) else { return home }
        let gap = CGFloat(14), minWidth = CGFloat(180)
        let right = max(home.minX, box.maxX + gap), leftEdge = min(home.maxX, box.minX - gap)
        let rightWidth = min(home.width, bounds.maxX - gap - right), leftWidth = min(home.width, leftEdge - bounds.minX - gap)
        let candidates = [CGRect(x: right, y: home.minY, width: rightWidth, height: home.height),
                          CGRect(x: leftEdge - leftWidth, y: home.minY, width: leftWidth, height: home.height)].filter { $0.width >= minWidth }
        return candidates.min { (-$0.width, abs($0.midX - home.midX)) < (-$1.width, abs($1.midX - home.midX)) }
    }

    static func pictureHeight(roomAbove: CGFloat, chrome: CGFloat) -> CGFloat {
        min(pictureHeights.upperBound, max(pictureHeights.lowerBound, roomAbove - chrome))
    }

    static func pictureSize(_ window: CGSize, height: CGFloat) -> CGSize {
        let width = window.height > 0 ? window.width * height / window.height : 0
        return CGSize(width: min(pictureWidths.upperBound, max(pictureWidths.lowerBound, width)).rounded(), height: height)
    }

    /// Windows of one app often start with the same words (Terminal's folder); only what differs helps to choose.
    static func labels(_ titles: [String]) -> [String] {
        let separator = " — "
        let parts = titles.map { $0.components(separatedBy: separator) }
        let shortest = parts.map { $0.count }.min() ?? 0
        let shared = (0..<max(0, shortest - 1)).prefix { index in Set(parts.map { $0[index] }).count == 1 }.count
        guard titles.count > 1, shared > 0 else { return titles }
        return parts.map { $0.dropFirst(shared).joined(separator: separator) }
    }
}
