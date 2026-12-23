import Cocoa

/// The puppy, drawn with vector layers on a fixed canvas (y up). `edgeY` is the line it sits on.
class PuppyView: NSView {
    static let canvas = PuppyLayout.canvas
    static let edgeY = PuppyLayout.edgeY
    private static let ink = NSColor(red: 0.23, green: 0.16, blue: 0.39, alpha: 1).cgColor
    private static let fur = NSColor(red: 1, green: 0.97, blue: 0.94, alpha: 1).cgColor
    private static let caramel = NSColor(red: 0.9, green: 0.62, blue: 0.38, alpha: 1).cgColor
    private static let patchColor = NSColor(red: 0.97, green: 0.81, blue: 0.64, alpha: 1).cgColor
    private static let pink = NSColor(red: 1, green: 0.5, blue: 0.6, alpha: 1).cgColor
    private static let blush = NSColor(red: 1, green: 0.62, blue: 0.69, alpha: 0.75).cgColor
    private static let tearColor = NSColor(red: 0.45, green: 0.75, blue: 1, alpha: 1).cgColor
    private static let gold = NSColor(red: 1, green: 0.8, blue: 0.25, alpha: 1).cgColor
    private static let eyeCenters = [CGPoint(x: 60, y: 66), CGPoint(x: 90, y: 66)]
    private let dog = PuppyView.group(CGPoint(x: 75, y: edgeY))
    private let head = PuppyView.group(CGPoint(x: 75, y: 36))
    private let tail = PuppyView.shape(CGPoint(x: 100, y: 26))
    private let ears = [PuppyView.shape(CGPoint(x: 52, y: 90)), PuppyView.shape(CGPoint(x: 98, y: 90))]
    private let eyes = PuppyView.eyeCenters.map { PuppyView.shape($0) }
    private let shines = PuppyView.eyeCenters.map { PuppyView.shape($0) }
    private let brows = PuppyView.shape(CGPoint(x: 75, y: 78))
    private let mouth = PuppyView.shape(CGPoint(x: 75, y: 47))
    private let tongue = PuppyView.shape(CGPoint(x: 75, y: 47))
    private let effects = PuppyView.group(CGPoint(x: 75, y: 65))
    private(set) var mood: PuppyMood?
    private let root = CALayer()
    private var mirrored = false
    private var drawingScale = CGFloat(1)

    override var isOpaque: Bool { false }

    convenience init(mirrored: Bool = false) {
        self.init(frame: CGRect(origin: .zero, size: Self.canvas))
        self.mirrored = mirrored
        layer = CALayer()
        wantsLayer = true
        buildDog()
        root.bounds = bounds
        root.anchorPoint = .zero
        // two puppies moving in lockstep look mechanical
        root.speed = mirrored ? 0.9 : 1
        root.addSublayer(dog)
        root.addSublayer(effects)
        layer!.addSublayer(root)
        setDrawingScale(1)
    }

    func setDrawingScale(_ scale: CGFloat) {
        drawingScale = scale
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.position = CGPoint(x: mirrored ? Self.canvas.width * scale : 0, y: 0)
        root.transform = CATransform3DMakeScale(mirrored ? -scale : scale, scale, 1)
        applyScale(to: root)
        CATransaction.commit()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        applyScale(to: root)
    }

    private func applyScale(to layer: CALayer) {
        layer.contentsScale = (window?.backingScaleFactor ?? 2) * drawingScale
        layer.sublayers?.forEach { applyScale(to: $0) }
    }

    func show(_ mood: PuppyMood, animated: Bool) {
        guard mood != self.mood else { return }
        self.mood = mood
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stopAnimating()
        pose(mood)
        if animated { animate(mood) }
        addEffects(mood, animated: animated)
        applyScale(to: effects)
        CATransaction.commit()
    }

    func reset() {
        stopAnimating()
        mood = nil
    }

    /// One jump toward the new selection. `direction` is 1 for right, -1 for left.
    func hop(_ direction: CGFloat) {
        guard dog.animation(forKey: "jump") == nil else { return }
        let duration = 0.62
        let jump = Self.bounce([0, 0, 42, 0, 14, 0], [0, 0.1, 0.4, 0.7, 0.85, 1], duration)
        let squash = Self.keyframes("transform.scale.y", [1, 0.82, 1.1, 1, 0.84, 1.04, 0.94, 1], [0, 0.1, 0.22, 0.6, 0.72, 0.85, 0.96, 1], duration)
        let lean = Self.keyframes("transform.rotation.z", [0, -0.16 * direction * (mirrored ? -1 : 1), 0], [0, 0.4, 1], duration)
        [("jump", jump), ("squash", squash), ("lean", lean)].forEach { dog.add($1, forKey: $0) }
    }

