import Cocoa

/// The rounded box around the switcher's search field, with the puppy looking through its magnifying glass.
class SearchPill: NSView {
    static let height = CGFloat(46)
    static let preferredWidth = CGFloat(380)
    private static let iconSide = CGFloat(34)
    private let field: NSSearchField
    private let icon = LightImageLayer()
    private var home = CGRect.zero
    private var obstacle: CGRect?

    init(_ field: NSSearchField) {
        self.field = field
        super.init(frame: CGRect(x: 0, y: 0, width: Self.preferredWidth, height: Self.height))
        wantsLayer = true
        layer!.masksToBounds = false
        layer!.cornerRadius = Self.height / 2
        layer!.delegate = NoAnimationDelegate.shared
        styleField()
        layer!.addSublayer(icon)
        addSubview(field)
    }

    required init?(coder: NSCoder) { fatalError("Class only supports programmatic initialization") }

    private func styleField() {
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 17, weight: .medium)
        (field.cell as? NSSearchFieldCell)?.searchButtonCell = nil
    }

    func update(_ home: CGRect, isEditing: Bool) {
        self.home = home
        frame = dodged ?? home
        let isDark = Appearance.currentTheme == .dark
        let accent = Appearance.highlightFocusedBorderColor
        layer!.backgroundColor = (isDark ? NSColor(white: 1, alpha: 0.18) : NSColor(white: 1, alpha: 0.88)).cgColor
        layer!.borderColor = accent.withAlphaComponent(isEditing ? 1 : 0.55).cgColor
        layer!.borderWidth = isEditing ? 2.5 : 1.5
        layer!.shadowColor = accent.cgColor
        layer!.shadowOpacity = isEditing ? 0.55 : 0.3
        layer!.shadowRadius = isEditing ? 12 : 8
        layer!.shadowOffset = CGSize(width: 0, height: -2)
        let side = Self.iconSide
        if icon.contents == nil { icon.contents = PuppySearchIcon.image(side * 3).cgImage(forProposedRect: nil, context: nil, hints: nil) }
        icon.frame = CGRect(x: 10, y: (Self.height - side) / 2, width: side, height: side)
        layoutField()
    }

    private var dodged: CGRect? {
        guard let obstacle, let superview else { return home }
        return SplitPickerLayout.dodge(home, obstacle, in: superview.bounds)
    }

    /// Slides aside so the box, in screen coordinates, does not cover it. False when there is no room to.
    @discardableResult
    func dodge(_ box: CGRect?) -> Bool {
        obstacle = box.flatMap { box in window.flatMap { superview?.convert($0.convertFromScreen(box), from: nil) } }
        let target = dodged
        let next = target ?? home
        guard frame != next else { return target != nil }
        if frame.width != next.width {
            setFrameSize(next.size)
            layoutField()
        }
        NSAnimationContext.runAnimationGroup {
            $0.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.18
            animator().setFrameOrigin(next.origin)
        }
        return target != nil
    }

    private func layoutField() {
        layer!.shadowPath = CGPath(roundedRect: bounds, cornerWidth: Self.height / 2, cornerHeight: Self.height / 2, transform: nil)
        let fieldHeight = min(Self.height, ceil(field.cell?.cellSize.height ?? 24))
        field.frame = CGRect(x: icon.frame.maxX + 6, y: ((Self.height - fieldHeight) / 2).rounded(), width: bounds.width - icon.frame.maxX - 20, height: fieldHeight)
    }
}
