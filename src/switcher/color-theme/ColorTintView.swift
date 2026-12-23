import Cocoa

/// The soft color wash between the switcher's glass and its tiles.
class ColorTintView: NSView {
    private let gradient = noAnimation { CAGradientLayer() }

    convenience init() {
        self.init(frame: .zero)
        layer = gradient
        wantsLayer = true
        gradient.startPoint = CGPoint(x: 0, y: 1)
        gradient.endPoint = CGPoint(x: 1, y: 0)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(_ size: NSSize) {
        frame = CGRect(origin: .zero, size: size)
        guard let palette = Appearance.palette else { isHidden = true; return }
        isHidden = false
        if Preferences.colorTheme == .flowing {
            FlowingPastel.animate(gradient, opacity: palette.tintOpacity)
        } else {
            FlowingPastel.stop(gradient)
            gradient.colors = [palette.tintTop, palette.tintBottom].map { $0.withAlphaComponent(palette.tintOpacity).cgColor }
        }
        gradient.cornerRadius = Appearance.windowCornerRadius
        if #available(macOS 26.0, *) { gradient.cornerCurve = .continuous }
    }
}
