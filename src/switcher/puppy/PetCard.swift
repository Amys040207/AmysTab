import Cocoa

/// A picture of both pets, dressed as they are, to send to friends. See `WardrobeSpecs.md`.
enum PetCard {
    static let size = CGSize(width: 1080, height: 1350)
    static let page = "github.com/Amys040207/AmysTab"
    private static let petScale = CGFloat(3.9)
    /// Where the paws rest
    private static let floor = CGFloat(470)

    static func draw(_ scene: CardScenes.Scene) -> CGImage? {
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let before = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        defer { NSGraphicsContext.current = before }
        scene.draw(context)
        NSColor(white: 1, alpha: scene.isDark ? 0.2 : 0.72).setFill()
        NSBezierPath(roundedRect: CGRect(x: 60, y: floor - 230, width: 960, height: 230), xRadius: 56, yRadius: 56).fill()
        drawPet(onLeft: true, midX: 290, context)
        drawPet(onLeft: false, midX: 790, context)
        let ink = scene.isDark ? NSColor.white : ColorPalette.rgb(0x3B2963)
        write("AmysTab", 64, .heavy, ink, midY: floor - 88)
        write(Wardrobe.shared.text("cardDays", max(1, PuppyCloset.days)), 36, .semibold, ink.withAlphaComponent(0.75), midY: floor - 158)
        write(page, 28, .medium, ink.withAlphaComponent(0.6), midY: 90)
        return context.makeImage()
    }

    /// The background alone, small, to choose from.
    static func thumbnail(_ scene: CardScenes.Scene, width: CGFloat) -> NSImage {
        let scale = width / size.width
        return NSImage(size: CGSize(width: width, height: size.height * scale), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: scale, y: scale)
            scene.draw(context)
            return true
        }
    }

    private static func drawPet(onLeft: Bool, midX: CGFloat, _ context: CGContext) {
        let puppy = PuppyView(mirrored: onLeft)
        puppy.wear(PuppyCloset.outfit(onLeft: onLeft), turned: PuppyCloset.turned(onLeft: onLeft), name: PuppyCloset.name(onLeft: onLeft))
        puppy.show(.happy, animated: false)
        guard let picture = puppy.picture(of: CGRect(origin: .zero, size: PuppyView.canvas), scale: petScale) else { return }
        let place = CGSize(width: PuppyView.canvas.width * petScale, height: PuppyView.canvas.height * petScale)
        context.draw(picture, in: CGRect(x: midX - place.width / 2, y: floor - PuppyView.edgeY * petScale, width: place.width, height: place.height))
    }

    private static func write(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, midY: CGFloat) {
        let words = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color]), room = words.size()
        words.draw(at: CGPoint(x: (Self.size.width - room.width) / 2, y: midY - room.height / 2))
    }
}

private extension CardScenes.Scene {
    /// Fills a context of the card's size.
    func draw(_ context: CGContext) {
        let gradient = CGGradient(colorsSpace: nil, colors: [top, bottom] as CFArray, locations: nil)!
        context.saveGState()
        context.translateBy(x: 0, y: PetCard.size.height)
        context.scaleBy(x: 1, y: -1)
        context.drawLinearGradient(gradient, start: CGPoint(x: 700, y: 0), end: CGPoint(x: 380, y: PetCard.size.height), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for stroke in strokes {
            switch stroke {
            case .fill(let path, let color):
                context.setFillColor(color)
                context.addPath(path)
                context.fillPath()
            case .line(let path, let color, let width):
                context.setStrokeColor(color)
                context.setLineWidth(width)
                context.addPath(path)
                context.strokePath()
            }
        }
        context.restoreGState()
    }
}

/// The card under the "Show off" button, with what can be done with it.
final class PetCardView: NSViewController {
    private static let width = CGFloat(300)
    private static let gap = CGFloat(12)
    private static let columns = 6
    private let scenes = CardScenes.shared.scenes
    private lazy var chosen = PuppyCloset.days % max(1, scenes.count)
    private var card: CGImage?
    private let picture = NSImageView()
    private var choices = [NSButton]()

