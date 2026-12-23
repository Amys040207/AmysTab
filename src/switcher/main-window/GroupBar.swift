import Cocoa

/// The right end of the search box: the Group button, or the layouts to choose from once it was clicked.
final class GroupBar: CALayer {
    private static let height = CGFloat(32)
    private static let picture = CGSize(width: 30, height: 20)
    private static let cellWidth = CGFloat(38)
    private let label = CATextLayer()
    private let close = CATextLayer()
    private var pictures = [SplitLayout: CALayer]()
    private var hitAreas = [(CGRect, () -> Void)]()

    override init() {
        super.init()
        delegate = NoAnimationDelegate.shared
        for text in [label, close] {
            text.delegate = NoAnimationDelegate.shared
            text.fontSize = 14
            text.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
            text.contentsScale = 2
            addSublayer(text)
        }
        close.string = "✕"
        close.alignmentMode = .center
        for layout in SplitLayout.allCases {
            let picture = CALayer()
            picture.delegate = NoAnimationDelegate.shared
            picture.cornerRadius = 8
            for _ in layout.cells {
                let cell = CALayer()
                cell.delegate = NoAnimationDelegate.shared
                cell.cornerRadius = 2
                cell.borderWidth = 1.2
                picture.addSublayer(cell)
            }
            addSublayer(picture)
            pictures[layout] = picture
        }
    }

    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError("Class only supports programmatic initialization") }

    private static var title: String { NSLocalizedString("Group", comment: "Button that arranges several windows side by side") }

    static func width(isCompact: Bool) -> CGFloat {
        if GroupBuilder.isOn { return cellWidth * CGFloat(SplitLayout.allCases.count) + 34 }
        return isCompact ? cellWidth + 6 : cellWidth + 14 + ceil((title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 14, weight: .semibold)]).width)
    }

    func update(_ area: CGRect, isCompact: Bool, accent: NSColor, text: NSColor) {
        frame = area
        hitAreas = []
        let y = (area.height - Self.height) / 2
        let isOn = GroupBuilder.isOn
        cornerRadius = isOn ? 0 : area.height / 2
        backgroundColor = isOn ? nil : accent.withAlphaComponent(0.16).cgColor
        label.isHidden = isOn || isCompact
        close.isHidden = !isOn
        for (index, layout) in SplitLayout.allCases.enumerated() {
            let picture = pictures[layout]!
            picture.isHidden = !isOn && layout != .quarters
            let isChosen = isOn && layout == GroupBuilder.layout
            picture.frame = CGRect(x: isOn ? CGFloat(index) * Self.cellWidth : 6, y: y, width: Self.cellWidth - 2, height: Self.height)
            picture.backgroundColor = isChosen ? accent.withAlphaComponent(0.2).cgColor : nil
            draw(layout, in: picture, color: isOn && !isChosen ? text.withAlphaComponent(0.6) : accent, filled: isChosen ? GroupBuilder.pickedCount : 0)
            if isOn { hitAreas.append((picture.frame, { GroupBuilder.choose(layout) })) }
        }
        if isOn {
            close.foregroundColor = text.withAlphaComponent(0.7).cgColor
            close.frame = CGRect(x: area.width - 32, y: y + 7, width: 26, height: 18)
            hitAreas.append((CGRect(x: area.width - 34, y: 0, width: 34, height: area.height), { GroupBuilder.cancel() }))
        } else {
            label.string = Self.title
            label.foregroundColor = accent.cgColor
            label.frame = CGRect(x: Self.cellWidth + 6, y: y + 7, width: area.width - Self.cellWidth - 8, height: 18)
            hitAreas.append((bounds, { GroupBuilder.start() }))
        }
    }

    private func draw(_ layout: SplitLayout, in picture: CALayer, color: NSColor, filled: Int) {
        let origin = CGPoint(x: (picture.bounds.width - Self.picture.width) / 2, y: (picture.bounds.height - Self.picture.height) / 2)
        for (index, cell) in layout.cells.enumerated() {
            let shape = picture.sublayers![index]
            shape.frame = CGRect(x: origin.x + cell.minX * Self.picture.width, y: origin.y + (1 - cell.maxY) * Self.picture.height,
                width: cell.width * Self.picture.width, height: cell.height * Self.picture.height).insetBy(dx: 0.8, dy: 0.8)
            shape.borderColor = color.cgColor
            shape.backgroundColor = index < filled ? color.cgColor : nil
        }
    }

    /// `point` is in the search box.
    func action(at point: CGPoint) -> (() -> Void)? {
        let local = CGPoint(x: point.x - frame.minX, y: point.y - frame.minY)
        return hitAreas.first { $0.0.contains(local) }?.1
    }
}
