import Cocoa

/// The puppy, the cat, the seal, the rabbit or the hamster peeking through a magnifying glass, in place of the plain search icon.
enum PuppySearchIcon {
    private static let ink = ColorPalette.rgb(0x3B2963)
    private static let fur = ColorPalette.rgb(0xFFF7F0)
    private static let caramel = ColorPalette.rgb(0xE69E61)
    private static let patch = ColorPalette.rgb(0xF7CFA3)
    private static let pink = ColorPalette.rgb(0xFF9EB0)
    private static let glass = ColorPalette.rgb(0xD6EBFF)
    private static let rim = ColorPalette.rgb(0x7F6BF0)

    private static let gray = ColorPalette.rgb(0xBDB4AF)
    private static let dark = ColorPalette.rgb(0x857A75)
    private static let frost = ColorPalette.rgb(0xCDD1E0)
    private static let muzzle = ColorPalette.rgb(0xDAD3CE)

    /// Drawn on a 64pt square, y up.
    static func image(_ side: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let scale = NSAffineTransform()
            scale.scale(by: rect.width / 64)
            scale.concat()
            switch Pet.current {
            case .dog: drawHead()
            case .cat: drawCat()
            case .seal: drawSeal()
            case .rabbit: drawRabbit()
            case .hamster: drawHamster()
            }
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
        drawFace()
        fill(oval(28, 27, 3.6, 2.7), ink)
    }

    private static func drawCat() {
        for (base, tip, end) in [(CGPoint(x: 10, y: 34), CGPoint(x: 11, y: 62), CGPoint(x: 29, y: 50)), (CGPoint(x: 50, y: 34), CGPoint(x: 49, y: 62), CGPoint(x: 31, y: 50))] {
            let ear = NSBezierPath()
            ear.move(to: base)
            ear.line(to: tip)
            ear.line(to: end)
            ear.close()
            ear.lineJoinStyle = .round
            fill(ear, gray)
            stroke(ear, gray, 3)
        }
        fill(NSBezierPath(roundedRect: CGRect(x: 8, y: 10, width: 44, height: 44), xRadius: 20, yRadius: 20), gray)
        for (x, bottom) in [(CGFloat(24), CGFloat(47)), (30, 45), (36, 47)] { line(CGPoint(x: x, y: 52), CGPoint(x: x, y: bottom), dark, 3) }
        fill(oval(28, 23, 10, 7), muzzle)
        line(CGPoint(x: 11, y: 28), CGPoint(x: 2, y: 30), ink, 1.6)
        line(CGPoint(x: 11, y: 23), CGPoint(x: 2, y: 22), ink, 1.6)
        drawFace()
        fill(oval(28, 27, 3, 2.2), pink)
    }

    private static func drawSeal() {
        let dome = NSBezierPath()
        dome.move(to: CGPoint(x: 8, y: 22))
        dome.curve(to: CGPoint(x: 30, y: 58), controlPoint1: CGPoint(x: 5, y: 44), controlPoint2: CGPoint(x: 13, y: 58))
        dome.curve(to: CGPoint(x: 52, y: 22), controlPoint1: CGPoint(x: 47, y: 58), controlPoint2: CGPoint(x: 55, y: 44))
        dome.curve(to: CGPoint(x: 8, y: 22), controlPoint1: CGPoint(x: 51, y: 6), controlPoint2: CGPoint(x: 9, y: 6))
        fill(dome, .white)
        stroke(dome, frost, 1.4)
        fill(oval(18, 45, 2.8, 1.8), frost)
        fill(oval(28, 23, 10, 7), frost)
        line(CGPoint(x: 15, y: 22), CGPoint(x: 8, y: 23.5), dark, 1.4)
        line(CGPoint(x: 15, y: 18.5), CGPoint(x: 9, y: 16.5), dark, 1.4)
        drawFace()
        fill(oval(28, 27, 3.6, 2.6), ink)
    }

    private static func drawRabbit() {
        for (x, angle) in [(CGFloat(19), CGFloat(-9)), (38, 9)] {
            let turn = NSAffineTransform()
            turn.translateX(by: x, yBy: 48)
            turn.rotate(byDegrees: -angle)
            for (path, color) in [(oval(0, 0, 6.5, 14.5), NSColor.white), (oval(0, 1, 3, 10), pink)] {
                path.transform(using: turn as AffineTransform)
                fill(path, color)
                if color == .white { stroke(path, frost, 1.4) }
            }
        }
        let face = NSBezierPath(roundedRect: CGRect(x: 7, y: 7, width: 46, height: 41), xRadius: 21, yRadius: 20)
        fill(face, .white)
        stroke(face, frost, 1.4)
        let teeth = NSBezierPath(roundedRect: CGRect(x: 25.4, y: 14.6, width: 5.2, height: 5), xRadius: 1.4, yRadius: 1.4)
        fill(teeth, .white)
        stroke(teeth, dark, 1)
        drawFace()
        fill(oval(28, 27, 3, 2.1), pink)
    }

    private static func drawHamster() {
        for x in [CGFloat(13), 45] {
            fill(oval(x, 50, 8.5, 8.5), caramel)
            fill(oval(x, 50, 5, 5), pink)
        }
        fill(NSBezierPath(roundedRect: CGRect(x: 5, y: 9, width: 50, height: 44), xRadius: 23, yRadius: 21), ColorPalette.rgb(0xF7BC78))
        let face = NSBezierPath()
        face.move(to: CGPoint(x: 30, y: 50))
        face.curve(to: CGPoint(x: 9, y: 25), controlPoint1: CGPoint(x: 27, y: 32), controlPoint2: CGPoint(x: 9, y: 36))
        face.curve(to: CGPoint(x: 51, y: 25), controlPoint1: CGPoint(x: 9, y: 8), controlPoint2: CGPoint(x: 51, y: 8))
        face.curve(to: CGPoint(x: 30, y: 50), controlPoint1: CGPoint(x: 51, y: 36), controlPoint2: CGPoint(x: 33, y: 32))
        fill(face, .white)
        drawFace()
        fill(oval(28, 27, 3, 2.1), pink)
    }

    private static func line(_ from: CGPoint, _ to: CGPoint, _ color: NSColor, _ width: CGFloat) {
        let path = NSBezierPath()
        path.move(to: from)
        path.line(to: to)
        stroke(path, color, width)
    }

    private static func drawFace() {
        fill(oval(20, 35, 3.6, 4.4), ink)
        fill(oval(21.3, 36.8, 1.3, 1.3), .white)
        fill(oval(14.5, 25, 3.6, 2.3), pink)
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
