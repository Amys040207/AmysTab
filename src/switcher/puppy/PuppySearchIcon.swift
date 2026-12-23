import Cocoa

/// The puppy peeking through a magnifying glass, in place of the plain search icon.
enum PuppySearchIcon {
    private static let ink = ColorPalette.rgb(0x3B2963)
    private static let fur = ColorPalette.rgb(0xFFF7F0)
    private static let caramel = ColorPalette.rgb(0xE69E61)
    private static let patch = ColorPalette.rgb(0xF7CFA3)
    private static let pink = ColorPalette.rgb(0xFF9EB0)
    private static let glass = ColorPalette.rgb(0xD6EBFF)
    private static let rim = ColorPalette.rgb(0x7F6BF0)

    /// Drawn on a 64pt square, y up.
    static func image(_ side: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let scale = NSAffineTransform()
            scale.scale(by: rect.width / 64)
            scale.concat()
            drawHead()
            drawGlass()
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func drawHead() {
        fill(NSBezierPath(roundedRect: CGRect(x: 9, y: 10, width: 42, height: 44), xRadius: 19, yRadius: 19), fur, outlined: true)
        fill(oval(20, 37, 8, 9), patch)
        ear(11, 45, 28)
        ear(49, 45, -28)
        fill(oval(20, 35, 3.6, 4.4), ink)
        fill(oval(21.3, 36.8, 1.3, 1.3), .white)
        fill(oval(14.5, 25, 3.6, 2.3), pink)
        fill(oval(28, 27, 3.6, 2.7), ink)
        let smile = NSBezierPath()
        smile.move(to: CGPoint(x: 22.5, y: 21.5))
        smile.curve(to: CGPoint(x: 28, y: 22), controlPoint1: CGPoint(x: 23.5, y: 18), controlPoint2: CGPoint(x: 27, y: 18))
        smile.curve(to: CGPoint(x: 33.5, y: 21.5), controlPoint1: CGPoint(x: 29, y: 18), controlPoint2: CGPoint(x: 32.5, y: 18))
        stroke(smile, ink, 2.2)
    }

    /// The eye behind the glass looks bigger than the other one.
    private static func drawGlass() {
        let handle = NSBezierPath()
        handle.move(to: CGPoint(x: 50, y: 22))
        handle.line(to: CGPoint(x: 58, y: 9))
        stroke(handle, rim, 6.5)
        fill(oval(58, 9, 5, 5), fur, outlined: true)
        let lens = oval(42, 34, 13, 13)
        fill(lens, glass)
        fill(oval(41.5, 34, 6, 7.4), ink)
        fill(oval(43.8, 37, 2.3, 2.3), .white)
        fill(oval(39.6, 30.6, 1.2, 1.2), .white)
        stroke(lens, rim, 4)
    }

    private static func ear(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat) {
        let turn = NSAffineTransform()
        turn.translateX(by: x, yBy: y)
        turn.rotate(byDegrees: -angle)
        let path = oval(0, 0, 7, 12)
        path.transform(using: turn as AffineTransform)
        fill(path, caramel)
    }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    private static func fill(_ path: NSBezierPath, _ color: NSColor, outlined: Bool = false) {
        color.setFill()
        path.fill()
        if outlined { stroke(path, caramel.withAlphaComponent(0.55), 1.4) }
    }

    private static func stroke(_ path: NSBezierPath, _ color: NSColor, _ width: CGFloat) {
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.stroke()
    }
}