    private func stopAnimating() {
        ([dog, head, tail, brows, mouth, tongue] + ears + eyes + shines).forEach { $0.removeAllAnimations() }
        effects.sublayers?.forEach { $0.removeFromSuperlayer() }
    }

    // MARK: - Drawing

    private static func group(_ pivot: CGPoint) -> CALayer { place(CALayer(), pivot) }

    private static func shape(_ pivot: CGPoint) -> CAShapeLayer { place(CAShapeLayer(), pivot) }

    /// Every layer spans the canvas, so all paths share its coordinates while each rotates around its own pivot.
    private static func place<T: CALayer>(_ layer: T, _ pivot: CGPoint) -> T {
        layer.bounds = CGRect(origin: .zero, size: canvas)
        layer.anchorPoint = CGPoint(x: pivot.x / canvas.width, y: pivot.y / canvas.height)
        layer.position = pivot
        return layer
    }

    private static func filled(_ path: CGPath, _ color: CGColor) -> CAShapeLayer {
        let layer = shape(.zero)
        layer.path = path
        layer.fillColor = color
        return layer
    }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    private static func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    private static func path(_ build: (CGMutablePath) -> Void) -> CGPath {
        let path = CGMutablePath()
        build(path)
        return path
    }

    private func buildDog() {
        dog.shadowColor = NSColor.black.cgColor
        dog.shadowOpacity = 0.22
        dog.shadowRadius = 4
        dog.shadowOffset = CGSize(width: 0, height: -2)
        tail.path = Self.path {
            $0.move(to: CGPoint(x: 98, y: 24))
            $0.addCurve(to: CGPoint(x: 122, y: 48), control1: CGPoint(x: 114, y: 22), control2: CGPoint(x: 126, y: 34))
        }
        stroke(tail, Self.caramel, 10)
        dog.addSublayer(tail)
        dog.addSublayer(Self.filled(Self.rounded(CGRect(x: 48, y: Self.edgeY - 3, width: 54, height: 34), 15), Self.fur))
        buildHead()
        dog.addSublayer(head)
        for x in [CGFloat(57), 93] {
            let paw = Self.filled(Self.rounded(CGRect(x: x - 9, y: Self.edgeY - 11, width: 18, height: 19), 9), Self.fur)
            paw.strokeColor = NSColor(red: 0.93, green: 0.83, blue: 0.77, alpha: 1).cgColor
            paw.lineWidth = 1
            dog.addSublayer(paw)
        }
    }

    private func buildHead() {
        let face = Self.rounded(CGRect(x: 40, y: 33, width: 70, height: 62), 25)
        head.addSublayer(Self.filled(face, Self.fur))
        let patch = Self.filled(Self.oval(91, 68, 14, 17), Self.patchColor)
        head.addSublayer(patch)
        head.addSublayer(Self.filled(Self.oval(49, 53, 5.5, 3.5), Self.blush))
        head.addSublayer(Self.filled(Self.oval(101, 53, 5.5, 3.5), Self.blush))
        head.addSublayer(Self.filled(Self.oval(75, 50, 16, 11.5), NSColor.white.cgColor))
        [tongue, mouth, brows].forEach { head.addSublayer($0) }
        head.addSublayer(Self.filled(Self.path {
            $0.move(to: CGPoint(x: 69, y: 58))
            $0.addQuadCurve(to: CGPoint(x: 81, y: 58), control: CGPoint(x: 75, y: 61))
            $0.addQuadCurve(to: CGPoint(x: 75, y: 51), control: CGPoint(x: 82, y: 53))
            $0.addQuadCurve(to: CGPoint(x: 69, y: 58), control: CGPoint(x: 68, y: 53))
        }, Self.ink))
        zip(eyes, shines).forEach { head.addSublayer($0); head.addSublayer($1) }
        ears[0].path = earPath(mirrored: false)
        ears[1].path = earPath(mirrored: true)
        ears.forEach { $0.fillColor = Self.caramel; head.addSublayer($0) }
    }

