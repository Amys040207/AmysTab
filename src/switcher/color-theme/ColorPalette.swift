import Cocoa

/// Colors a color theme applies on top of the light and dark themes. See `ColorThemeSpecs.md`.
struct ColorPalette: Equatable {
    let accent: NSColor
    let tintTop: NSColor
    let tintBottom: NSColor
    let tintOpacity: CGFloat
    /// Set by palettes that are only readable on one side; it wins over the user's light/dark choice.
    let isDark: Bool?

    static let puppy = ColorPalette(accent: rgb(0x7A6BF5), tintTop: rgb(0x9C8CFF), tintBottom: rgb(0xFF93AE), tintOpacity: 0.32, isDark: nil)
    static let pastel = ColorPalette(accent: rgb(0xF27BA5), tintTop: rgb(0xFFD6E7), tintBottom: rgb(0xCDE9FF), tintOpacity: 0.7, isDark: false)
    static let midnight = ColorPalette(accent: rgb(0x6EA8FF), tintTop: rgb(0x0A1030), tintBottom: rgb(0x1D1444), tintOpacity: 0.72, isDark: true)

    static func rgb(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
