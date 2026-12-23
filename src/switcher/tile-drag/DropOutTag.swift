import Cocoa

/// Follows the pointer while a tile is dragged out of the switcher: the tile itself is cut off at the edge, and closing needs a warning.
final class DropOutTag: NSPanel {
    private static var shared: DropOutTag?
    private static let height = CGFloat(40)
    private static let style: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: NSColor.white]
    private let content = DropOutTagView()

    private init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        animationBehavior = .none
        contentView = content
    }

    static func show(_ window: Window) {
        let tag = shared ?? DropOutTag()
        shared = tag
        let format = window.isWindowlessApp ? NSLocalizedString("Let go to quit %@", comment: "While an app is dragged out of the switcher. %@ is its name")
            : NSLocalizedString("Let go to close %@", comment: "While a window is dragged out of the switcher. %@ is its title")
        let name: String = window.title
        let text = "✕  " + String(format: format, name.count > 30 ? name.prefix(29) + "…" : name)
        let mouse = NSEvent.mouseLocation
        if !tag.isVisible || tag.content.text.string != text {
            tag.content.text = NSAttributedString(string: text, attributes: style)
            tag.content.icon = window.icon.map { NSImage(cgImage: $0, size: .zero) }
            tag.content.needsDisplay = true
            tag.setContentSize(NSSize(width: ceil(tag.content.text.size().width) + 62, height: height))
        }
        tag.setFrameOrigin(NSPoint(x: mouse.x - tag.frame.width / 2, y: mouse.y + 14))
        guard !tag.isVisible else { return }
        tag.level = TilesPanel.shared.level
        tag.orderFront(nil)
    }

    static func hide() {
        guard let shared, shared.isVisible else { return }
        shared.orderOut(nil)
    }
}

private final class DropOutTagView: NSView {
    var text = NSAttributedString()
    var icon: NSImage?

    override func draw(_ dirtyRect: NSRect) {
        NSColor(red: 0.91, green: 0.27, blue: 0.47, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
        icon?.draw(in: NSRect(x: 10, y: bounds.midY - 13, width: 26, height: 26))
        text.draw(at: NSPoint(x: 44, y: bounds.midY - text.size().height / 2))
    }
}