    private func earPath(mirrored: Bool) -> CGPath {
        let x: (CGFloat) -> CGFloat = { mirrored ? 150 - $0 : $0 }
        return Self.path {
            $0.move(to: CGPoint(x: x(57), y: 95))
            $0.addCurve(to: CGPoint(x: x(33), y: 88), control1: CGPoint(x: x(51), y: 101), control2: CGPoint(x: x(39), y: 99))
            $0.addCurve(to: CGPoint(x: x(32), y: 65), control1: CGPoint(x: x(28), y: 79), control2: CGPoint(x: x(27), y: 69))
            $0.addCurve(to: CGPoint(x: x(46), y: 74), control1: CGPoint(x: x(37), y: 61), control2: CGPoint(x: x(43), y: 66))
            $0.addCurve(to: CGPoint(x: x(57), y: 95), control1: CGPoint(x: x(49), y: 81), control2: CGPoint(x: x(62), y: 83))
            $0.closeSubpath()
        }
    }

    private func stroke(_ layer: CAShapeLayer, _ color: CGColor, _ width: CGFloat) {
        layer.fillColor = nil
        layer.strokeColor = color
        layer.lineWidth = width
        layer.lineCap = .round
        layer.lineJoin = .round
    }

    // MARK: - Expressions

    private func pose(_ mood: PuppyMood) {
        poseEyes(mood)
        poseMouth(mood)
        poseBrows(mood)
        let earAngle: CGFloat = [.excited: -0.35, .playful: -0.15, .sad: 0.22, .sleeping: 0.12, .sleepy: 0.1][mood] ?? 0
        ears[0].transform = CATransform3DMakeRotation(earAngle, 0, 0, 1)
        ears[1].transform = CATransform3DMakeRotation(-earAngle, 0, 0, 1)
        let tailAngle: CGFloat = [.sad: -0.95, .sleeping: -0.7, .sleepy: -0.4][mood] ?? 0
        tail.transform = CATransform3DMakeRotation(tailAngle, 0, 0, 1)
        let drop: CGFloat = [.sleeping: -7, .sad: -3, .sleepy: -2][mood] ?? 0
        let tilt: CGFloat = [.curious: 0.2, .sleeping: 0.1][mood] ?? 0
        head.transform = CATransform3DRotate(CATransform3DMakeTranslation(0, drop, 0), tilt, 0, 0, 1)
    }

    private func poseEyes(_ mood: PuppyMood) {
        for (i, c) in Self.eyeCenters.enumerated() {
            shines[i].path = nil
            switch mood {
            case .happy, .curious, .sad:
                eyes[i].path = Self.oval(c.x, c.y, 5, 6.5)
                fill(eyes[i], Self.ink)
                shines[i].path = shine(c, big: mood == .sad)
                fill(shines[i], NSColor.white.cgColor)
            case .playful, .excited:
                eyes[i].path = arc(c, up: true)
                stroke(eyes[i], Self.ink, 3)
            case .sleeping:
                eyes[i].path = arc(c, up: false)
                stroke(eyes[i], Self.ink, 2.6)
            case .sleepy:
                eyes[i].path = halfEye(c)
                fill(eyes[i], Self.ink)
            case .love:
                eyes[i].path = heart(c, 7.5)
                fill(eyes[i], Self.pink)
            }
        }
    }

    private func fill(_ layer: CAShapeLayer, _ color: CGColor) {
        layer.fillColor = color
        layer.strokeColor = nil
    }

    private func shine(_ c: CGPoint, big: Bool) -> CGPath {
        Self.path {
            $0.addPath(Self.oval(c.x + 1.7, c.y + 2.6, big ? 2.5 : 1.9, big ? 2.5 : 1.9))
            $0.addPath(Self.oval(c.x - 1.6, c.y - 2.6, big ? 1.5 : 0.9, big ? 1.5 : 0.9))
        }
    }

    private func arc(_ c: CGPoint, up: Bool) -> CGPath {
        let bend: CGFloat = up ? 7 : -6
        return Self.path {
            $0.move(to: CGPoint(x: c.x - 5.5, y: c.y - bend * 0.25))
            $0.addQuadCurve(to: CGPoint(x: c.x + 5.5, y: c.y - bend * 0.25), control: CGPoint(x: c.x, y: c.y + bend))
        }
    }

