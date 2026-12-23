import Foundation

/// Where the puppies sit: on the switcher's top edge, or beside it. See `PuppySpecs.md`.
struct PuppyLayout: Equatable {
    static let canvas = CGSize(width: 150, height: 178)
    static let edgeY = CGFloat(18)
    static let fullScale = CGFloat(1.6)
    /// Edge to the top of the ears, with a bit of room to hop.
    static let bodyHeight = CGFloat(90)
    /// Smaller than this on top of the switcher, beside it is better.
    private static let comfortableScale = CGFloat(1.1)
    private static let leastScale = CGFloat(0.6)
    private static let sideGap = CGFloat(4)
    /// Empty canvas beside the tail, which may stick out past the rounded corner.
    private static let sideMargin = CGFloat(20)
    private static let cornerLean = CGFloat(0.15)
    private static let boxGap = CGFloat(6)
    let scale: CGFloat
    let right: CGRect
    let left: CGRect?
    var isBeside = false

    /// Seats that `box`, standing on the switcher's top edge, does not cover. A puppy it would hide moves to its own
    /// corner, else right beside the box, else on top of it. With no room anywhere it keeps its seat.
    func avoiding(_ box: CGRect, switcher: CGRect, screenTop: CGFloat) -> PuppyLayout {
        if isBeside { return self }
        let newRight = seat(right, left, box, switcher, screenTop, onLeft: false)
        let newLeft = left.map { seat($0, newRight, box, switcher, screenTop, onLeft: true) }
        return PuppyLayout(scale: scale, right: newRight, left: newLeft)
    }

    private func seat(_ home: CGRect, _ other: CGRect?, _ box: CGRect, _ switcher: CGRect, _ screenTop: CGFloat, onLeft: Bool) -> CGRect {
        let edge = home.minY + Self.edgeY * scale, margin = Self.sideMargin * scale, bodyWidth = home.width - margin * 2
        let isFree = { (x: CGFloat) in
            (x + bodyWidth <= box.minX || x >= box.maxX) && (other.map { x + bodyWidth <= $0.minX + margin || x >= $0.maxX - margin } ?? true)
        }
        guard box.maxY > edge, home.minX + margin < box.maxX, home.maxX - margin > box.minX else { return home }
        // the paws still rest on the edge when the body leans out this far
        let lean = bodyWidth * Self.cornerLean
        let corner = onLeft ? max(switcher.minX - lean, box.minX - Self.boxGap - bodyWidth) : min(switcher.maxX + lean, box.maxX + Self.boxGap + bodyWidth) - bodyWidth
        let beside = onLeft ? box.maxX + Self.boxGap : box.minX - Self.boxGap - bodyWidth
        let reach = (switcher.minX - lean)...(switcher.maxX + lean - bodyWidth)
        if let x = [corner, beside].first(where: { reach.contains($0) && isFree($0) }) {
            return CGRect(origin: CGPoint(x: x - margin, y: home.minY), size: home.size)
        }
        guard box.maxY + Self.bodyHeight * scale <= screenTop else { return home }
        let x = min(max(home.minX, box.minX), max(box.minX, box.maxX - home.width))
        return CGRect(origin: CGPoint(x: x, y: box.maxY - Self.edgeY * scale), size: home.size)
    }

    /// `headroom`: from the edge to the top of the tallest hat or name. Under a switcher that reaches too close to the top of
    /// the screen, the puppies stand on both sides of it instead, on the same floor.
    static func fit(switcher: CGRect, screen: CGRect, cornerRadius: CGFloat, headroom: CGFloat = bodyHeight) -> PuppyLayout {
        let above = min(fullScale, (screen.maxY - switcher.maxY) / headroom)
        let beside = min(fullScale, (min(switcher.minX - screen.minX, screen.maxX - switcher.maxX) - sideGap * 2) / canvas.width)
        if above < comfortableScale, beside >= 1, beside > above {
            let size = CGSize(width: canvas.width * beside, height: canvas.height * beside), y = switcher.minY - edgeY * beside
            return PuppyLayout(scale: beside, right: CGRect(origin: CGPoint(x: switcher.maxX + sideGap, y: y), size: size),
                left: CGRect(origin: CGPoint(x: switcher.minX - sideGap - size.width, y: y), size: size), isBeside: true)
        }
        let scale = max(leastScale, above)
        let size = CGSize(width: canvas.width * scale, height: canvas.height * scale)
        let y = switcher.maxY - edgeY * scale
        let inset = cornerRadius - sideMargin * scale
        let right = CGRect(origin: CGPoint(x: max(switcher.minX, switcher.maxX - inset - size.width), y: y), size: size)
        let left = CGRect(origin: CGPoint(x: switcher.minX + inset, y: y), size: size)
        return PuppyLayout(scale: scale, right: right, left: left.maxX <= right.minX ? left : nil)
    }
}
