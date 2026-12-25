import Cocoa

/// The puppy, the cat, the seal, the rabbit or the hamster, drawn with vector layers on a fixed canvas (y up). `edgeY` is the line it sits on.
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
    private static let red = NSColor(red: 0.95, green: 0.3, blue: 0.35, alpha: 1).cgColor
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
    private var worn = [Wardrobe.Slot: CALayer]()
    private var coat = [[CAShapeLayer]]()
    private(set) var outfit = [String]()
    private var turned = Set<Wardrobe.Slot>()
    private var name = ""
    private var nameTag: CALayer?
    /// From `edgeY` to the top of what it wears, its name included.
    private(set) var headroom = PuppyLayout.bodyHeight
    private var pet = Pet.dog
    private var look = Pet.dog.rawValue
    private var isCat: Bool { pet == .cat }
    private var hasBigEyes: Bool { ![.dog, .cat].contains(pet) }
    private var hasHat: Bool { outfit.contains { Wardrobe.shared.item($0)?.slot == .hat } }
    private let bands = PuppyView.shape(CGPoint(x: 100, y: 26))
    private(set) var mood: PuppyMood?
    private let root = CALayer()
    private var mirrored = false
    private var isAnimated = false
    private var stripes = [CAShapeLayer]()
    private var sealBrows = [CAShapeLayer]()
    /// The fluff on a pup's head, squeezed flat by a hat.
    private let tuft = PuppyView.shape(.zero)
    /// A rabbit's, when it smiles.
    private let teeth = PuppyView.shape(.zero)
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

    /// A still picture of this part of the canvas. Hundreds of layers under a shadow are slow to scroll, one picture is not.
    func picture(of area: CGRect, scale: CGFloat, hasShadow: Bool = true) -> CGImage? {
        guard let context = CGContext(data: nil, width: Int(ceil(area.width * scale)), height: Int(ceil(area.height * scale)), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        setDrawingScale(scale)
        let opacity = dog.shadowOpacity
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if !hasShadow { dog.shadowOpacity = 0 }
        context.translateBy(x: -area.minX * scale, y: -area.minY * scale)
        layer!.render(in: context)
        dog.shadowOpacity = opacity
        CATransaction.commit()
        return context.makeImage()
    }

    /// Head to paws, with room for the hat. Under a very tall hat the paws are left out instead.
    var portrait: CGRect {
        let hat = outfit.compactMap { Wardrobe.shared.item($0) }.first { $0.slot == .hat }
        if pet == .seal {
            // its tail reaches the edge of the canvas
            let top = max(tuft.path == nil ? 99 : 107, hat?.strokes.map { $0.top }.max() ?? 0), side = CGFloat(140)
            return CGRect(x: 9, y: max(top - side, (top + 5 - side) / 2), width: side, height: side)
        }
        if pet == .rabbit {
            let top = max(hasHat ? 131 : Self.rabbitTop + 1, hat?.strokes.map { $0.top }.max() ?? 0), side = CGFloat(136)
            return CGRect(x: 8, y: top - side, width: side, height: side)
        }
        let top = max(isCat ? 116 : 103, hat?.strokes.map { $0.top }.max() ?? 0), side = min(126, top - 4)
        return CGRect(x: Self.canvas.width / 2 - side / 2, y: top - side, width: side, height: side)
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
        isAnimated = animated
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        stopAnimating()
        pose(mood)
        if animated { animate(mood) }
        addEffects(mood, animated: animated)
        applyScale(to: effects)
        CATransaction.commit()
    }

    /// Dresses it in these items of the wardrobe, and takes off everything else.
    func wear(_ outfit: [String], turned: Set<Wardrobe.Slot> = [], name: String = "") {
        guard outfit != self.outfit || turned != self.turned || name != self.name || look != Pet.look else { return }
        self.outfit = outfit
        self.turned = turned
        self.name = name
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if look != Pet.look { changeAnimal() }
        let items = outfit.compactMap { Wardrobe.shared.item($0) }
        for (slot, layer) in worn {
            layer.sublayers?.forEach { $0.removeFromSuperlayer() }
            let item = items.first { $0.slot == slot }
            item?.strokes.forEach { layer.addSublayer(drawn($0)) }
            let isTurned = item?.turns == true && turned.contains(slot)
            let width: CGFloat = isTurned ? -1 : pet == .seal ? sealWidth(item) : pet == .hamster && item?.slot == .outfit ? Self.hamsterGirth : 1
            layer.setAffineTransform(CGAffineTransform(a: width, b: 0, c: 0, d: 1, tx: Self.canvas.width / 2 * (1 - width), ty: 0))
            applyScale(to: layer)
        }
        let colors = items.first { $0.slot == .fur }?.coat ?? bareCoat
        zip(coat, colors).forEach { layers, color in layers.forEach { $0.fillColor = color } }
        if pet == .dog || isCat { tail.strokeColor = isCat ? colors[0] : colors[2] }
        bands.strokeColor = colors[2]
        stripes.forEach { $0.strokeColor = colors[2] }
        tuft.isHidden = items.contains { $0.slot == .hat }
        if let mood { poseEars(mood) }
        showName(above: items.first { $0.slot == .hat })
        let tops = items.flatMap { $0.strokes }.map { $0.top } + [nameTag?.frame.maxY ?? 0, pet == .rabbit ? Self.rabbitTop : 0]
        headroom = max(PuppyLayout.bodyHeight, min(Self.canvas.height, tops.max()!) - Self.edgeY)
        CATransaction.commit()
    }

    /// A small tag over the head, or over the hat, that jumps along.
    private func showName(above hat: Wardrobe.Item?) {
        nameTag?.removeFromSuperlayer()
        nameTag = nil
        guard !name.isEmpty else { return }
        let font = NSFont.systemFont(ofSize: 9.5, weight: .bold)
        let text = CATextLayer()
        text.string = NSAttributedString(string: name, attributes: [.font: font, .foregroundColor: Self.nameInk])
        text.alignmentMode = .center
        text.truncationMode = .end
        let width = min(Self.canvas.width - 4, ceil((name as NSString).size(withAttributes: [.font: font]).width) + 16), height = CGFloat(16)
        let top = hat?.strokes.map { $0.top }.max() ?? 0
        let pill = CALayer()
        pill.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        pill.position = CGPoint(x: Self.canvas.width / 2, y: min(max(top, pet == .rabbit && !hasHat ? Self.rabbitTop : isCat || pet == .hamster || tuft.superlayer != nil && tuft.path != nil ? 108 : 98) + 3 + height / 2, Self.canvas.height - height / 2 - 1))
        pill.backgroundColor = NSColor.white.withAlphaComponent(0.94).cgColor
        pill.cornerRadius = height / 2
        // the left puppy is drawn in a mirror
        if mirrored { pill.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1)) }
        text.frame = CGRect(x: 6, y: 2, width: width - 12, height: 12)
        pill.addSublayer(text)
        dog.addSublayer(pill)
        applyScale(to: pill)
        nameTag = pill
    }

    private var bareCoat: [CGColor] {
        switch pet {
        case .dog: return [Self.fur, Self.patchColor, Self.caramel]
        case .cat: return Self.gray
        case .seal: return Wardrobe.shared.sealCoat(PuppyCloset.days)
        case .rabbit: return Self.rabbitCoat
        case .hamster: return Self.hamsterCoat
        }
    }

    private static let nameInk = NSColor(red: 0.29, green: 0.2, blue: 0.45, alpha: 1)

    private func changeAnimal() {
        let mood = mood
        reset()
        (pet, look) = (Pet.current, Pet.look)
        ([dog, head] as [CALayer]).forEach { layer in layer.sublayers?.forEach { $0.removeFromSuperlayer() } }
        buildDog()
        applyScale(to: dog)
        if let mood { show(mood, animated: isAnimated) }
    }

    private func drawn(_ item: Wardrobe.Stroke) -> CAShapeLayer {
        switch item {
        case .fill(let path, let color): return Self.filled(path, color)
        case .line(let path, let color, let width):
            let layer = Self.filled(path, color)
            stroke(layer, color, width)
            return layer
        }
    }

    private func wearable(_ slot: Wardrobe.Slot) -> CALayer {
        let layer = Self.group(.zero)
        worn[slot] = layer
        return layer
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

    /// Turns this layer around another point from now on.
    private static func pivot(_ layer: CALayer, _ point: CGPoint) {
        layer.transform = CATransform3DIdentity
        _ = place(layer, point)
    }

    private func buildDog() {
        dog.shadowColor = NSColor.black.cgColor
        dog.shadowOpacity = 0.22
        dog.shadowRadius = 4
        dog.shadowOffset = CGSize(width: 0, height: -2)
        if pet == .seal { return buildSeal() }
        if pet == .rabbit { return buildRabbit() }
        if pet == .hamster { return buildHamster() }
        Self.pivot(tail, CGPoint(x: 100, y: 26))
        zip(ears, [52, 98]).forEach { Self.pivot($0, CGPoint(x: $1, y: 90)) }
        ears.forEach { $0.strokeColor = nil }
        tail.path = Self.path {
            $0.move(to: CGPoint(x: 98, y: 24))
            $0.addCurve(to: CGPoint(x: 122, y: 48), control1: CGPoint(x: 114, y: 22), control2: CGPoint(x: 126, y: 34))
        }
        stroke(tail, Self.caramel, isCat ? 12 : 10)
        bands.removeFromSuperlayer()
        if isCat {
            bands.path = tail.path
            stroke(bands, Self.gray[2], 12)
            bands.lineCap = .butt
            bands.lineDashPattern = [4.5, 5]
            bands.lineDashPhase = -9
            tail.addSublayer(bands)
        }
        let width: CGFloat = isCat ? 66 : 54
        let body = Self.filled(Self.rounded(CGRect(x: 75 - width / 2, y: Self.edgeY - 3, width: width, height: 34), isCat ? 17 : 15), Self.fur)
        [wearable(.back), tail, body, wearable(.outfit), head, wearable(.neck)].forEach { dog.addSublayer($0) }
        let (face, patch) = buildHead()
        coat = isCat ? [[body, face] + ears, [], []] : [[body, face], [patch], ears]
        for x in [CGFloat(57), 93] {
            let paw = Self.filled(Self.rounded(CGRect(x: x - 9, y: Self.edgeY - 11, width: 18, height: 19), 9), Self.fur)
            paw.strokeColor = isCat ? Self.pawLine : NSColor(red: 0.93, green: 0.83, blue: 0.77, alpha: 1).cgColor
            paw.lineWidth = 1
            dog.addSublayer(paw)
            coat[0].append(paw)
        }
        dog.addSublayer(wearable(.toy))
    }

    // MARK: - The seal: one round dome, flippers in place of paws and ears

    private static let sealGirth = CGFloat(1.36)
    private static let sealDome = smooth("M27,44 C26,76 45,99 75,99 C105,99 124,76 123,44 C121,29 29,29 27,44 Z")
    private static let sealBody = smooth("M27,46 C26,38 24,32 25,26 C27,14 40,12 75,12 C110,12 123,14 125,26 C126,32 124,38 123,46 Z")
    private static let sealRump = smooth("M92,14 L92,60 C116,64 136,48 137,32 C138,19 126,13 112,13 Z")
    private static let sealTail = smooth("M125,36 C118,48 118,59 125,62 C132,62 136,55 135,49 C141,54 149,50 148,42 C147,34 138,29 130,30 Z")
    private static let sealFlipper = smooth("M51,26 C49,33 41,32 34,26 C27,21 20,16 20,11 C21,5 33,5 41,8 C49,11 53,18 51,26 Z")
    private static let sealMuzzle = smooth("M75,58.5 C82,60 91,57 91.5,50 C92,42.5 81,39.5 75,43 C69,39.5 58,42.5 58.5,50 C59,57 68,60 75,58.5 Z")
    private static let sealNose = smooth("M70.6,57.6 C72.4,59.4 77.6,59.4 79.4,57.6 C80.6,55 77.2,52.6 75,52.6 C72.8,52.6 69.4,55 70.6,57.6 Z")

    private static let sealSmile = smooth("M68,49.5 Q71.5,43.5 75,50 Q78.5,43.5 82,49.5")
    private static let sealTuft = smooth("M66,95 C63,101 67,105 71,101 C71,108 78,110 79,102 C83,106 87,101 84,95 Z")
    private static let sealShine = smooth("M42,77 C45,84 50,88.5 56,90.6 C58,91.4 57.4,93.6 55.2,93 C48,91 42.5,85.5 39.6,78.4 C39,76.4 41.2,75.2 42,77 Z")

    /// Clothes are cut wider for it, and what it carries on its back reaches out past its sides.
    private func sealWidth(_ item: Wardrobe.Item?) -> CGFloat {
        guard let item, item.slot == .outfit || item.slot == .back && !item.turns else { return 1 }
        if item.slot == .outfit { return Self.sealGirth }
        let half = Self.canvas.width / 2, reach = item.strokes.map { max($0.box.maxX - half, half - $0.box.minX) }.max() ?? half
        return max(1, min(1.7, 66 / reach))
    }

    private static func smooth(_ path: String) -> CGPath { Wardrobe.path(path.split(separator: " ").map(String.init)[...], .identity) }

    private func buildSeal() {
        Self.pivot(tail, CGPoint(x: 126, y: 36))
        zip(ears, [50, 100]).forEach { Self.pivot($0, CGPoint(x: $1, y: 28)) }
        bands.removeFromSuperlayer()
        tail.path = Self.sealTail
        ears[0].path = Self.sealFlipper
        var mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: Self.canvas.width, ty: 0)
        ears[1].path = Self.sealFlipper.copy(using: &mirror)
        let rump = Self.filled(Self.sealRump, Self.fur), body = Self.filled(Self.sealBody, Self.fur)
        for (ear, side) in zip(ears, [CGFloat(1), -1]) {
            ear.sublayers?.forEach { $0.removeFromSuperlayer() }
            let toes = CAShapeLayer()
            toes.path = Self.path {
                for (from, to) in [(CGPoint(x: -47, y: 13.5), CGPoint(x: -42.5, y: 17)), (CGPoint(x: -41, y: 10.5), CGPoint(x: -37.5, y: 14))] {
                    $0.move(to: CGPoint(x: 75 + side * from.x, y: from.y))
                    $0.addLine(to: CGPoint(x: 75 + side * to.x, y: to.y))
                }
            }
            stroke(toes, Self.pawLine, 1.4)
            ear.addSublayer(toes)
        }
        ([tail, rump] + ears).forEach { ($0.strokeColor, $0.lineWidth, $0.lineJoin) = (Self.pawLine, 1, .round) }
        ([tail, rump, wearable(.back), body, wearable(.outfit), head, wearable(.neck)] + ears + [wearable(.toy)]).forEach { dog.addSublayer($0) }
        let (skin, muzzle, marks) = buildSealHead()
        coat = [[tail, rump, body] + skin + ears, [muzzle], marks]
    }

    private func buildSealHead() -> ([CAShapeLayer], CAShapeLayer, [CAShapeLayer]) {
        let face = Self.filled(Self.sealDome, Self.fur), muzzle = Self.filled(Self.sealMuzzle, Self.muzzle)
        let marks = [CGFloat(-1), 1].map { side -> CAShapeLayer in
            var lean = CGAffineTransform(translationX: 75 + side * 15.5, y: 80).rotated(by: -side * 0.45)
            return Self.filled(CGPath(ellipseIn: CGRect(x: -3.6, y: -2.3, width: 7.2, height: 4.6), transform: &lean), Self.fur)
        }
        let isPup = Wardrobe.shared.sealStage(PuppyCloset.days) == 0
        tuft.path = isPup ? Self.sealTuft : nil
        let spots = isPup ? [] : [(CGFloat(110), CGFloat(75), CGFloat(3.4)), (115, 66, 2.3), (103, 83, 2.3)].map { Self.filled(Self.oval($0, $1, $2, $2 * 0.85), Self.fur) }
        sealBrows = marks
        stripes = []
        let cheeks = [CGFloat(45), 105].map { Self.filled(Self.oval($0, 53, 7, 4.4), Self.blush) }
        ([tuft, face, Self.filled(Self.sealShine, Self.gleam)] + spots + marks + cheeks + [muzzle]).forEach { head.addSublayer($0) }
        for side in [CGFloat(1), -1] {
            let whiskers = CAShapeLayer()
            whiskers.path = Self.path {
                for (from, middle, to) in [(CGFloat(49.5), CGFloat(51), CGFloat(49)), (45, 44, 40.5)] {
                    $0.move(to: CGPoint(x: 75 + side * 24, y: from))
                    $0.addQuadCurve(to: CGPoint(x: 75 + side * 35, y: to), control: CGPoint(x: 75 + side * 30, y: middle))
                }
            }
            stroke(whiskers, Self.whisker, 1.4)
            head.addSublayer(whiskers)
        }
        [tongue, mouth, brows, Self.filled(Self.sealNose, Self.ink)].forEach { head.addSublayer($0) }
        zip(eyes, shines).forEach { head.addSublayer($0); head.addSublayer($1) }
        [wearable(.glasses), wearable(.hat)].forEach { head.addSublayer($0) }
        return ([face, tuft], muzzle, spots + marks)
    }

    private static let whisker = Wardrobe.color("3B296366")
    private static let gleam = Wardrobe.color("FFFFFF80")

    // MARK: - The rabbit: long ears, one of them folded, and a ball of a tail

    private static let rabbitTop = CGFloat(140)
    private static let rabbitCoat = ["FFFFFF", "FFE3EA", "FFB9CB"].map { Wardrobe.color($0) }
    private static let rabbitHead = smooth("M33,55 C33,80 50,97 75,97 C100,97 117,80 117,55 C116,38 98,31 75,31 C52,31 34,38 33,55 Z")
    private static let rabbitBody = smooth("M44,28 C43,42 55,52 75,52 C95,52 107,42 106,28 C105,18 95,14 75,14 C55,14 45,18 44,28 Z")
    private static let rabbitTail = smooth("M103,25 C99,31 102,38 108,38 C111,43 119,43 121,38 C127,37 129,30 125,26 C126,19 119,15 114,18 C108,15 102,19 103,25 Z")
    private static let rabbitEar = smooth("M46,86 C38,102 33,124 41,135 C46,142 57,139 62,124 C66,112 68,100 69,88 Z")
    private static let rabbitInner = smooth("M52,90 C45,104 41,122 46,130 C49,134 54,131 57,121 C60,111 62,100 62,90 Z")
    private static let rabbitFoldedEar = smooth("M81,88 C81,102 83,112 88,121 C92,129 104,130 109,122 C113,114 109,98 104,86 Z")
    private static let rabbitFoldedInner = smooth("M88,90 C88,102 90,110 94,116 C97,120 102,118 103,113 C104,106 101,97 98,90 Z")
    private static let rabbitFlap = smooth("M87,119 C90,131 103,136 114,129 C125,121 131,106 126,99 C121,93 113,99 108,106 C102,114 94,117 87,119 Z")
    /// They hang from the smile, which hides their open tops.
    private static let rabbitTeeth = smooth("M71,46 L71,42 Q71,40.4 72.6,40.4 L73.4,40.4 Q75,40.4 75,42 L75,48.5 M75,48.5 L75,42 Q75,40.4 76.6,40.4 L77.4,40.4 Q79,40.4 79,42 L79,46")
    private static let rabbitNose = smooth("M71,57.4 C72.6,59 77.4,59 79,57.4 C80,55.4 77,53 75,53 C73,53 70,55.4 71,57.4 Z")

    private func buildRabbit() {
        Self.pivot(tail, CGPoint(x: 106, y: 28))
        zip(ears, [58, 92]).forEach { Self.pivot($0, CGPoint(x: $1, y: 88)) }
        bands.removeFromSuperlayer()
        tail.path = Self.rabbitTail
        let body = Self.filled(Self.rabbitBody, Self.fur), flap = Self.filled(Self.rabbitFlap, Self.fur)
        let inners = [Self.rabbitInner, Self.rabbitFoldedInner].map { Self.filled($0, Self.pink) }
        zip(ears, [Self.rabbitEar, Self.rabbitFoldedEar]).forEach { ear, path in
            ear.path = path
            ear.sublayers?.forEach { $0.removeFromSuperlayer() }
        }
        zip(ears, inners).forEach { $0.addSublayer($1) }
        ears[1].addSublayer(flap)
        ([tail, flap] + ears).forEach { ($0.strokeColor, $0.lineWidth, $0.lineJoin) = (Self.pawLine, 1, .round) }
        [wearable(.back), tail, body, wearable(.outfit), head, wearable(.neck)].forEach { dog.addSublayer($0) }
        let paws = [CGFloat(57), 93].map { x -> CAShapeLayer in
            let paw = Self.filled(Self.oval(x, 16, 11, 8.6), Self.fur)
            (paw.strokeColor, paw.lineWidth) = (Self.pawLine, 1)
            return paw
        }
        (paws + [wearable(.toy)]).forEach { dog.addSublayer($0) }
        let face = Self.filled(Self.rabbitHead, Self.fur)
        teeth.path = Self.rabbitTeeth
        (teeth.fillColor, teeth.strokeColor, teeth.lineWidth) = (NSColor.white.cgColor, Self.whisker, 1)
        (sealBrows, stripes, tuft.path) = ([], [], nil)
        let cheeks = [CGFloat(47), 103].map { Self.filled(Self.oval($0, 52, 7.4, 4.8), Self.blush) }
        (ears + [face] + cheeks + [tongue, teeth, mouth, brows, Self.filled(Self.rabbitNose, Self.pink)]).forEach { head.addSublayer($0) }
        zip(eyes, shines).forEach { head.addSublayer($0); head.addSublayer($1) }
        [wearable(.glasses), wearable(.hat)].forEach { head.addSublayer($0) }
        coat = [[tail, body, face, flap] + ears + paws, [], inners]
    }

    // MARK: - The hamster: all cheeks, with round ears and a white face and belly

    private static let hamsterGirth = CGFloat(1.26)
    private static let hamsterCoat = ["F7BC78", "FFFFFF", "E89A55"].map { Wardrobe.color($0) }
    private static let hamsterHead = smooth("M30,53 C29,72 43,95 75,95 C107,95 121,72 120,53 C119,37 98,31 75,31 C52,31 31,37 30,53 Z")
    private static let hamsterFace = smooth("M75,89 C71,83 71,73 66,66 C58,61 45,62 40,52 C38,40 56,33 75,33 C94,33 112,40 110,52 C105,62 92,61 84,66 C79,73 79,83 75,89 Z")
    private static let hamsterBody = smooth("M37,29 C36,46 52,54 75,54 C98,54 114,46 113,29 C112,16 97,12 75,12 C53,12 38,16 37,29 Z")
    private static let hamsterBelly = oval(75, 30, 26, 17.4)

    private func buildHamster() {
        Self.pivot(tail, CGPoint(x: 109, y: 22))
        zip(ears, [48, 102]).forEach { Self.pivot($0, CGPoint(x: $1, y: 82)) }
        bands.removeFromSuperlayer()
        tail.path = Self.oval(114, 23, 7, 5.6)
        for (ear, x) in zip(ears, [CGFloat(46), 104]) {
            ear.path = Self.oval(x, 90, 12.5, 12.5)
            ear.sublayers?.forEach { $0.removeFromSuperlayer() }
            ear.addSublayer(Self.filled(Self.oval(x, 90, 7.6, 7.6), Self.blush))
        }
        let body = Self.filled(Self.hamsterBody, Self.fur), belly = Self.filled(Self.hamsterBelly, Self.fur)
        [wearable(.back), tail, body, belly, wearable(.outfit), head, wearable(.neck)].forEach { dog.addSublayer($0) }
        let paws = [CGFloat(57), 93].map { Self.filled(Self.oval($0, 15, 10.5, 7.6), Self.fur) }
        ([tail] + ears + paws).forEach { ($0.strokeColor, $0.lineWidth) = (Self.pawLine, 1) }
        (paws + [wearable(.toy)]).forEach { dog.addSublayer($0) }
        let skin = Self.filled(Self.hamsterHead, Self.fur), face = Self.filled(Self.hamsterFace, Self.fur)
        (sealBrows, stripes, tuft.path) = ([], [], nil)
        let cheeks = [CGFloat(43.5), 106.5].map { Self.filled(Self.oval($0, 50, 8.6, 5.8), Self.blush) }
        (ears + [skin, face] + cheeks + [tongue, mouth, brows, Self.filled(Self.rabbitNose, Self.pink)]).forEach { head.addSublayer($0) }
        zip(eyes, shines).forEach { head.addSublayer($0); head.addSublayer($1) }
        [wearable(.glasses), wearable(.hat)].forEach { head.addSublayer($0) }
        coat = [[body, skin], [belly, face] + paws, [tail] + ears]
    }

    private func buildHead() -> (CAShapeLayer, CAShapeLayer) {
        let face = Self.filled(isCat ? Self.rounded(CGRect(x: 35, y: 32, width: 80, height: 62), 30) : Self.rounded(CGRect(x: 40, y: 33, width: 70, height: 62), 25), Self.fur)
        head.addSublayer(face)
        let patch = Self.filled(isCat ? Self.oval(75, 50, 18, 12.5) : Self.oval(91, 68, 14, 17), isCat ? Self.muzzle : Self.patchColor)
        // a cat's ears stand behind its head
        if isCat { ears.forEach { head.insertSublayer($0, at: 0) } }
        head.addSublayer(patch)
        head.addSublayer(Self.filled(Self.oval(49, 53, 5.5, 3.5), Self.blush))
        head.addSublayer(Self.filled(Self.oval(101, 53, 5.5, 3.5), Self.blush))
        if !isCat { head.addSublayer(Self.filled(Self.oval(75, 50, 16, 11.5), NSColor.white.cgColor)) }
        [tongue, mouth, brows].forEach { head.addSublayer($0) }
        head.addSublayer(isCat ? Self.filled(Self.catNose, Self.pink) : Self.filled(Self.path {
            $0.move(to: CGPoint(x: 69, y: 58))
            $0.addQuadCurve(to: CGPoint(x: 81, y: 58), control: CGPoint(x: 75, y: 61))
            $0.addQuadCurve(to: CGPoint(x: 75, y: 51), control: CGPoint(x: 82, y: 53))
            $0.addQuadCurve(to: CGPoint(x: 69, y: 58), control: CGPoint(x: 68, y: 53))
        }, Self.ink))
        zip(eyes, shines).forEach { head.addSublayer($0); head.addSublayer($1) }
        stripes = []
        if isCat { addCatMarks() } else {
            ears[0].path = earPath(mirrored: false)
            ears[1].path = earPath(mirrored: true)
            ears.forEach { ear in
                ear.sublayers?.forEach { $0.removeFromSuperlayer() }
                ear.fillColor = Self.caramel
                head.addSublayer(ear)
            }
        }
        [wearable(.glasses), wearable(.hat)].forEach { head.addSublayer($0) }
        return (face, patch)
    }

    private static let gray = ["BDB4AF", "DAD3CE", "857A75"].map { Wardrobe.color($0) }

    private static let pawLine = Wardrobe.color("3B296333")
    private static let muzzle = Wardrobe.color("FFFFFF99")

    private static let catNose = path {
        $0.move(to: CGPoint(x: 70.5, y: 57.5))
        $0.addQuadCurve(to: CGPoint(x: 79.5, y: 57.5), control: CGPoint(x: 75, y: 59.5))
        $0.addQuadCurve(to: CGPoint(x: 75, y: 52), control: CGPoint(x: 79, y: 53.5))
        $0.addQuadCurve(to: CGPoint(x: 70.5, y: 57.5), control: CGPoint(x: 71, y: 53.5))
    }

    private func addCatMarks() {
        for (i, ear) in ears.enumerated() {
            ear.path = catEar(i == 1, inset: 0)
            ear.sublayers?.forEach { $0.removeFromSuperlayer() }
            ear.addSublayer(Self.filled(catEar(i == 1, inset: 1), Self.blush))
        }
        for (x, bottom) in [(CGFloat(66), CGFloat(83)), (75, 80), (84, 83)] { addStripe(CGPoint(x: x, y: 92), CGPoint(x: x, y: bottom), 4) }
        for side in [CGFloat(1), -1] {
            let x = { (offset: CGFloat) in 75 + side * offset }
            for (from, to) in [(CGPoint(x: x(33), y: 57), CGPoint(x: x(49), y: 61)), (CGPoint(x: x(33), y: 51), CGPoint(x: x(49), y: 50))] {
                let whisker = CAShapeLayer()
                whisker.path = Self.path { $0.move(to: from); $0.addLine(to: to) }
                stroke(whisker, Self.ink, 1.8)
                head.addSublayer(whisker)
            }
        }
    }

    private func addStripe(_ from: CGPoint, _ to: CGPoint, _ width: CGFloat) {
        let stripe = CAShapeLayer()
        stripe.path = Self.path { $0.move(to: from); $0.addLine(to: to) }
        stroke(stripe, Self.gray[2], width)
        stripes.append(stripe)
        head.addSublayer(stripe)
    }

    private func catEar(_ mirrored: Bool, inset: CGFloat) -> CGPath {
        let x: (CGFloat) -> CGFloat = { mirrored ? 150 - $0 : $0 }
        let points = inset == 0 ? [(35, 68), (38, 114), (71, 91)] : [(42, 82), (43, 106), (61, 91)]
        let corners = points.map { CGPoint(x: x(CGFloat($0.0)), y: CGFloat($0.1)) }
        return Self.path {
            $0.move(to: corners[0])
            $0.addArc(tangent1End: corners[1], tangent2End: corners[2], radius: inset == 0 ? 5 : 3)
            $0.addLine(to: corners[2])
            $0.closeSubpath()
        }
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
        poseEars(mood)
        let tailAngle: CGFloat = [.sad: -0.95, .weak: -0.95, .sleeping: -0.7, .sleepy: -0.4][mood] ?? 0
        tail.transform = CATransform3DMakeRotation(pet == .seal ? tailAngle / 2 : tailAngle, 0, 0, 1)
        let drop: CGFloat = [.sleeping: -7, .weak: -6, .sad: -3, .sleepy: -2][mood] ?? 0
        let tilt: CGFloat = [.curious: 0.2, .weak: 0.14, .sleeping: 0.1][mood] ?? 0
        head.transform = CATransform3DRotate(CATransform3DMakeTranslation(0, drop, 0), tilt, 0, 0, 1)
    }

    private func poseEars(_ mood: PuppyMood) {
        var angle: CGFloat = [.excited: -0.35, .playful: -0.15, .sad: 0.22, .weak: 0.26, .sleeping: 0.12, .sleepy: 0.1][mood] ?? 0
        // long ears fall further, and make room for a hat
        if pet == .rabbit { angle = (angle < 0 ? angle * 0.3 : angle * 2.6) + (hasHat ? 0.42 : 0) }
        ears[0].transform = CATransform3DMakeRotation(angle, 0, 0, 1)
        ears[1].transform = CATransform3DMakeRotation(-angle, 0, 0, 1)
    }

    private func poseEyes(_ mood: PuppyMood) {
        for (i, c) in Self.eyeCenters.enumerated() {
            shines[i].path = nil
            switch mood {
            case .happy, .curious, .sad:
                eyes[i].path = hasBigEyes ? Self.oval(c.x, c.y, pet == .seal ? 7.4 : 7, 8.2) : Self.oval(c.x, c.y, 5, 6.5)
                fill(eyes[i], Self.ink)
                shines[i].path = shine(c, big: mood == .sad)
                fill(shines[i], NSColor.white.cgColor)
            case .playful, .excited:
                eyes[i].path = arc(c, up: true)
                stroke(eyes[i], Self.ink, 3)
            case .sleeping:
                eyes[i].path = arc(c, up: false)
                stroke(eyes[i], Self.ink, 2.6)
            case .weak:
                eyes[i].path = cross(c)
                stroke(eyes[i], Self.ink, 2.8)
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
        if hasBigEyes {
            return Self.path {
                $0.addPath(Self.oval(c.x + 2.4, c.y + 3, big ? 3.4 : 2.9, big ? 3.4 : 2.9))
                $0.addPath(Self.oval(c.x - 2.6, c.y - 3, big ? 2 : 1.5, big ? 2 : 1.5))
                $0.addPath(Self.oval(c.x + 2.8, c.y - 3.8, 0.8, 0.8))
            }
        }
        return Self.path {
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

    private func cross(_ c: CGPoint) -> CGPath {
        Self.path {
            for up in [CGFloat(4.6), -4.6] {
                $0.move(to: CGPoint(x: c.x - 4.6, y: c.y - up))
                $0.addLine(to: CGPoint(x: c.x + 4.6, y: c.y + up))
            }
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
        teeth.isHidden = mood != .happy
        stroke(mouth, Self.ink, 2.4)
        switch mood {
        case .sad:
            mouth.path = Self.path {
                $0.move(to: CGPoint(x: 69, y: 43))
                $0.addQuadCurve(to: CGPoint(x: 81, y: 43), control: CGPoint(x: 75, y: 50))
            }
        case .weak:
            mouth.path = Self.path {
                $0.move(to: CGPoint(x: 66, y: 46))
                for (x, y) in [(CGFloat(72), CGFloat(50)), (78, 42), (84, 46)] { $0.addQuadCurve(to: CGPoint(x: x, y: 46), control: CGPoint(x: x - 3, y: y)) }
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
        if hasBigEyes { return Self.sealSmile }
        return Self.path {
            $0.move(to: CGPoint(x: 66, y: 49))
            $0.addQuadCurve(to: CGPoint(x: 75, y: 49.5), control: CGPoint(x: 70.5, y: 42))
            $0.addQuadCurve(to: CGPoint(x: 84, y: 49), control: CGPoint(x: 79.5, y: 42))
        }
    }

    private func poseBrows(_ mood: PuppyMood) {
        let isMoving = mood == .sad || mood == .curious
        sealBrows.forEach { $0.isHidden = isMoving }
        guard isMoving else { brows.path = nil; return }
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
        case .weak:
            breathe(3.6)
            sway(head, 0.05, 3.6)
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
        case .weak: addEmptyBattery(animated)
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

    private func addEmptyBattery(_ animated: Bool) {
        let battery = CALayer()
        let shell = CAShapeLayer(), knob = Self.filled(Self.rounded(CGRect(x: 24.5, y: 4, width: 3, height: 6), 1.2), Self.ink), rest = Self.filled(Self.rounded(CGRect(x: 2.6, y: 2.6, width: 5, height: 8.8), 1.6), Self.red)
        shell.path = Self.rounded(CGRect(x: 0, y: 0, width: 24, height: 14), 4)
        stroke(shell, Self.ink, 2.2)
        shell.fillColor = NSColor.white.cgColor
        [shell, knob, rest].forEach { battery.addSublayer($0) }
        battery.position = CGPoint(x: 112, y: 100)
        effects.addSublayer(battery)
        guard animated else { return }
        loop(battery, "transform.translation.y", [0, 4, 0], [0, 0.5, 1], 1.8)
        loop(rest, "opacity", [0, 0, -0.85, 0], [0, 0.4, 0.7, 1], 1.2)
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