    private func halfEye(_ c: CGPoint) -> CGPath {
        Self.path {
            $0.move(to: CGPoint(x: c.x - 5.5, y: c.y))
            $0.addLine(to: CGPoint(x: c.x + 5.5, y: c.y))
            $0.addCurve(to: CGPoint(x: c.x - 5.5, y: c.y), control1: CGPoint(x: c.x + 5, y: c.y - 7.5), control2: CGPoint(x: c.x - 5, y: c.y - 7.5))
        }
    }

    private func heart(_ c: CGPoint, _ r: CGFloat) -> CGPath {
        Self.path {
            $0.move(to: CGPoint(x: c.x, y: c.y - r))
            $0.addCurve(to: CGPoint(x: c.x, y: c.y + r * 0.5), control1: CGPoint(x: c.x - r * 1.9, y: c.y + r * 0.3), control2: CGPoint(x: c.x - r * 0.7, y: c.y + r * 1.5))
            $0.addCurve(to: CGPoint(x: c.x, y: c.y - r), control1: CGPoint(x: c.x + r * 0.7, y: c.y + r * 1.5), control2: CGPoint(x: c.x + r * 1.9, y: c.y + r * 0.3))
        }
    }

    private func poseMouth(_ mood: PuppyMood) {
        tongue.path = nil
        stroke(mouth, Self.ink, 2.4)
        switch mood {
        case .sad:
            mouth.path = Self.path {
                $0.move(to: CGPoint(x: 69, y: 43))
                $0.addQuadCurve(to: CGPoint(x: 81, y: 43), control: CGPoint(x: 75, y: 50))
            }
        case .sleepy:
            mouth.path = Self.oval(75, 45, 3.6, 4.2)
            fill(mouth, Self.ink)
        case .curious:
            mouth.path = Self.oval(75, 45.5, 2.4, 2.4)
            fill(mouth, Self.ink)
        case .happy, .playful, .excited, .love, .sleeping:
            mouth.path = smile()
        }
        guard mood == .playful || mood == .excited || mood == .love else { return }
        let length: CGFloat = mood == .excited ? 12 : 8.5
        tongue.path = Self.rounded(CGRect(x: 70.8, y: 48 - length, width: 8.4, height: length), 4.2)
        fill(tongue, Self.pink)
    }

    private func smile() -> CGPath {
        Self.path {
            $0.move(to: CGPoint(x: 66, y: 49))
            $0.addQuadCurve(to: CGPoint(x: 75, y: 49.5), control: CGPoint(x: 70.5, y: 42))
            $0.addQuadCurve(to: CGPoint(x: 84, y: 49), control: CGPoint(x: 79.5, y: 42))
        }
    }

    private func poseBrows(_ mood: PuppyMood) {
        guard mood == .sad || mood == .curious else { brows.path = nil; return }
        stroke(brows, Self.ink, 2.2)
        let inner: CGFloat = mood == .sad ? 80 : 77
        let outer: CGFloat = 76
        brows.path = Self.path {
            $0.move(to: CGPoint(x: 55, y: outer))
            $0.addLine(to: CGPoint(x: 64, y: inner))
            $0.move(to: CGPoint(x: 86, y: inner + (mood == .curious ? 4 : 0)))
            $0.addLine(to: CGPoint(x: 95, y: outer + (mood == .curious ? 4 : 0)))
        }
    }

    // MARK: - Movements

