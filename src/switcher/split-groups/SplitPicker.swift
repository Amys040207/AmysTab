import Cocoa

/// The windows of a split group, one by one, right above the group's tile. See `SplitGroupSpecs.md`.
enum SplitPicker {
    private static let hoverDelay: TimeInterval = 0.08
    private static let selectionDelay: TimeInterval = 0.3
    private static var panel: SplitPickerPanel?
    private static var pending: DispatchWorkItem?
    private static weak var owner: Window?
    private static var isShown: Bool { panel?.isVisible == true }

    /// Runs whenever the hovered or selected tile may have changed.
    static func update() {
        guard !TileDrag.isOn, let (_, group, isHovered) = groupUnderAttention() else { return hide() }
        if isShown && owner !== group { hide() }
        pending?.cancel()
        let work = DispatchWorkItem { show() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (isShown ? 0 : isHovered ? hoverDelay : selectionDelay), execute: work)
    }

    static func hide() {
        pending?.cancel()
        pending = nil
        owner = nil
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        panel.picker.clear()
        TilesView.searchPill?.dodge(nil)
        PuppyCompanion.pickerMoved(nil)
    }

    private static func groupUnderAttention() -> (tile: TileView, group: Window, isHovered: Bool)? {
        guard let session = SwitcherSession.current else { return nil }
        let index = session.hoveredIndex ?? session.selectedIndex
        guard index >= 0, index < Windows.list.count, index < TilesView.recycledViews.count else { return nil }
        let tile = TilesView.recycledViews[index], window = Windows.list[index]
        guard tile.frame != .zero, Windows.shouldDisplay(window), !SplitGroups.members(window).isEmpty else { return nil }
        return (tile, window, session.hoveredIndex != nil)
    }

    private static func show() {
        guard let (tile, group, _) = groupUnderAttention(), let switcher = tile.window, switcher.isVisible,
              !ContextMenuEvents.isMenuOpen else { return hide() }
        let panel = self.panel ?? SplitPickerPanel()
        self.panel = panel
        panel.appearance = switcher.effectiveAppearance
        let anchor = switcher.convertToScreen(tile.convert(tile.bounds, to: nil))
        let screen = (switcher.screen ?? NSScreen.preferred).visibleFrame
        if owner !== group || !panel.isVisible {
            let room = screen.maxY - anchor.maxY + SplitPickerLayout.overlap
            panel.picker.fill(SplitGroups.members(group), SplitPickerLayout.pictureHeight(roomAbove: room, chrome: SplitPickerView.chromeHeight))
            owner = group
        }
        var frame = SplitPickerLayout.place(panel.picker.fittingContentSize, above: anchor, in: screen)
        if let pill = TilesView.searchPill, !pill.dodge(frame) {
            // the switcher is too narrow for both: sit above the search box instead
            let top = switcher.frame.maxY - Appearance.windowPadding + SplitPickerLayout.overlap
            if top + frame.height <= screen.maxY { frame.origin.y = top }
        }
        panel.setFrame(frame, display: true)
        if !panel.isVisible { panel.orderFront(nil) }
        PuppyCompanion.pickerMoved(panel.frame)
    }

    // MARK: - Mouse (the switcher sees clicks before any window does, see `CursorEvents`)

    static var containsMouse: Bool { isShown && panel!.frame.contains(NSEvent.mouseLocation) }

    static func windowUnderMouse() -> Window? {
        guard containsMouse else { return nil }
        return panel!.picker.window(at: panel!.mouseLocationOutsideOfEventStream)
    }

    /// True when the pointer is over the picker, so the tiles behind it must not react.
    static func mouseMoved() -> Bool {
        guard let panel, isShown else { return false }
        let window = windowUnderMouse()
        if panel.picker.highlight(window) {
            if let window { preview(window) } else { WindowThumbnails.previewSelectedIfNeeded() }
        }
        return containsMouse
    }

    private static func preview(_ window: Window) {
        guard let session = SwitcherSession.current, Preferences.effectivePreviewSelectedWindow(session.shortcutIndex),
              let id = window.cgWindowId, let frame = window.frame,
              let contents = session.previewFrame(id)?.contents ?? window.thumbnail else { return }
        PreviewPanel.show(id, contents, frame)
    }

    static func refreshThumbnail(_ window: Window) {
        if isShown { panel!.picker.refreshThumbnail(window) }
    }
}

