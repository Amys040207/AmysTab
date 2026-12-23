import Cocoa

/// The small frame under the tiles which says that a click on an empty spot keeps the switcher open.
/// The click itself is handled by `CursorEvents`, wherever it lands between the tiles.
final class KeepOpenHint: CALayer {
    static let height = CGFloat(30)
    static let reservedHeight = height + 10
    private static let font = NSFont.systemFont(ofSize: 13, weight: .medium)
    private let outline = CAShapeLayer()
    private let label = CATextLayer()

    override init() {
        super.init()
        delegate = NoAnimationDelegate.shared
        zPosition = 1 // over the color tint
        outline.delegate = NoAnimationDelegate.shared
        outline.lineWidth = 1.5
        addSublayer(outline)
        label.delegate = NoAnimationDelegate.shared
        label.font = Self.font
        label.fontSize = Self.font.pointSize
        label.alignmentMode = .center
        label.truncationMode = .end
        label.contentsScale = 2
        addSublayer(label)
    }

    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError("Class only supports programmatic initialization") }

    private static func text(_ isKept: Bool) -> String {
        "📌 " + (isKept ? NSLocalizedString("Kept open. Click a window to go to it.", comment: "Hint in the switcher, once it stays open")
            : NSLocalizedString("Click here to keep this open", comment: "Hint in the switcher: a click on an empty spot keeps it open"))
    }

    /// Centered on `midX`, no wider than `maxWidth`.
    func update(midX: CGFloat, y: CGFloat, maxWidth: CGFloat) {
        frame = CGRect(x: midX - maxWidth / 2, y: y, width: maxWidth, height: Self.height)
        refresh()
    }

    func refresh() {
        guard let session = SwitcherSession.current else { return }
        let isKept = session.forceDoNothingOnRelease || Preferences.effectiveShortcutStyle(session.shortcutIndex) != .focusOnRelease
        isHidden = GroupBuilder.isOn
        let text = Self.text(isKept)
        let size = (text as NSString).size(withAttributes: [.font: Self.font])
        let width = min(bounds.width, ceil(size.width) + 36)
        let box = CGRect(x: (bounds.width - width) / 2, y: 0, width: width, height: Self.height)
        let accent = Appearance.highlightFocusedBorderColor
        outline.path = CGPath(roundedRect: box.insetBy(dx: 1, dy: 1), cornerWidth: 10, cornerHeight: 10, transform: nil)
        outline.strokeColor = accent.withAlphaComponent(isKept ? 1 : 0.85).cgColor
        outline.fillColor = accent.withAlphaComponent(isKept ? 0.24 : 0.12).cgColor
        outline.lineDashPattern = isKept ? nil : [5, 4]
        label.string = text
        label.foregroundColor = Appearance.fontColor.cgColor
        label.frame = CGRect(x: box.minX + 10, y: ((Self.height - ceil(size.height)) / 2).rounded(), width: box.width - 20, height: ceil(size.height))
    }
}
