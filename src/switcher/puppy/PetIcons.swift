import Cocoa

/// The menu bar and app icons of the animal the user picked. The puppy's are files, the other animals and the dressed ones in the menu bar are drawn.
enum PetIcons {
    private static let ink = ColorPalette.rgb(0x3B2963)
    private static let fur = ColorPalette.rgb(0xBDB4AF)
    private static let bar = ColorPalette.rgb(0x7F6BF0)

    private static var drawnOutfit: String?

    static func menubar(_ icon: MenubarIconPreference, side: CGFloat) -> NSImage {
        if icon == .leftPet || icon == .rightPet { return dressed(onLeft: icon == .leftPet, side) }
        let isDrawn = Pet.current != .dog && [.outlined, .filled, .colored].contains(icon)
        let image = isDrawn ? drawn(icon, side) : NSImage.initCopy("menubar-\(icon.indexAsString)")
        image.isTemplate = icon.isTemplate
        image.size = NSSize(width: side, height: side)
        return image
    }

    /// Something was put on or taken off, or a holiday came or went.
    static func outfitChanged() {
        let outfit = Pet.look + [true, false].map { PuppyCloset.outfit(onLeft: $0).joined(separator: ",") }.joined(separator: "|")
        guard drawnOutfit != outfit else { return }
        drawnOutfit = outfit
        if [.leftPet, .rightPet].contains(Preferences.menubarIcon) { Menubar.menubarIconCallback(nil) }
        GeneralTab.drawMenubarIcons()
    }

    /// One of the two, as it is dressed right now, with an outline that keeps white fur apart from a light menu bar.
    private static func dressed(onLeft: Bool, _ side: CGFloat) -> NSImage {
        let puppy = PuppyView(mirrored: onLeft)
        // balloons and guitars would be cut off at the edge
        puppy.wear(PuppyCloset.outfit(onLeft: onLeft).filter { ![.back, .toy].contains(Wardrobe.shared.item($0)?.slot) })
        puppy.show(.happy, animated: false)
        let size = NSSize(width: side, height: side), pixels = side * 2, line = pixels / 36
        guard let picture = puppy.picture(of: puppy.portrait, scale: (pixels - line * 2) / puppy.portrait.width, hasShadow: false),
            let context = CGContext(data: nil, width: Int(pixels), height: Int(pixels), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return NSImage(size: size) }
        let place = CGRect(x: line, y: line, width: pixels - line * 2, height: pixels - line * 2)
        for step in 0..<12 {
            let angle = CGFloat(step) * .pi / 6
            context.setShadow(offset: CGSize(width: cos(angle) * line, height: sin(angle) * line), blur: 0, color: ink.cgColor)
            context.draw(picture, in: place)
        }
        context.setShadow(offset: .zero, blur: 0, color: nil)
        context.draw(picture, in: place)
        return context.makeImage().map { NSImage(cgImage: $0, size: size) } ?? NSImage(size: size)
    }

    static var app: CGImage {
        let url = Bundle.main.url(forResource: Pet.current == .dog ? "app" : "app-" + Pet.current.rawValue, withExtension: "png")!
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
        return CGImageSourceCreateImageAtIndex(source, 0, nil)!
    }

    /// The icon of the running app. The one in Finder belongs to the signed files, and stays a puppy.
    static func applyToRunningApp() {
        NSApp.applicationIconImage = Pet.current == .dog ? nil : NSImage(cgImage: app, size: .zero)
    }