    override func loadView() {
        let width = Self.width, gap = Self.gap, height = width * PetCard.size.height / PetCard.size.width
        let small = (width - 6 * CGFloat(Self.columns - 1)) / CGFloat(Self.columns), rows = (scenes.count + Self.columns - 1) / Self.columns
        let choicesHeight = CGFloat(rows) * (small + 6) - 6
        view = NSView(frame: CGRect(x: 0, y: 0, width: width + gap * 2, height: height + choicesHeight + 28 + gap * 4))
        picture.imageScaling = .scaleProportionallyUpOrDown
        round(picture, 12)
        picture.frame = CGRect(x: gap, y: view.frame.height - gap - height, width: width, height: height)
        view.addSubview(picture)
        for (index, scene) in scenes.enumerated() {
            let column = CGFloat(index % Self.columns), row = CGFloat(index / Self.columns + 1)
            let choice = NSButton(image: PetCard.thumbnail(scene, width: small), target: nil, action: nil)
            choice.isBordered = false
            choice.imageScaling = .scaleNone
            choice.toolTip = scene.name
            choice.setAccessibilityLabel(scene.name)
            choice.onAction = { [weak self] _ in self?.choose(index) }
            round(choice, 9)
            choice.frame = CGRect(x: gap + column * (small + 6), y: picture.frame.minY - gap + 6 - row * (small + 6), width: small, height: small)
            choices.append(choice)
            view.addSubview(choice)
        }
        let texts = Wardrobe.shared, side = (width - gap) / 3
        let buttons: [(String, (NSControl) -> Void)] = [("cardCopy", { [weak self] _ in self?.copyCard() }), ("cardSave", { [weak self] _ in self?.save() }), ("cardShare", { [weak self] in self?.share($0) })]
        for (index, (title, act)) in buttons.enumerated() {
            let button = NSButton(title: texts.text(title), target: nil, action: nil)
            button.bezelStyle = .rounded
            button.onAction = act
            button.frame = CGRect(x: gap + CGFloat(index) * (side + gap / 2), y: gap, width: side, height: 28)
            view.addSubview(button)
        }
        choose(chosen)
    }

    private func round(_ view: NSView, _ radius: CGFloat) {
        view.wantsLayer = true
        view.layer!.cornerRadius = radius
        view.layer!.masksToBounds = true
    }

    private func choose(_ index: Int) {
        guard scenes.indices.contains(index) else { return }
        chosen = index
        card = PetCard.draw(scenes[index])
        picture.image = card.map { NSImage(cgImage: $0, size: PetCard.size) }
        for (other, choice) in choices.enumerated() {
            choice.layer!.borderWidth = other == index ? 3 : 0
            choice.layer!.borderColor = ColorPalette.rgb(0x8B7CF8).cgColor
        }
    }

    private var png: Data? { card.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) } }

    private var fileName: String {
        let names = [true, false].map { PuppyCloset.name(onLeft: $0) }.filter { !$0.isEmpty }.joined(separator: " & ")
        return ("AmysTab " + names).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-") + ".png"
    }

    private func copyCard() {
        guard let png else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(png, forType: .png)
        view.window?.performClose(nil)
    }

    private func save() {
        guard let png, let window = SettingsWindow.shared else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = fileName
        panel.allowedContentTypes = [.png]
        view.window?.performClose(nil)
        panel.beginSheetModal(for: window) { answer in
            guard answer == .OK, let url = panel.url else { return }
            do { try png.write(to: url) } catch { NSAlert(error: error).runModal() }
        }
    }

    private func share(_ button: NSControl) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        guard let png, (try? png.write(to: file)) != nil else { return }
        NSSharingServicePicker(items: [file]).show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
    }
}
