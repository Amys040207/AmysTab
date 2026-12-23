import Foundation

/// Where the puppies sit on the switcher's top edge. See `PuppySpecs.md`.
struct PuppyLayout: Equatable {
    static let canvas = CGSize(width: 150, height: 130)
    static let edgeY = CGFloat(18)
    static let fullScale = CGFloat(1.6)
    /// Edge to the top of the ears, with a bit of room to hop.
    private static let bodyHeight = CGFloat(90)
    /// Empty canvas beside the tail, which may stick out past the rounded corner.
    private static let sideMargin = CGFloat(20)
    let scale: CGFloat
    let right: CGRect
    let left: CGRect?

    static func fit(switcher: CGRect, screenTop: CGFloat, cornerRadius: CGFloat) -> PuppyLayout {
        let scale = min(fullScale, max(1, (screenTop - switcher.maxY) / bodyHeight))
        let size = CGSize(width: canvas.width * scale, height: canvas.height * scale)
        let y = switcher.maxY - edgeY * scale
        let inset = cornerRadius - sideMargin * scale
        let right = CGRect(origin: CGPoint(x: max(switcher.minX, switcher.maxX - inset - size.width), y: y), size: size)
        let left = CGRect(origin: CGPoint(x: switcher.minX + inset, y: y), size: size)
        return PuppyLayout(scale: scale, right: right, left: left.maxX <= right.minX ? left : nil)
    }
}