    /// Drawn on a 64pt square, y up.
    private static func drawn(_ icon: MenubarIconPreference, _ side: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: rect.width / 64, y: rect.height / 64)
            // holes are cut out of the icon alone, not out of what is behind it
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            PetIconPainter(context: context, icon: icon, pet: .current).draw()
            context.endTransparencyLayer()
            return true
        }
    }

    private struct PetIconPainter {
        let context: CGContext
        let icon: MenubarIconPreference
        let pet: Pet
        private var fur: NSColor { pet == .cat ? PetIcons.fur : pet == .hamster ? ColorPalette.rgb(0xF7BC78) : .white }
        private var isFilled: Bool { icon == .filled }
        private var isColored: Bool { icon == .colored }
        private var line: NSColor { isColored ? PetIcons.ink : .black }

        func draw() {
            shape(pet == .seal ? dome : pet == .rabbit ? longEared : pet == .hamster ? roundEared : silhouette, isColored ? fur : isFilled ? .black : nil)
            if isColored, pet == .hamster { ovals([(32, 33, 17, 9)], .white) }
            if isColored { ovals([(17, 33, 3.6, 2.4), (47, 33, 3.6, 2.4)], ColorPalette.rgb(0xFF9EB0)) }
            switch pet {
            case .seal: drawSealFace()
            case .rabbit: drawRabbitFace()
            case .hamster: drawHamsterFace()
            default: drawFace()
            }
            let box = CGPath(roundedRect: CGRect(x: 4, y: 3, width: 56, height: 20), cornerWidth: 5, cornerHeight: 5, transform: nil)
            shape(box, isColored ? PetIcons.bar : isFilled ? .black : nil, cutsOut: true)
            ovals([(26.5, 11, 1.9, 1.9), (32, 11, 1.9, 1.9), (37.5, 11, 1.9, 1.9)], isColored ? .white : isFilled ? nil : .black)
            for x in [CGFloat(19), 45] {
                shape(CGPath(ellipseIn: CGRect(x: x - 5.5, y: 17, width: 11, height: 11), transform: nil), isColored ? fur : isFilled ? .black : nil, cutsOut: true)
            }
        }

        private var silhouette: CGPath {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 12, y: 20))
            path.addCurve(to: CGPoint(x: 9, y: 42), control1: CGPoint(x: 8, y: 27), control2: CGPoint(x: 8, y: 35))
            path.addArc(tangent1End: CGPoint(x: 9.5, y: 64), tangent2End: CGPoint(x: 24, y: 53), radius: 2.6)
            path.addLine(to: CGPoint(x: 24, y: 53))
            path.addQuadCurve(to: CGPoint(x: 40, y: 53), control: CGPoint(x: 32, y: 54.5))
            path.addArc(tangent1End: CGPoint(x: 54.5, y: 64), tangent2End: CGPoint(x: 55, y: 42), radius: 2.6)
            path.addLine(to: CGPoint(x: 55, y: 42))
            path.addCurve(to: CGPoint(x: 52, y: 20), control1: CGPoint(x: 56, y: 35), control2: CGPoint(x: 56, y: 27))
            path.closeSubpath()
            return path
        }

        private var dome: CGPath {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 9, y: 20))
            path.addCurve(to: CGPoint(x: 32, y: 59), control1: CGPoint(x: 6, y: 42), control2: CGPoint(x: 15, y: 59))
            path.addCurve(to: CGPoint(x: 55, y: 20), control1: CGPoint(x: 49, y: 59), control2: CGPoint(x: 58, y: 42))
            path.closeSubpath()
            return path
        }

        private var longEared: CGPath {
            Wardrobe.path("M11,20 C8,30 11,39 17,43 C12,52 12,61 18,62 C24,62 27,53 28,46 C30.5,46.6 33.5,46.6 36,46 C37,53 40,62 46,62 C52,61 52,52 47,43 C53,39 56,30 53,20 Z".split(separator: " ").map(String.init)[...], .identity)
        }

        private var roundEared: CGPath {
            Wardrobe.path("M9,20 C4,30 5,41 10,47 C4,52 7,62 15,62 C19,62 22,60 23,56 C29,57.6 35,57.6 41,56 C42,60 45,62 49,62 C57,62 60,52 54,47 C59,41 60,30 55,20 Z".split(separator: " ").map(String.init)[...], .identity)
        }

        private func drawHamsterFace() {
            let mark: NSColor? = isFilled ? nil : line, pink = ColorPalette.rgb(0xFF9EB0)
            if isColored { ovals([(14.5, 54.5, 3, 3), (49.5, 54.5, 3, 3)], pink) }
            ovals([(22, 41, 3, 3.7), (42, 41, 3, 3.7)], mark)
            ovals([(32, 37.5, 2.6, 1.9)], isColored ? pink : mark)
            drawSmile(34.5, mark)
        }

        private func drawSmile(_ y: CGFloat, _ mark: NSColor?) {
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: 27.5, y: y - 0.5))
            mouth.addQuadCurve(to: CGPoint(x: 32, y: y), control: CGPoint(x: 29.5, y: y - 4))
            mouth.addQuadCurve(to: CGPoint(x: 36.5, y: y - 0.5), control: CGPoint(x: 34.5, y: y - 4))
            stroke(mouth, mark, 2)
        }

        private func drawRabbitFace() {
            let mark: NSColor? = isFilled ? nil : line, pink = ColorPalette.rgb(0xFF9EB0)
            if isColored {
                let inner = CGMutablePath()
                for side in [CGFloat(-1), 1] {
                    inner.move(to: CGPoint(x: 32 + side * 12, y: 48))
                    inner.addLine(to: CGPoint(x: 32 + side * 13.4, y: 56))
                }
                stroke(inner, pink, 3)
            }
            ovals([(22.5, 38, 2.9, 3.6), (41.5, 38, 2.9, 3.6)], mark)
            ovals([(32, 35, 2.6, 1.9)], isColored ? pink : mark)
            drawSmile(32, mark)
        }

        private func drawSealFace() {
            let mark: NSColor? = isFilled ? nil : line
            if isColored { ovals([(32, 33, 10, 6.5)], ColorPalette.rgb(0xD5D8E4)) }
            ovals([(21, 41, 3.2, 3.9), (43, 41, 3.2, 3.9)], mark)
            ovals([(32, 37.5, 4, 2.7)], mark)
            let mouth = CGMutablePath()
            for side in [CGFloat(-1), 1] {
                mouth.move(to: CGPoint(x: 32, y: 34))
                mouth.addQuadCurve(to: CGPoint(x: 32 + side * 5, y: 31), control: CGPoint(x: 32 + side, y: 30))
                mouth.move(to: CGPoint(x: 32 + side * 14, y: 33.5))
                mouth.addLine(to: CGPoint(x: 32 + side * 18, y: 34))
            }
            stroke(mouth, mark, 2)
        }

        private func drawFace() {
            let mark: NSColor? = isFilled ? nil : line
            ovals([(23, 39, 2.9, 3.7), (41, 39, 2.9, 3.7)], mark)
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: 27, y: 32.5))
            mouth.addQuadCurve(to: CGPoint(x: 32, y: 32.5), control: CGPoint(x: 29.5, y: 28.5))
            mouth.addQuadCurve(to: CGPoint(x: 37, y: 32.5), control: CGPoint(x: 34.5, y: 28.5))
            stroke(mouth, mark, 2.2)
            let stripes = CGMutablePath()
            for (x, y) in [(CGFloat(27), CGFloat(47.5)), (32, 45.5), (37, 47.5)] {
                stripes.move(to: CGPoint(x: x, y: 51.5))
                stripes.addLine(to: CGPoint(x: x, y: y))
            }
            stroke(stripes, isColored ? ColorPalette.rgb(0x857A75) : mark, 2.4)
        }

        /// Outlined, over a hole when something is behind it. A filled icon keeps a gap around the part instead.
        private func shape(_ path: CGPath, _ fill: NSColor?, cutsOut: Bool = false) {
            if cutsOut {
                context.addPath(path)
                context.setBlendMode(.clear)
                context.setLineWidth(isFilled ? 5 : 0.1)
                context.drawPath(using: .fillStroke)
                context.setBlendMode(.normal)
            }
            if let fill {
                context.addPath(path)
                context.setFillColor(fill.cgColor)
                context.fillPath()
            }
            if !isFilled { stroke(path, line, 3) }
        }

        private func stroke(_ path: CGPath, _ color: NSColor?, _ width: CGFloat) {
            context.setBlendMode(color == nil ? .clear : .normal)
            context.setStrokeColor((color ?? .black).cgColor)
            context.setLineWidth(width)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.addPath(path)
            context.strokePath()
            context.setBlendMode(.normal)
        }

        private func ovals(_ all: [(CGFloat, CGFloat, CGFloat, CGFloat)], _ color: NSColor?) {
            context.setBlendMode(color == nil ? .clear : .normal)
            context.setFillColor((color ?? .black).cgColor)
            all.forEach { context.fillEllipse(in: CGRect(x: $0.0 - $0.2, y: $0.1 - $0.3, width: $0.2 * 2, height: $0.3 * 2)) }
            context.setBlendMode(.normal)
        }
    }
}
