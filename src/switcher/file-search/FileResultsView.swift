import Cocoa
import QuickLookThumbnailing

/// The colors both groups' headers and the results are drawn with.
private struct Ink {
    let text = Appearance.fontColor
    let accent = Appearance.highlightFocusedBorderColor
    /// The accent as text: lighter on a dark switcher
    var label: NSColor { Appearance.currentTheme == .dark ? accent.blended(withFraction: 0.55, of: .white) ?? accent : accent }
    var soft: NSColor { text.withAlphaComponent(0.62) }
    var card: NSColor { NSColor(white: 1, alpha: Appearance.currentTheme == .dark ? 0.09 : 0.5) }

    func line(_ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, _ breaking: NSLineBreakMode = .byTruncatingTail, _ alignment: NSTextAlignment = .natural) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = breaking
        paragraph.alignment = alignment
        return [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph]
    }

    /// The words around a match, the match itself standing out
    func text(_ snippet: Snippet, _ size: CGFloat, _ breaking: NSLineBreakMode) -> NSAttributedString {
        let text = NSMutableAttributedString(string: snippet.before, attributes: line(size, .regular, soft, breaking))
        text.append(NSAttributedString(string: snippet.match, attributes: line(size, .bold, label, breaking)))
        text.append(NSAttributedString(string: snippet.after, attributes: line(size, .regular, soft, breaking)))
        return text
    }

    /// Returns the button's frame, its right edge on `right`.
    func button(_ title: String, right: CGFloat, midY: CGFloat, filled: Bool) -> CGRect {
        let style = line(12, .semibold, filled ? .white : label)
        let size = (title as NSString).size(withAttributes: style)
        let frame = CGRect(x: right - ceil(size.width) - 22, y: midY - 13, width: ceil(size.width) + 22, height: 26)
        (filled ? accent : accent.withAlphaComponent(0.15)).setFill()
        NSBezierPath(roundedRect: frame, xRadius: 13, yRadius: 13).fill()
        (title as NSString).draw(at: CGPoint(x: frame.minX + 11, y: midY - size.height / 2), withAttributes: style)
        return frame
    }
}

private func firstButtonTitle(_ isFirst: Bool) -> String {
    (isFirst ? "★ " : "☆ ") + (isFirst ? NSLocalizedString("Comes first", comment: "On the search group shown first") : NSLocalizedString("Put first", comment: "Button that shows this search group first"))
}

/// "Open windows", above the tiles while searching.
final class SearchGroupHeader: NSView {
    static let height = CGFloat(34)
    private var button = CGRect.zero
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let ink = Ink()
        let count = Windows.list.filter { Windows.shouldDisplay($0) }.count
        let title = NSLocalizedString("Open windows", comment: "Search group") + (count > 0 ? "  \(count)" : "")
        (title as NSString).draw(at: CGPoint(x: 4, y: 8), withAttributes: ink.line(14, .bold, count > 0 ? ink.text : ink.soft))
        button = ink.button(firstButtonTitle(!Preferences.searchFilesFirst), right: bounds.width - 2, midY: 17, filled: false)
    }

    func containsButton(_ point: CGPoint) -> Bool { !isHidden && button.contains(point) }
}

/// The list of what was found, with a closer look at the selected one. Drawn by hand: it changes at every keystroke.
final class FileResultsView: NSView {
    enum Target: Equatable { case row(Int), kind(FoundKind?), deep, open, reveal, filesFirst, windowsFirst, nothing }

    /// Fewer on a small screen, so the windows keep some room
    static var visibleRows: Int { TilesPanel.maxThumbnailsHeight() > 760 ? 7 : 5 }
    private static let rowHeight = CGFloat(42)
    private static let headerHeight = CGFloat(44)
    private static let deepHeight = CGFloat(46)
    private static let listTop = headerHeight + deepHeight
    static var height: CGFloat { listTop + rowHeight * CGFloat(visibleRows) + 12 }
    private static let home = NSHomeDirectory()
    private var firstRow = 0
    private var wheel = CGFloat(0)
    private var targets = [(CGRect, Target)]()
    private var icons = [String: NSImage]()
    private var picture: (path: String, image: NSImage)?
    private var glance: (path: String, text: String)?
    private var pictureAsked: String?
    private static let looks = DispatchQueue(label: "fileLooks", qos: .userInitiated, attributes: .concurrent)
    override var isFlipped: Bool { true }

