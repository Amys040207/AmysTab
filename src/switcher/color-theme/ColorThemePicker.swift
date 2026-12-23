import Cocoa

/// A row of color dots, with the name of the selected theme on their left.
class ColorThemePicker: NSStackView {
    private let name = NSTextField(labelWithString: "")
    private var swatches = [ColorSwatch]()

    convenience init() {
        self.init(frame: .zero)
        orientation = .horizontal
        spacing = 8
        let themes = ColorThemePreference.allCases
        SettingsSearchIndex.registerStrings(themes.map { $0.localizedString })
        name.textColor = .secondaryLabelColor
        swatches = themes.enumerated().map { index, theme in
            let swatch = ColorSwatch(theme)
            swatch.onAction = { [weak self] _ in
                Preferences.set("colorTheme", String(index))
                self?.refresh()
            }
            return swatch
        }
        setViews([name] + swatches, in: .leading)
        setCustomSpacing(12, after: name)
        refresh()
    }

    func refresh() {
        let selected = Preferences.colorTheme
        name.stringValue = selected.localizedString
        for (theme, swatch) in zip(ColorThemePreference.allCases, swatches) {
            swatch.state = theme == selected ? .on : .off
            swatch.toolTip = theme.localizedString
            swatch.setAccessibilityLabel(theme.localizedString)
        }
    }
}

private class ColorSwatch: NSButton {
    private static let side = CGFloat(28)
    private var colors = [NSColor]()

    convenience init(_ theme: ColorThemePreference) {
        self.init(frame: .zero)
        setButtonType(.radio)
        title = ""
        colors = Self.colors(theme)
        toolTip = theme.localizedString
        setAccessibilityLabel(theme.localizedString)
        translatesAutoresizingMaskIntoConstraints = false
        fit(Self.side, Self.side)
        if theme == .flowing { addFlow() }
    }

    /// The dot drifts through its colors like the switcher will.
    private func addFlow() {
        wantsLayer = true
        let flow = noAnimation { CAGradientLayer() }
        flow.frame = CGRect(x: 0, y: 0, width: Self.side, height: Self.side).insetBy(dx: 5, dy: 5)
        flow.cornerRadius = flow.frame.width / 2
        flow.startPoint = .zero
        flow.endPoint = CGPoint(x: 1, y: 1)
        layer!.addSublayer(flow)
        FlowingPastel.animate(flow, opacity: 1)
    }

    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() { NSBezierPath(ovalIn: bounds).fill() }

    override func draw(_ dirtyRect: NSRect) {
        let isOn = state == .on
        let dot = NSBezierPath(ovalIn: bounds.insetBy(dx: isOn ? 5 : 3, dy: isOn ? 5 : 3))
        NSGradient(colors: colors)?.draw(in: dot, angle: -45)
        NSColor.labelColor.withAlphaComponent(0.15).setStroke()
        dot.lineWidth = 1
        dot.stroke()
        guard isOn else { return }
        let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 1.5, dy: 1.5))
        ring.lineWidth = 2.5
        NSColor.controlAccentColor.setStroke()
        ring.stroke()
    }

    private static func colors(_ theme: ColorThemePreference) -> [NSColor] {
        switch theme {
            case .standard: return [.white, NSColor(white: 0.55, alpha: 1)]
            case .flowing: return FlowingPastel.tints
            case .puppy, .pastel, .midnight: return theme.palette.map { [$0.tintTop, $0.tintBottom] } ?? []
        }
    }
}