final class SplitPickerPanel: NSPanel {
    let picker = SplitPickerView()
    override var canBecomeKey: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    convenience init() {
        self.init(contentRect: .zero, styleMask: .nonactivatingPanel, backing: .buffered, defer: false)
        applyFloatingPanelChrome()
        isOpaque = false
        hasShadow = true
        level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        contentView = picker
    }
}

final class SplitPickerView: NSVisualEffectView {
    private static let padding = CGFloat(10)
    static let chromeHeight = padding * 2 + SplitPickerItem.chromeHeight
    private static let cornerRadius = CGFloat(20)
    private let tint = ColorTintView()
    private var items = [SplitPickerItem]()

    var fittingContentSize: NSSize {
        let width = items.reduce(0) { $0 + $1.frame.width } + Self.padding * CGFloat(items.count + 1)
        return NSSize(width: width, height: (items.first?.frame.height ?? 0) + Self.padding * 2)
    }

    convenience init() {
        self.init(frame: .zero)
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer!.cornerRadius = Self.cornerRadius
        layer!.cornerCurve = .continuous
        layer!.masksToBounds = true
        maskImage = NSImage.roundedMask(Self.cornerRadius)
        addSubview(tint)
    }

    func fill(_ windows: [Window], _ pictureHeight: CGFloat) {
        clear()
        var x = Self.padding
        items = zip(windows, SplitPickerLayout.labels(windows.map { $0.title })).map { window, label in
            let item = SplitPickerItem(window, label, pictureHeight)
            item.setFrameOrigin(NSPoint(x: x, y: Self.padding))
            x += item.frame.width + Self.padding
            addSubview(item)
            return item
        }
        tint.update(fittingContentSize)
    }

    func clear() {
        items.forEach { $0.removeFromSuperview() }
        items = []
    }

    func window(at point: NSPoint) -> Window? { items.first { $0.frame.contains(point) }?.window_ }

    /// Returns whether the highlight moved.
    func highlight(_ window: Window?) -> Bool {
        var moved = false
        for item in items where item.isHighlighted != (window != nil && item.window_ === window) {
            item.isHighlighted.toggle()
            moved = true
        }
        return moved
    }

    func refreshThumbnail(_ window: Window) { items.first { $0.window_ === window }?.refreshThumbnail() }
}

final class SplitPickerItem: NSView {
    private static let headerHeight = CGFloat(22)
    private static let inset = CGFloat(8)
    static let chromeHeight = headerHeight + inset * 2.5
    private(set) weak var window_: Window?
    private let picture = LightImageLayer()
    private let icon = LightImageLayer()
    var isHighlighted = false { didSet { drawHighlight() } }

    convenience init(_ window: Window, _ title: String, _ pictureHeight: CGFloat) {
        let size = SplitPickerLayout.pictureSize(window.frame?.size ?? .zero, height: pictureHeight)
        self.init(frame: CGRect(x: 0, y: 0, width: size.width + Self.inset * 2, height: size.height + Self.chromeHeight))
        window_ = window
        wantsLayer = true
        layer!.cornerRadius = 12
        layer!.cornerCurve = .continuous
        picture.frame = CGRect(origin: CGPoint(x: Self.inset, y: Self.inset), size: size)
        picture.cornerRadius = 6
        picture.masksToBounds = true
        picture.backgroundColor = NSColor.gray.withAlphaComponent(0.25).cgColor
        layer!.addSublayer(picture)
        layer!.addSublayer(icon)
        let headerY = picture.frame.maxY + Self.inset * 0.5
        icon.updateContents(.cgImage(window.icon), NSSize(width: 20, height: 20))
        icon.frame.origin = CGPoint(x: Self.inset, y: headerY + 1)
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        let height = label.fittingSize.height
        label.frame = CGRect(x: Self.inset + 25, y: headerY + (Self.headerHeight - height) / 2, width: size.width - 25, height: height)
        addSubview(label)
        setAccessibilityLabel(window.title)
        refreshThumbnail()
    }

    func refreshThumbnail() {
        if let thumbnail = window_?.thumbnail { picture.updateContents(thumbnail, picture.frame.size) }
    }

    private func drawHighlight() {
        caTransaction {
            layer!.backgroundColor = isHighlighted ? Appearance.highlightFocusedBackgroundColor.cgColor : nil
            layer!.borderColor = Appearance.highlightFocusedBorderColor.cgColor
            layer!.borderWidth = isHighlighted ? 2 : 0
        }
    }
}

private extension NSImage {
    static func roundedMask(_ radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) {
            NSColor.black.setFill()
            NSBezierPath(roundedRect: $0, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
