import Cocoa

/// The dominant color of the wallpaper, for the "Match wallpaper" color theme.
/// It is read from the wallpaper on screen: the picture file may be deleted, be a video, or sit in a folder macOS guards with a prompt.
enum WallpaperColor {
    private static let minimumInterval: TimeInterval = 30
    private(set) static var current: NSColor?
    private static var lastRead: TimeInterval?
    private static let queue = DispatchQueue(label: "wallpaperColor", qos: .utility)

    static func refresh() {
        guard Preferences.colorTheme == .wallpaper else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let lastRead, now - lastRead < minimumInterval { return }
        lastRead = now
        let screen = NSScreen.preferred.frame
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.height
        let center = CGPoint(x: screen.midX, y: primaryHeight - screen.midY)
        queue.async {
            guard let image = capture(center), let pixels = pixels(image) else { return }
            let color = DominantColor.find(pixels)
            DispatchQueue.main.async {
                current = color
                Appearance.updatePalette()
            }
        }
    }

    private static func capture(_ center: CGPoint) -> CGImage? {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        let wallpaper = windows.first {
            guard let layer = $0[kCGWindowLayer as String] as? Int, layer < Int(CGWindowLevelForKey(.desktopIconWindow)),
                  let name = $0[kCGWindowName as String] as? String, name.hasPrefix("Wallpaper") || name.hasPrefix("Desktop Picture"),
                  let bounds = $0[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else { return false }
            return frame.contains(center)
        }
        guard var id = wallpaper?[kCGWindowNumber as String] as? CGWindowID else { return nil }
        let images = CGSHWCaptureWindowList(CGS_CONNECTION, &id, 1, [.ignoreGlobalClipShape, .nominalResolution]).takeRetainedValue() as? [CGImage]
        return images?.first
    }

    private static func pixels(_ image: CGImage) -> [UInt8]? {
        let (width, height) = (48, 32)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? bytes : nil
    }
}
