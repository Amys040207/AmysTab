import Cocoa

/// What the right puppy says, with up to two answers to click. See `PuppySpecs.md`.
final class PuppyBubble: NSPanel {
    typealias Answer = (title: String, action: () -> Void)
    private static var shared: PuppyBubble?
    private static var isShown: Bool { shared?.isVisible == true }
    private static var isSaying = false
    private static var pressed: Int??
    private let content = PuppyBubbleView()
    override var canBecomeKey: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    private init() {
        super.init(contentRect: .zero, styleMask: .nonactivatingPanel, backing: .buffered, defer: false)
        applyFloatingPanelChrome()
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        contentView = content
    }

    static func say(_ text: String, _ answers: [Answer]) {
        let bubble = shared ?? PuppyBubble()
        shared = bubble
        isSaying = true
        bubble.content.fill(text, answers)
        bubble.setContentSize(bubble.content.fittingContentSize)
        bubble.invalidateShadow()
    }

    /// Beside the head of the right puppy; nil hides the bubble for now.
    /// Next to the right puppy's mouth, or over its head when that would cover the switcher.
    static func sit(_ layout: PuppyLayout?, headroom: CGFloat, screen: CGRect, appearance: NSAppearance) {
        guard isSaying, let bubble = shared else { return }
        guard let layout else { return bubble.orderOut(nil) }
        let seat = layout.right
        if bubble.content.isOverHead != layout.isBeside {
            bubble.content.isOverHead = layout.isBeside
            bubble.setContentSize(bubble.content.fittingContentSize)
        }
        let size = bubble.frame.size
        let y = min(seat.minY + (layout.isBeside ? (PuppyLayout.edgeY + headroom) * layout.scale + 4 : PuppyBubbleView.mouthHeight * layout.scale - size.height / 2), screen.maxY - size.height)
        let x = layout.isBeside ? min(seat.midX - size.width / 2, screen.maxX - size.width - 4) : seat.minX + PuppyBubbleView.cheek * layout.scale - size.width
        bubble.appearance = appearance
        bubble.setFrameOrigin(NSPoint(x: x, y: y))
        if !bubble.isVisible { bubble.orderFront(nil) }
    }

    static func hide() {
        isSaying = false
        pressed = nil
        if isShown { shared!.orderOut(nil) }
    }

    static func hideThanks() {
        if shared?.content.answers.isEmpty == true { hide() }
    }

    // MARK: - Mouse (the switcher sees clicks before any window does, see `CursorEvents`)

    private static var answerUnderMouse: Int? { shared!.content.answer(at: shared!.mouseLocationOutsideOfEventStream) }
    private static var containsMouse: Bool { isShown && shared!.frame.contains(NSEvent.mouseLocation) }

    static func press() -> Bool {
        guard containsMouse else { return false }
        pressed = .some(answerUnderMouse)
        return true
    }

    /// True when the click started on the bubble.
    static func release() -> Bool {
        guard let started = pressed else { return false }
        pressed = nil
        if let started, containsMouse, started == answerUnderMouse {
            let action = shared!.content.answers[started].action
            DispatchQueue.main.async(execute: action)
        }
        return true
    }

    static func mouseMoved() -> Bool {
        guard isShown else { return false }
        shared!.content.highlighted = containsMouse ? answerUnderMouse : nil
        return containsMouse
    }
}

private final class PuppyBubbleView: NSView {
    /// On the puppy's canvas: how high the bubble's tail points, and where the cheek starts.
    static let mouthHeight = CGFloat(72)
    static let cheek = CGFloat(26)
    private static let textWidth = CGFloat(236)
    private static let padding = CGFloat(14)
    private static let tail = CGFloat(11)
    private static let buttonHeight = CGFloat(28)
    private static let accent = NSColor(red: 0.55, green: 0.49, blue: 0.97, alpha: 1)
    private var text = NSAttributedString()
    private var textSize = NSSize.zero
    private(set) var answers = [PuppyBubble.Answer]()
    private var buttons = [NSRect]()
    /// The tail then points down
    var isOverHead = false { didSet { layOut(); needsDisplay = true } }
    private var floor: CGFloat { isOverHead ? Self.tail : 0 }
    var highlighted: Int? { didSet { if highlighted != oldValue { needsDisplay = true } } }

    var fittingContentSize: NSSize {
        NSSize(width: max(textSize.width, (buttons.last?.maxX ?? Self.padding) - Self.padding) + Self.padding * 2 + Self.tail - floor,
            height: textSize.height + Self.padding * 2 + floor + (answers.isEmpty ? 0 : Self.buttonHeight + 10))
    }

    func fill(_ text: String, _ answers: [PuppyBubble.Answer]) {
        self.answers = answers
        highlighted = nil
        self.text = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .semibold), .foregroundColor: NSColor.labelColor])
        let bounds = self.text.boundingRect(with: NSSize(width: Self.textWidth, height: 200), options: .usesLineFragmentOrigin)
        textSize = NSSize(width: ceil(bounds.width), height: ceil(bounds.height))
        layOut()
        setAccessibilityLabel(text)
        needsDisplay = true
    }

    private func layOut() {
        var x = Self.padding
        buttons = answers.map {
            let width = ceil(($0.title as NSString).size(withAttributes: Self.buttonStyle(.white)).width) + 26
            defer { x += width + 8 }
            return NSRect(x: x, y: Self.padding + floor, width: width, height: Self.buttonHeight)
        }
    }

    func answer(at point: NSPoint) -> Int? { buttons.firstIndex { $0.contains(point) } }

    private static func buttonStyle(_ color: NSColor) -> [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: color]
    }

    override func draw(_ dirtyRect: NSRect) {
        let isDark = effectiveAppearance.name.rawValue.lowercased().contains("dark")
        (isDark ? NSColor(red: 0.2, green: 0.17, blue: 0.3, alpha: 1) : .white).setFill()
        let body = NSRect(x: 0, y: floor, width: bounds.width - Self.tail + floor, height: bounds.height - floor)
        let shape = NSBezierPath(roundedRect: body, xRadius: 16, yRadius: 16)
        let base = isOverHead ? NSPoint(x: body.midX, y: body.minY + 1) : NSPoint(x: body.maxX - 1, y: body.midY)
        shape.move(to: isOverHead ? NSPoint(x: base.x + 9, y: base.y) : NSPoint(x: base.x, y: base.y + 9))
        shape.line(to: isOverHead ? NSPoint(x: base.x, y: 0) : NSPoint(x: bounds.maxX, y: base.y - 2))
        shape.line(to: isOverHead ? NSPoint(x: base.x - 9, y: base.y) : NSPoint(x: base.x, y: base.y - 9))
        shape.close()
        shape.windingRule = .nonZero
        shape.fill()
        text.draw(with: NSRect(x: Self.padding, y: bounds.height - Self.padding - textSize.height, width: Self.textWidth, height: textSize.height), options: .usesLineFragmentOrigin)
        for (i, box) in buttons.enumerated() { drawButton(answers[i].title, box, isMain: i == 0, isLit: highlighted == i) }
    }

    private func drawButton(_ title: String, _ box: NSRect, isMain: Bool, isLit: Bool) {
        (isMain ? Self.accent.blended(withFraction: isLit ? 0.2 : 0, of: .black)! : Self.accent.withAlphaComponent(isLit ? 0.32 : 0.16)).setFill()
        NSBezierPath(roundedRect: box, xRadius: box.height / 2, yRadius: box.height / 2).fill()
        let label = NSAttributedString(string: title, attributes: Self.buttonStyle(isMain ? .white : .labelColor))
        let size = label.size()
        label.draw(at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
    }
}
