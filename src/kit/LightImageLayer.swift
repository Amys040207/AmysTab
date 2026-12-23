import Cocoa

/// this is a lightweight CALayer which displays an image
/// it is an alternative to NSView-based image display, avoiding AppKit overhead (layout recursion, responder chain, drag-and-drop)
class LightImageLayer: CALayer {
    /// One window of a picture made of several. `frame` is in the same top-left coordinates as the whole area.
    struct Piece {
        let id: CGWindowID
        let frame: CGRect
        let contents: CALayerContents?
        let icon: CALayerContents?
    }

    private var pieceLayers = [CGWindowID: LightImageLayer]()

    override init() {
        super.init()
        contentsGravity = .resize
        magnificationFilter = .trilinear
        minificationFilter = .trilinear
        minificationFilterBias = 0.0
        shouldRasterize = false
        delegate = NoAnimationDelegate.shared
    }

    required init?(coder: NSCoder) {
        fatalError("Class only supports programmatic initialization")
    }

    override init(layer: Any) {
        super.init(layer: layer)
    }

    func updateContents(_ caLayerContents: CALayerContents, _ size: NSSize) {
        removePieces()
        switch caLayerContents {
        case .cgImage(let image?):
            contents = image
        case .pixelBuffer(let pixelBuffer?):
            contents = CVPixelBufferGetIOSurface(pixelBuffer)?.takeUnretainedValue()
        default: break
        }
        if frame.size != size {
            frame.size = size
        }
    }

    func releaseImage() {
        contents = nil
        removePieces()
    }

    func updatePieces(_ pieces: [Piece], in area: CGRect, _ size: NSSize, yDown: Bool) {
        releaseImage()
        if frame.size != size { frame.size = size }
        guard area.width > 0, area.height > 0 else { return }
        let scaleX = size.width / area.width, scaleY = size.height / area.height
        for piece in pieces {
            let layer = LightImageLayer()
            let y = yDown ? piece.frame.minY - area.minY : area.maxY - piece.frame.maxY
            let place = CGRect(x: (piece.frame.minX - area.minX) * scaleX, y: y * scaleY,
                width: piece.frame.width * scaleX, height: piece.frame.height * scaleY).insetBy(dx: 1, dy: 1)
            if let contents = piece.contents { layer.updateContents(contents, place.size) } else { layer.frame.size = place.size }
            layer.frame.origin = place.origin
            layer.cornerRadius = 5
            layer.masksToBounds = true
            if piece.contents == nil { layer.backgroundColor = NSColor.gray.withAlphaComponent(0.25).cgColor }
            if let icon = piece.icon {
                let side = min(48, min(place.width, place.height) * 0.4)
                let iconLayer = LightImageLayer()
                iconLayer.updateContents(icon, NSSize(width: side, height: side))
                iconLayer.frame.origin = CGPoint(x: (place.width - side) / 2, y: yDown ? place.height - side - 6 : 6)
                layer.addSublayer(iconLayer)
            }
            addSublayer(layer)
            pieceLayers[piece.id] = layer
        }
    }

    /// False when this picture has no such piece.
    @discardableResult
    func updatePiece(_ id: CGWindowID, _ contents: CALayerContents) -> Bool {
        guard let layer = pieceLayers[id] else { return false }
        layer.updateContents(contents, layer.frame.size)
        layer.backgroundColor = nil
        return true
    }

    private func removePieces() {
        pieceLayers.values.forEach { $0.removeFromSuperlayer() }
        pieceLayers.removeAll()
    }
}
