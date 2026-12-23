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

    static func matching(_ color: NSColor) -> ColorPalette {
        ColorPalette(accent: color, tintTop: color, tintBottom: color, tintOpacity: 0.26, isDark: nil)
    }

    private static func rgb(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Finds the color that stands out in a picture.
enum DominantColor {
    private static let hueBins = 12
    private static let minimumShare = 0.04

    /// `pixels` is RGBA, 4 bytes per pixel. Nil when the picture is close to grayscale.
    static func find(_ pixels: [UInt8]) -> NSColor? {
        var bins = Array(repeating: (weight: 0.0, r: 0.0, g: 0.0, b: 0.0), count: hueBins)
        for i in stride(from: 0, to: pixels.count - 3, by: 4) {
            let (r, g, b) = (Double(pixels[i]) / 255, Double(pixels[i + 1]) / 255, Double(pixels[i + 2]) / 255)
            guard let (hue, weight) = hueAndWeight(r, g, b) else { continue }
            let bin = min(hueBins - 1, Int(hue * Double(hueBins)))
            bins[bin].weight += weight
            bins[bin].r += r * weight
            bins[bin].g += g * weight
            bins[bin].b += b * weight
        }
        guard let best = bins.max(by: { $0.weight < $1.weight }), best.weight > Double(pixels.count / 4) * minimumShare else { return nil }
        return readable(NSColor(srgbRed: best.r / best.weight, green: best.g / best.weight, blue: best.b / best.weight, alpha: 1))
    }

    private static func hueAndWeight(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double)? {
        let high = max(r, g, b)
        let delta = high - min(r, g, b)
        guard high > 0.15, delta / high > 0.15 else { return nil }
        let sector = high == r ? (g - b) / delta : high == g ? (b - r) / delta + 2 : (r - g) / delta + 4
        return ((sector / 6).truncatingRemainder(dividingBy: 1) + (sector < 0 ? 1 : 0), delta)
    }

    /// Muddy or very dark picks would make the selection border hard to see.
    private static func readable(_ color: NSColor) -> NSColor {
        NSColor(colorSpace: .sRGB, hue: color.hueComponent, saturation: min(max(color.saturationComponent, 0.45), 0.85),
            brightness: min(max(color.brightnessComponent, 0.75), 0.95), alpha: 1)
    }
}