    private static let sizes: ByteCountFormatter = { let f = ByteCountFormatter(); f.countStyle = .file; return f }()
    private static let dates: DateFormatter = { let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .short; f.doesRelativeDateFormatting = true; return f }()

    private var list: CGRect { CGRect(x: 8, y: Self.listTop, width: (bounds.width * 0.46).rounded(), height: Self.rowHeight * CGFloat(Self.visibleRows)) }

    func scrollToTop() { firstRow = 0; wheel = 0 }

    func clear() {
        scrollToTop()
        icons = [:]
        picture = nil
        glance = nil
        pictureAsked = nil
        targets = []
    }

    func reveal(_ index: Int) {
        firstRow = max(0, min(max(min(firstRow, index), index - Self.visibleRows + 1), max(0, FileResults.items.count - Self.visibleRows)))
    }

    func target(at point: CGPoint) -> Target { targets.last { $0.0.contains(point) }?.1 ?? .nothing }

    override func scrollWheel(with event: NSEvent) {
        wheel -= event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : Self.rowHeight)
        let rows = Int(wheel / Self.rowHeight)
        guard rows != 0 else { return }
        wheel -= CGFloat(rows) * Self.rowHeight
        firstRow = max(0, min(firstRow + rows, FileResults.items.count - Self.visibleRows))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink = Ink()
        targets = []
        ink.card.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).fill()
        drawHeader(ink)
        drawDeepSwitch(ink)
        guard !FileResults.items.isEmpty else {
            let style = ink.line(14, .medium, ink.soft, .byTruncatingTail, .center)
            (NSLocalizedString("Nothing found", comment: "") as NSString).draw(in: CGRect(x: 0, y: bounds.midY, width: bounds.width, height: 22), withAttributes: style)
            return
        }
        let last = min(FileResults.items.count, firstRow + Self.visibleRows)
        for index in firstRow..<max(firstRow, last) { drawRow(index, ink) }
        drawScroller(ink)
        drawDetails(FileResults.items[FileResults.state.selected], ink)
    }

    private func drawHeader(_ ink: Ink) {
        let midY = Self.headerHeight / 2
        let style = ink.line(14, .bold, ink.text)
        let title = NSLocalizedString("On this Mac", comment: "Search group: apps and files") as NSString
        title.draw(at: CGPoint(x: 16, y: midY - 9), withAttributes: style)
        let button = ink.button(firstButtonTitle(Preferences.searchFilesFirst), right: bounds.width - 12, midY: midY, filled: false)
        targets.append((button, .filesFirst))
        var x = 16 + ceil(title.size(withAttributes: style).width) + 16
        for kind in [nil] + FoundKind.filters.map({ $0 as FoundKind? }) {
            let isOn = FileResults.kind == kind
            let text = ink.line(12, isOn ? .semibold : .medium, isOn ? .white : ink.soft)
            let name = Self.name(kind) as NSString, size = name.size(withAttributes: text)
            let chip = CGRect(x: x, y: midY - 12, width: ceil(size.width) + 18, height: 24)
            guard chip.maxX < button.minX - 6 else { break }
            (isOn ? ink.accent : ink.text.withAlphaComponent(0.07)).setFill()
            NSBezierPath(roundedRect: chip, xRadius: 12, yRadius: 12).fill()
            name.draw(at: CGPoint(x: chip.minX + 9, y: midY - size.height / 2), withAttributes: text)
            targets.append((chip, .kind(kind)))
            x = chip.maxX + 6
        }
    }

    /// Says what it does right where it is switched, since nobody can guess it from its name.
    private func drawDeepSwitch(_ ink: Ink) {
        let isOn = Preferences.searchDeep
        let box = CGRect(x: 10, y: Self.headerHeight + 1, width: bounds.width - 20, height: 38)
        let path = NSBezierPath(roundedRect: box.insetBy(dx: 0.75, dy: 0.75), xRadius: 12, yRadius: 12)
        let pink = NSColor(red: 0.95, green: 0.45, blue: 0.68, alpha: 1)
        NSGradient(starting: ink.accent.withAlphaComponent(isOn ? 0.34 : 0.2), ending: pink.withAlphaComponent(isOn ? 0.34 : 0.2))?.draw(in: path, angle: 0)
        ink.accent.withAlphaComponent(isOn ? 1 : 0.5).setStroke()
        path.lineWidth = 1.5
        path.stroke()
        targets.append((box, .deep))
        let knobSide = CGFloat(18)
        let track = CGRect(x: box.maxX - 50, y: box.midY - 11, width: 40, height: 22)
        (isOn ? ink.accent : ink.text.withAlphaComponent(0.25)).setFill()
        NSBezierPath(roundedRect: track, xRadius: 11, yRadius: 11).fill()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: CGRect(x: isOn ? track.maxX - knobSide - 2 : track.minX + 2, y: track.minY + 2, width: knobSide, height: knobSide)).fill()
        let key = "⌘D" as NSString, keyStyle = ink.line(12, .semibold, ink.soft), keySize = key.size(withAttributes: keyStyle)
        let keyX = track.minX - ceil(keySize.width) - 10
        key.draw(at: CGPoint(x: keyX, y: box.midY - keySize.height / 2), withAttributes: keyStyle)
        let title = ("✨ " + NSLocalizedString("Deep search", comment: "Switch: also search the text inside files and pictures")) as NSString
        let titleStyle = ink.line(14, .bold, ink.label), titleSize = title.size(withAttributes: titleStyle)
        title.draw(at: CGPoint(x: box.minX + 12, y: box.midY - titleSize.height / 2), withAttributes: titleStyle)
        let progress = isOn ? DeepIndex.progress : nil
        let about = progress.map { String(format: NSLocalizedString("Reading your files: %d%%", comment: "Next to Deep search, while it gets ready. %d is a percentage"), Int($0 * 100)) }
            ?? NSLocalizedString("Also finds words inside documents and pictures", comment: "Explains Deep search")
        let x = box.minX + 12 + ceil(titleSize.width) + 12
        (about as NSString).draw(in: CGRect(x: x, y: box.midY - 8, width: max(0, keyX - x - 10), height: 17), withAttributes: ink.line(12.5, .medium, ink.text.withAlphaComponent(0.8)))
    }

    private static func name(_ kind: FoundKind?) -> String {
        switch kind {
            case .app: return NSLocalizedString("Apps", comment: "Search filter")
            case .folder: return NSLocalizedString("Folders", comment: "Search filter")
            case .image: return NSLocalizedString("Images", comment: "Search filter")
            case .video: return NSLocalizedString("Videos", comment: "Search filter")
            case .document: return NSLocalizedString("Documents", comment: "Search filter")
            default: return NSLocalizedString("Everything", comment: "Search filter: every kind of file")
        }
    }

    private func drawRow(_ index: Int, _ ink: Ink) {
        let item = FileResults.items[index]
        let row = CGRect(x: list.minX, y: list.minY + CGFloat(index - firstRow) * Self.rowHeight, width: list.width, height: Self.rowHeight)
        targets.append((row, .row(index)))
        if FileResults.state.selected == index {
            let isFocused = FileResults.ownsSelection
            let box = NSBezierPath(roundedRect: row.insetBy(dx: 1, dy: 1), xRadius: 11, yRadius: 11)
            ink.accent.withAlphaComponent(isFocused ? 0.24 : 0.08).setFill()
            box.fill()
            if isFocused { ink.accent.setStroke(); box.lineWidth = 1.8; box.stroke() }
        }
        if let answer = item.answer { drawEmoji(answer.icon, CGRect(x: row.minX + 9, y: row.midY - 14, width: 28, height: 28)) }
        else { icon(item).draw(in: CGRect(x: row.minX + 9, y: row.midY - 14, width: 28, height: 28), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil) }
        let x = row.minX + 46, width = row.width - 58
        (item.name as NSString).draw(in: CGRect(x: x, y: row.minY + 5, width: width, height: 18), withAttributes: ink.line(13.5, .medium, ink.text, .byTruncatingMiddle))
        let under = CGRect(x: x, y: row.minY + 22, width: width, height: 15)
        if let snippet = item.snippet { return ink.text(snippet, 11, .byTruncatingTail).draw(in: under) }
        ((item.answer?.subtitle ?? FileSearchResolver.shortFolder(item.path, home: Self.home)) as NSString).draw(in: under, withAttributes: ink.line(11, .regular, ink.soft, .byTruncatingMiddle))
    }

    private func drawScroller(_ ink: Ink) {
        let count = CGFloat(FileResults.items.count), rows = CGFloat(Self.visibleRows)
        guard count > rows else { return }
        let length = max(28, list.height * rows / count)
        let y = list.minY + (list.height - length) * CGFloat(firstRow) / (count - rows)
        ink.text.withAlphaComponent(0.2).setFill()
        NSBezierPath(roundedRect: CGRect(x: list.maxX + 4, y: y, width: 4, height: length), xRadius: 2, yRadius: 2).fill()
    }

    private func drawDetails(_ item: FoundItem, _ ink: Ink) {
        let area = CGRect(x: list.maxX + 18, y: list.minY, width: bounds.width - list.maxX - 34, height: list.height)
        if let answer = item.answer { return drawAnswer(answer, area, ink) }
        let size = item.kind == .app || item.kind == .folder ? nil : item.size.map { Self.sizes.string(fromByteCount: $0) }
        let facts = [(NSLocalizedString("Kind", comment: "What sort of file it is, before e.g. PDF document"), [item.typeName, size].compactMap { $0 }.joined(separator: " · ")),
            (NSLocalizedString("Modified", comment: "Before the date a file was last changed"), item.modifiedAt.map { Self.dates.string(from: $0) } ?? ""),
            (NSLocalizedString("Where", comment: "Before the folder a file is in"), FileSearchResolver.shortFolder(item.path, home: Self.home))].filter { !$0.1.isEmpty }
        let buttonsHeight = CGFloat(36), snippetHeight = item.snippet == nil ? CGFloat(0) : 40
        let stage = CGRect(x: area.minX, y: area.minY, width: area.width, height: max(40, area.height - 30 - Self.factHeight * CGFloat(facts.count) - snippetHeight - buttonsHeight))
        drawStage(item, stage, ink)
        askForPicture(item, CGSize(width: stage.width, height: 200))
        var y = stage.maxY + 6
        (item.name as NSString).draw(in: CGRect(x: area.minX, y: y, width: area.width, height: 20), withAttributes: ink.line(14.5, .semibold, ink.text, .byTruncatingMiddle))
        y += 24
        if let snippet = item.snippet {
            ink.text(snippet, 12, .byWordWrapping).draw(with: CGRect(x: area.minX, y: y, width: area.width, height: 34), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            y += snippetHeight
        }
        drawFacts(facts, area, y, ink)
        let midY = area.maxY - 14
        let open = ink.button(NSLocalizedString("Open", comment: "Opens the selected file") + "  ↩", right: area.maxX, midY: midY, filled: true)
        let reveal = ink.button(NSLocalizedString("Show in Finder", comment: "") + "  ⌘↩", right: open.minX - 8, midY: midY, filled: false)
        targets.append((open, .open))
        targets.append((reveal, .reveal))
    }

    private static let factHeight = CGFloat(22)

    private func drawFacts(_ facts: [(String, String)], _ area: CGRect, _ top: CGFloat, _ ink: Ink) {
        var y = top
        for (label, value) in facts {
            ink.text.withAlphaComponent(0.1).setFill()
            CGRect(x: area.minX, y: y, width: area.width, height: 1).fill()
            let style = ink.line(12, .regular, ink.soft), width = ceil((label as NSString).size(withAttributes: style).width) + 14
            (label as NSString).draw(at: CGPoint(x: area.minX, y: y + 4), withAttributes: style)
            (value as NSString).draw(in: CGRect(x: area.minX + width, y: y + 4, width: area.width - width, height: 16), withAttributes: ink.line(12, .medium, ink.text, .byTruncatingMiddle, .right))
            y += Self.factHeight
        }
    }

    private func drawEmoji(_ emoji: String, _ place: CGRect) {
        let style: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: place.height * 0.78)], size = (emoji as NSString).size(withAttributes: style)
        (emoji as NSString).draw(at: CGPoint(x: place.midX - size.width / 2, y: place.midY - size.height / 2), withAttributes: style)
    }

    /// The answer as large as it fits, over what it was made from.
    private func drawAnswer(_ answer: QuickAnswer, _ area: CGRect, _ ink: Ink) {
        let stage = CGRect(x: area.minX, y: area.minY, width: area.width, height: max(40, area.height - 42 - Self.factHeight * CGFloat(answer.facts.count)))
        ink.card.setFill()
        NSBezierPath(roundedRect: stage, xRadius: 10, yRadius: 10).fill()
        let text = answer.title as NSString, room = stage.width - 28
        let wide = text.size(withAttributes: ink.line(30, .bold, ink.text)).width
        let size = max(13, min(30, 30 * room / wide))
        // a low one has no room for the picture
        let side = stage.height < 130 ? 0 : min(44, stage.height * 0.36), middle = stage.midY + side / 2
        if side > 0 { drawEmoji(answer.icon, CGRect(x: stage.midX - side / 2, y: middle - size * 0.7 - side - 6, width: side, height: side)) }
        text.draw(in: CGRect(x: stage.minX + 14, y: middle - size * 0.65, width: room, height: size * 1.4), withAttributes: ink.line(size, .bold, ink.label, .byTruncatingTail, .center))
        (answer.subtitle as NSString).draw(in: CGRect(x: stage.minX + 14, y: middle + size * 0.8, width: room, height: 18), withAttributes: ink.line(12.5, .medium, ink.soft, .byTruncatingMiddle, .center))
        drawFacts(answer.facts.map { ($0.label, $0.value) }, area, stage.maxY + 6, ink)
        var title = "run"
        if case .copy = answer.act { title = "copy" }
        if FileResults.asked == answer { title = "again" }
        targets.append((ink.button(QuickActions.answers.text(title) + "  ↩", right: area.maxX, midY: area.maxY - 14, filled: true), .open))
    }

    /// How the file starts when it is text, else its picture, else its icon.
    private func drawStage(_ item: FoundItem, _ stage: CGRect, _ ink: Ink) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        if let glance, glance.path == item.path {
            let page = NSBezierPath(roundedRect: stage, xRadius: 10, yRadius: 10)
            ink.card.setFill()
            page.fill()
            page.addClip()
            var style = ink.line(10.5, .regular, ink.text.withAlphaComponent(0.85), .byWordWrapping)
            style[.font] = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .regular)
            return (glance.text as NSString).draw(with: stage.insetBy(dx: 12, dy: 9), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: style)
        }
        let hasPicture = picture?.path == item.path
        let image = hasPicture ? picture!.image : icon(item)
        let side = min(96, stage.height - 8)
        let room = hasPicture ? stage : CGRect(x: stage.midX - side / 2, y: stage.midY - side / 2, width: side, height: side)
        let scale = min(room.width / image.size.width, room.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let frame = CGRect(x: room.midX - size.width / 2, y: room.midY - size.height / 2, width: size.width, height: size.height)
        if hasPicture { NSBezierPath(roundedRect: frame, xRadius: 8, yRadius: 8).addClip() }
        image.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
    }

    private func icon(_ item: FoundItem) -> NSImage {
        if let known = icons[item.path] { return known }
        let icon = NSWorkspace.shared.icon(forFile: item.path)
        icon.size = NSSize(width: 128, height: 128)
        icons[item.path] = icon
        return icon
    }

    private func askForPicture(_ item: FoundItem, _ size: CGSize) {
        guard item.kind != .app, item.kind != .folder, picture?.path != item.path, pictureAsked != item.path else { return }
        pictureAsked = item.path
        // the arrows may only be passing by
        Self.looks.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard DispatchQueue.main.sync(execute: { self?.pictureAsked == item.path }) else { return }
            if item.kind == .document || item.kind == .other, let text = DeepReader.glance(item.path) {
                return DispatchQueue.main.async { self?.show(item.path) { $0.glance = (item.path, text) } }
            }
            let request = QLThumbnailGenerator.Request(fileAt: URL(fileURLWithPath: item.path), size: size, scale: 2, representationTypes: .thumbnail)
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { thumbnail, _ in
                guard let image = thumbnail?.nsImage else { return }
                DispatchQueue.main.async { self?.show(item.path) { $0.picture = (item.path, image) } }
            }
        }
    }

    private func show(_ path: String, _ keep: (FileResultsView) -> Void) {
        guard pictureAsked == path else { return }
        keep(self)
        needsDisplay = true
    }
}