    private static func keyframes(_ keyPath: String, _ values: [CGFloat], _ times: [Double], _ duration: Double, additive: Bool = true) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.keyTimes = times.map { NSNumber(value: $0) }
        animation.duration = duration
        animation.timingFunctions = values.dropFirst().map { _ in CAMediaTimingFunction(name: .easeInEaseOut) }
        animation.isAdditive = additive && !keyPath.contains("scale")
        return animation
    }

    /// Heights of a jump, alternating ground and top: fast off the ground, slow at the top.
    private static func bounce(_ heights: [CGFloat], _ times: [Double], _ duration: Double) -> CAKeyframeAnimation {
        let animation = keyframes("transform.translation.y", heights, times, duration)
        animation.timingFunctions = zip(heights, heights.dropFirst()).map { CAMediaTimingFunction(name: $1 > $0 ? .easeOut : .easeIn) }
        return animation
    }

    private func bounceForever(_ heights: [CGFloat], _ times: [Double], _ duration: Double) {
        let animation = Self.bounce(heights, times, duration)
        animation.repeatCount = .infinity
        dog.add(animation, forKey: "bounce")
    }

    private func loop(_ layer: CALayer, _ keyPath: String, _ values: [CGFloat], _ times: [Double], _ duration: Double) {
        let animation = Self.keyframes(keyPath, values, times, duration)
        animation.repeatCount = .infinity
        layer.add(animation, forKey: keyPath)
    }

    private func sway(_ layer: CALayer, _ amount: CGFloat, _ duration: Double) {
        loop(layer, "transform.rotation.z", [0, amount, 0, -amount, 0], [0, 0.25, 0.5, 0.75, 1], duration)
    }

    private func animate(_ mood: PuppyMood) {
        switch mood {
        case .happy:
            sway(tail, 0.25, 0.9)
            bounceForever([0, 0, 20, 0, 9, 0], [0, 0.62, 0.76, 0.88, 0.95, 1], 2.2)
            breathe(2.4)
            blink(3.4)
        case .playful:
            sway(tail, 0.5, 0.32)
            sway(head, 0.05, 0.64)
            flapEars(0.18, 0.4)
            pant(0.4)
        case .excited:
            sway(tail, 0.65, 0.2)
            sway(head, 0.09, 0.36)
            flapEars(0.4, 0.26)
            pant(0.24)
            bounceForever([0, 26, 0], [0, 0.5, 1], 0.46)
        case .curious:
            loop(head, "transform.rotation.z", [0, 0, -0.4, -0.4, 0], [0, 0.35, 0.5, 0.85, 1], 2.8)
            sway(tail, 0.15, 1.4)
            blink(2.6)
        case .love:
            sway(tail, 0.45, 0.4)
            sway(head, 0.08, 1.2)
            eyes.forEach { loop($0, "transform.scale", [1, 1.22, 1], [0, 0.4, 1], 0.6) }
            pant(0.6)
        case .sad:
            loop(head, "transform.rotation.z", [0, 0.06, 0, -0.06, 0], [0, 0.25, 0.5, 0.75, 1], 3.2)
            breathe(3.2)
            blink(2.8)
        case .sleepy:
            loop(head, "transform.translation.y", [0, -6, -6, 0, 0], [0, 0.45, 0.55, 0.65, 1], 2.6)
            loop(mouth, "transform.scale", [0.6, 1.7, 1.7, 0.6, 0.6], [0, 0.3, 0.45, 0.6, 1], 2.6)
        case .sleeping:
            breathe(3)
            loop(head, "transform.translation.y", [0, 1.6, 0], [0, 0.5, 1], 3)
        }
    }

    private func breathe(_ duration: Double) {
        loop(dog, "transform.scale.y", [1, 1.025, 1], [0, 0.5, 1], duration)
    }

    private func blink(_ duration: Double) {
        (eyes + shines).forEach { loop($0, "transform.scale.y", [1, 1, 0.08, 1, 1], [0, 0.9, 0.93, 0.97, 1], duration) }
    }

    private func flapEars(_ amount: CGFloat, _ duration: Double) {
        loop(ears[0], "transform.rotation.z", [0, -amount, 0], [0, 0.5, 1], duration)
        loop(ears[1], "transform.rotation.z", [0, amount, 0], [0, 0.5, 1], duration)
    }

    private func pant(_ duration: Double) {
        loop(tongue, "transform.scale.y", [1, 1.18, 1], [0, 0.5, 1], duration)
    }

    // MARK: - Little things floating around

    private func addEffects(_ mood: PuppyMood, animated: Bool) {
        switch mood {
        case .sleeping: addLetters(["z", "z", "Z"], CGPoint(x: 108, y: 88), animated)
        case .curious: addLetters(["?"], CGPoint(x: 136, y: 98), animated)
        case .love: addRising([heart(.zero, 6), heart(.zero, 4.5), heart(.zero, 5.5)], Self.pink, [30, 118, 106], animated)
        case .excited: addSparkles(animated)
        case .sad: addTear(animated)
        case .happy, .playful, .sleepy: break
        }
    }

    private func floating(_ layer: CALayer, _ position: CGPoint, _ index: Int, _ count: Int, _ animated: Bool) {
        layer.position = position
        effects.addSublayer(layer)
        guard animated else { return }
        layer.opacity = 0
        let duration = 2.1
        let rise = Self.keyframes("transform.translation.y", [0, 24], [0, 1], duration)
        let drift = Self.keyframes("transform.translation.x", [0, 5, 0, 5], [0, 0.33, 0.66, 1], duration)
        let fade = Self.keyframes("opacity", [0, 1, 1, 0], [0, 0.2, 0.65, 1], duration, additive: false)
        let group = CAAnimationGroup()
        group.animations = [rise, drift, fade]
        group.duration = duration
        group.repeatCount = .infinity
        group.timeOffset = duration * Double(index) / Double(count)
        layer.add(group, forKey: "float")
    }

    private func addLetters(_ letters: [String], _ origin: CGPoint, _ animated: Bool) {
        for (i, letter) in letters.enumerated() {
            let text = CATextLayer()
            let size = CGFloat(13 + i * 3)
            text.string = NSAttributedString(string: letter, attributes: [
                .font: NSFont.systemFont(ofSize: letters.count == 1 ? 24 : size, weight: .heavy),
                .foregroundColor: NSColor(red: 0.6, green: 0.53, blue: 1, alpha: 1)])
            text.bounds = CGRect(x: 0, y: 0, width: 26, height: 30)
            if mirrored { text.transform = CATransform3DMakeScale(-1, 1, 1) }
            let step = animated ? CGFloat(i) * 5 : CGFloat(i) * 10
            floating(text, CGPoint(x: origin.x + step, y: origin.y + (animated ? 0 : step)), i, letters.count, animated && letters.count > 1)
            if animated && letters.count == 1 { loop(text, "transform.translation.y", [0, 5, 0], [0, 0.5, 1], 1.1) }
        }
    }

    private func addRising(_ paths: [CGPath], _ color: CGColor, _ xs: [CGFloat], _ animated: Bool) {
        for (i, path) in paths.enumerated() {
            let shape = CAShapeLayer()
            shape.path = path
            shape.fillColor = color
            floating(shape, CGPoint(x: xs[i], y: 88 + CGFloat(i) * 5), i, paths.count, animated)
        }
    }

    private func addSparkles(_ animated: Bool) {
        for (i, point) in [CGPoint(x: 26, y: 102), CGPoint(x: 124, y: 106), CGPoint(x: 18, y: 72), CGPoint(x: 134, y: 78)].enumerated() {
            let star = CAShapeLayer()
            star.path = sparkle(i % 2 == 0 ? 7 : 5)
            star.fillColor = Self.gold
            star.position = point
            effects.addSublayer(star)
            guard animated else { continue }
            let twinkle = Self.keyframes("transform.scale", [0.2, 1.1, 0.2], [0, 0.5, 1], 0.6)
            twinkle.repeatCount = .infinity
            twinkle.timeOffset = Double(i) * 0.17
            star.add(twinkle, forKey: "twinkle")
        }
    }

    private func sparkle(_ r: CGFloat) -> CGPath {
        Self.path {
            $0.move(to: CGPoint(x: 0, y: r))
            for point in [CGPoint(x: r, y: 0), CGPoint(x: 0, y: -r), CGPoint(x: -r, y: 0), CGPoint(x: 0, y: r)] {
                $0.addQuadCurve(to: point, control: .zero)
            }
        }
    }

    private func addTear(_ animated: Bool) {
        let tear = CAShapeLayer()
        tear.path = Self.path {
            $0.move(to: CGPoint(x: 0, y: 6))
            $0.addCurve(to: CGPoint(x: 0, y: -4), control1: CGPoint(x: 5, y: 0), control2: CGPoint(x: 4, y: -4))
            $0.addCurve(to: CGPoint(x: 0, y: 6), control1: CGPoint(x: -4, y: -4), control2: CGPoint(x: -5, y: 0))
        }
        tear.fillColor = Self.tearColor
        tear.position = CGPoint(x: 55, y: 53)
        effects.addSublayer(tear)
        guard animated else { return }
        loop(tear, "transform.translation.y", [0, 0, -20], [0, 0.45, 1], 2)
        loop(tear, "opacity", [-1, 0, 0, -1], [0, 0.25, 0.75, 1], 2)
    }
}
