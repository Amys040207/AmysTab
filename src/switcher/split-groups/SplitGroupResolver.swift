import Foundation

struct SplitTile: Equatable {
    let id: UInt32
    let frame: CGRect
    let spaces: [UInt64]
    /// Drawn on a Space the user can see right now, so its place in the list says what covers what.
    let isOnVisibleSpace: Bool
}

/// Finds windows laid out side by side. See `SplitGroupSpecs.md`.
enum SplitGroupResolver {
    static let maxOverlap = CGFloat(20)
    static let minScreenShare = CGFloat(0.85)
    static let minFilledShare = CGFloat(0.92)
    static let maxGroupSize = 6
    private static let maxCandidates = 14

    /// `tiles` go from the topmost window down. `areas` are the usable parts of the screens.
    static func groups(_ tiles: [SplitTile], areas: [CGRect], remembered: [[UInt32]] = [], pinned: [[UInt32]] = []) -> [[UInt32]] {
        var groups = pinned
        let taken = Set(pinned.joined())
        for area in areas {
            var pool = tiles.filter { !taken.contains($0.id) &&  area.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
            for ids in remembered {
                let members = pool.filter { ids.contains($0.id) && !$0.isOnVisibleSpace }
                guard members.count == ids.count, isSplit(members, area) else { continue }
                groups.append(ids)
                pool.removeAll { ids.contains($0.id) }
            }
            while let first = pool.first {
                pool.removeFirst()
                let candidates = pool.filter { $0.spaces == first.spaces && fits($0, [first]) }.prefix(maxCandidates)
                guard let members = complete(first, Array(candidates), area) else { continue }
                let ids = members.map { $0.id }
                groups.append(ids)
                pool.removeAll { ids.contains($0.id) }
            }
        }
        return groups
    }

    /// The group whose deepest window is as close to the top as possible: that is the one the user sees.
    private static func complete(_ first: SplitTile, _ candidates: [SplitTile], _ area: CGRect) -> [SplitTile]? {
        for (depth, deepest) in candidates.enumerated() {
            if let members = search([first, deepest], candidates[..<depth], area) { return members }
        }
        return nil
    }

    private static func search(_ chosen: [SplitTile], _ pool: ArraySlice<SplitTile>, _ area: CGRect) -> [SplitTile]? {
        if isSplit(chosen, area) { return chosen }
        guard chosen.count < maxGroupSize else { return nil }
        for index in pool.indices where fits(pool[index], chosen) {
            if let members = search(chosen + [pool[index]], pool[(index + 1)...], area) { return members }
        }
        return nil
    }

    private static func fits(_ tile: SplitTile, _ others: [SplitTile]) -> Bool {
        others.allSatisfy {
            let shared = $0.frame.intersection(tile.frame)
            return shared.isNull || min(shared.width, shared.height) <= maxOverlap
        }
    }

    private static func isSplit(_ tiles: [SplitTile], _ area: CGRect) -> Bool {
        guard tiles.count > 1, tiles.allSatisfy({ $0.spaces == tiles[0].spaces }) else { return false }
        for (index, tile) in tiles.enumerated() where !fits(tile, Array(tiles[..<index])) { return false }
        let bounds = tiles.dropFirst().reduce(tiles[0].frame) { $0.union($1.frame) }
        let filled = tiles.reduce(0) { $0 + size($1.frame) }
        return size(bounds.intersection(area)) >= size(area) * minScreenShare && filled >= size(bounds) * minFilledShare
    }

    private static func size(_ rect: CGRect) -> CGFloat { rect.isNull ? 0 : rect.width * rect.height }
}
