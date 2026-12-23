import Cocoa

/// Pastel colors that keep drifting from one to the next. The clock picks the point in the cycle, so the
/// switcher carries on where it left off instead of starting over each time.
enum FlowingPastel {
    static let period: TimeInterval = 15
    static let tints = [0xFFD0E2, 0xE2D4FF, 0xC9E0FF, 0xC8F2E0, 0xFFE3C4].map(ColorPalette.rgb)
    private static let accents = [0xEE6FA0, 0x8B7CF8, 0x4F97EE, 0x35B58A, 0xF0935A].map(ColorPalette.rgb)

    static func palette(at time: TimeInterval = Date().timeIntervalSinceReferenceDate) -> ColorPalette {
        let position = progress(at: time) * Double(tints.count)
        return ColorPalette(accent: blend(accents, position), tintTop: blend(tints, position), tintBottom: blend(tints, position + 2),
            tintOpacity: 0.72, isDark: false)
    }

    static func progress(at time: TimeInterval) -> Double {
        time.truncatingRemainder(dividingBy: period) / period
    }

    static func animate(_ gradient: CAGradientLayer, opacity: CGFloat) {
        let steps = tints.indices.map { index in
            [tints[index], tints[(index + 2) % tints.count]].map { $0.withAlphaComponent(opacity).cgColor }
        }
        gradient.colors = steps[0]
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let flow = CAKeyframeAnimation(keyPath: "colors")
        flow.values = steps + [steps[0]]
        flow.duration = period
        flow.repeatCount = .infinity
        flow.timeOffset = progress(at: Date().timeIntervalSinceReferenceDate) * period
        flow.isRemovedOnCompletion = false
        gradient.add(flow, forKey: animationKey)
    }

    static func stop(_ gradient: CAGradientLayer) { gradient.removeAnimation(forKey: animationKey) }

    private static let animationKey = "flow"

    private static func blend(_ colors: [NSColor], _ position: Double) -> NSColor {
        let index = Int(position)
        let from = colors[index % colors.count], to = colors[(index + 1) % colors.count], share = CGFloat(position - Double(index))
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * share }
        return NSColor(srgbRed: mix(from.redComponent, to.redComponent), green: mix(from.greenComponent, to.greenComponent),
            blue: mix(from.blueComponent, to.blueComponent), alpha: 1)
    }
}
