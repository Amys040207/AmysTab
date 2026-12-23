import Foundation

/// Tiles the user dragged stay where they were dropped; the others keep flowing around them. See `TileDragSpecs.md`.
struct TilePins: Equatable {
    private var slots = [String: Int]()
    var isEmpty: Bool { slots.isEmpty }

    /// `ids`: the windows of a tile. A group has several, and any of them holds its place.
    func order<T>(_ tiles: [T], ids: (T) -> [String]) -> [T] {
        var order = tiles.filter { slot(ids($0)) == nil }
        let pinned = tiles.enumerated().compactMap { index, tile in slot(ids(tile)).map { (slot: $0, index: index, tile: tile) } }
        var next = 0
        for pin in pinned.sorted(by: { ($0.slot, $0.index) < ($1.slot, $1.index) }) {
            let at = min(max(pin.slot, next), order.count)
            order.insert(pin.tile, at: at)
            next = at + 1
        }
        return order
    }

    /// Moves a tile of `order`, pins it there, and keeps the tiles pinned before where they now show.
    @discardableResult
    mutating func move<T>(_ order: [T], from: Int, to: Int, ids: (T) -> [String]) -> [T] {
        var moved = order
        moved.insert(moved.remove(at: from), at: to)
        for (index, tile) in moved.enumerated() where index == to || slot(ids(tile)) != nil {
            ids(tile).forEach { slots[$0] = index }
        }
        return moved
    }

    mutating func keepOnly(_ ids: Set<String>) {
        slots = slots.filter { ids.contains($0.key) }
    }

    private func slot(_ ids: [String]) -> Int? {
        ids.lazy.compactMap { slots[$0] }.first
    }
}
