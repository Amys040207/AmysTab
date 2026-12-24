import Cocoa

/// The wardrobe of the two puppies. See `WardrobeSpecs.md`.
enum PuppiesTab {
    static func initTab() -> NSView {
        let texts = Wardrobe.shared
        let wardrobe = WardrobeView()
        let table = TableGroupView(subTitle: texts.text("about"), width: SettingsWindow.contentWidth)
        table.addRow(secondaryViews: [wardrobe], secondaryViewsAlignment: .centerX)
        table.addNewTable()
        table.addRow(leftText: texts.text("menubar"), rightViews: makeIconChoice())
        table.addRow(leftText: texts.text("holidays"), rightViews: LabelAndControl.makeSwitch("puppyHolidays", extraAction: { _ in wardrobe.refresh() }))
        table.addRow(leftText: texts.text("nights"), rightViews: LabelAndControl.makeSwitch("puppyNights", extraAction: { _ in wardrobe.refresh() }))
        table.addRow(leftText: texts.text("cares"), rightViews: LabelAndControl.makeSwitch("puppyCares"), subText: texts.text("caresAbout"))
        table.addRow(leftText: texts.text("tidies"), rightViews: LabelAndControl.makeSwitch("puppyTidies"), subText: texts.text("tidiesAbout"))
        return table
    }

    /// The same setting as the icons in General.
    private static func makeIconChoice() -> NSSegmentedControl {
        let icons: [MenubarIconPreference] = [.leftPet, .rightPet, .colored]
        let choice = NSSegmentedControl(labels: ["left", "right", "plain"].map { Wardrobe.shared.text($0) }, trackingMode: .selectOne, target: nil, action: nil)
        let showChosen: () -> Void = { [weak choice] in choice?.selectedSegment = icons.firstIndex(of: Preferences.menubarIcon) ?? 2 }
        showChosen()
        iconChanged = showChosen
        choice.onAction = { control in
            Preferences.set("menubarIcon", icons[(control as! NSSegmentedControl).selectedSegment].indexAsString)
            GeneralTab.refreshControlsFromPreferences()
        }
        return choice
    }

    /// General picked another icon.
    private(set) static var iconChanged = {}
}

final class WardrobeView: NSView, NSTextFieldDelegate {
    private static let width = SettingsWindow.contentWidth - TableGroupView.padding * 2
    private static let columns = 6
    /// The full sets come first.
    private static let shelves: [Wardrobe.Slot?] = [nil] + Wardrobe.Slot.allCases
    private static let gridTop = CGFloat(262)
    private static let bigScale = CGFloat(1.1)
    private let puppy = PuppyView(mirrored: false)
    private let nameField = NSTextField()
    private let days = WardrobeView.label(13, .regular)
    private let next = WardrobeView.label(13, .regular)
    private let progress = NSProgressIndicator()
    private let sides = NSSegmentedControl(labels: ["left", "right"].map { Wardrobe.shared.text($0) }, trackingMode: .selectOne, target: nil, action: nil)
    private let pets = NSSegmentedControl(labels: ["🐶  " + Wardrobe.shared.text("dogs"), "🐱  " + Wardrobe.shared.text("cats"), "🦭  " + Wardrobe.shared.text("seals")], trackingMode: .selectOne, target: nil, action: nil)
    private let bare = NSButton(title: Wardrobe.shared.text("bare"), target: nil, action: nil)
    private let show = NSButton(title: "📸  " + Wardrobe.shared.text("show"), target: nil, action: nil)
    /// Shown while the puppy wears something that sits on one side.
    private let turners = [Wardrobe.Slot.toy, .back].map { ($0, NSButton(title: Wardrobe.shared.text("turn" + $0.rawValue), target: nil, action: nil)) }
    private let slots = NSSegmentedControl(labels: WardrobeView.shelves.map { Wardrobe.shared.text($0?.rawValue ?? "set") }, trackingMode: .selectOne, target: nil, action: nil)
    private var cells = [WardrobeCell]()
    private var titles = [NSTextField]()
    private var height: NSLayoutConstraint!
    private var onLeft: Bool { sides.selectedSegment == 0 }

    override var isFlipped: Bool { true }

    convenience init() {
        self.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        height = heightAnchor.constraint(equalToConstant: Self.gridTop)
        NSLayoutConstraint.activate([height, widthAnchor.constraint(equalToConstant: Self.width)])
        SettingsSearchIndex.registerStrings(Wardrobe.shared.items.map { $0.name } + Wardrobe.Slot.allCases.map { Wardrobe.shared.text($0.rawValue) })
        addPreview()
        addControls()
        showSlot()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { refresh() }
    }

    private static func label(_ size: CGFloat, _ weight: NSFont.Weight) -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = weight == .regular ? .secondaryLabelColor : .labelColor
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 2
        return label
    }

    private func addPreview() {
        let size = CGSize(width: PuppyView.canvas.width * Self.bigScale, height: PuppyView.canvas.height * Self.bigScale)
        puppy.setDrawingScale(Self.bigScale)
        puppy.frame = CGRect(x: 20, y: 0, width: size.width, height: size.height)
        addSubview(puppy)
        let x = CGFloat(220), width = Self.width - x - 10
        nameField.frame = CGRect(x: x, y: 14, width: 196, height: 30)
        nameField.font = .systemFont(ofSize: 17, weight: .bold)
        nameField.bezelStyle = .roundedBezel
        nameField.placeholderString = Wardrobe.shared.text("name")
        nameField.usesSingleLineMode = true
        nameField.cell?.isScrollable = true
        nameField.delegate = self
        showName()
        days.frame = CGRect(x: x, y: 52, width: width, height: 18)
        progress.frame = CGRect(x: x + 2, y: 74, width: 300, height: 12)
        next.frame = CGRect(x: x, y: 92, width: width, height: 36)
        progress.isIndeterminate = false
        progress.style = .bar
        [nameField, days, progress, next].forEach { addSubview($0) }
    }

    private func addControls() {
        pets.selectedSegment = Pet.allCases.firstIndex(of: .current)!
        pets.controlSize = .large
        pets.onAction = { [weak self] _ in self?.changePet() }
        zip(0..., [74, 74, 98]).forEach { pets.setWidth($1, forSegment: $0) }
        pets.sizeToFit()
        pets.setFrameOrigin(CGPoint(x: Self.width - pets.frame.width - 12, y: 14))
        addSubview(pets)
        sides.selectedSegment = 0
        sides.onAction = { [weak self] _ in
            self?.showName()
            self?.refresh()
        }
        sides.sizeToFit()
        sides.setFrameOrigin(CGPoint(x: 220, y: 138))
        bare.bezelStyle = .rounded
        bare.onAction = { [weak self] _ in
            guard let self else { return }
            PuppyCloset.takeAllOff(onLeft: onLeft)
            changed()
        }
        bare.sizeToFit()
        bare.setFrameOrigin(CGPoint(x: sides.frame.maxX + 12, y: 138))
        slots.selectedSegment = 0
        slots.onAction = { [weak self] _ in self?.showSlot() }
        let segment = floor((Self.width - 20) / CGFloat(Self.shelves.count))
        Self.shelves.indices.forEach { slots.setWidth(segment, forSegment: $0) }
        slots.sizeToFit()
        slots.setFrameOrigin(CGPoint(x: (Self.width - slots.frame.width) / 2, y: 216))
        show.bezelStyle = .rounded
        show.onAction = { button in
            let popover = NSPopover()
            popover.behavior = .transient
            popover.contentViewController = PetCardView()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
        }
        show.sizeToFit()
        show.setFrameOrigin(CGPoint(x: bare.frame.maxX + 8, y: 138))
        [sides, bare, show, slots].forEach { addSubview($0) }
        for (slot, button) in turners {
            button.bezelStyle = .rounded
            button.onAction = { [weak self] _ in
                guard let self else { return }
                PuppyCloset.turn(slot, onLeft: onLeft)
                changed()
            }
            button.sizeToFit()
            addSubview(button)
        }
    }

    /// The name belongs to one puppy, so whoever is shown next brings its own.
    private func showName() {
        window?.makeFirstResponder(nil)
        nameField.stringValue = PuppyCloset.name(onLeft: onLeft)
    }

    func controlTextDidChange(_ notification: Notification) {
        // cutting it while an input method composes a letter would break the letter
        let isComposing = (nameField.currentEditor() as? NSTextView)?.hasMarkedText() == true
        if !isComposing && nameField.stringValue.count > PuppyCloset.longestName { nameField.stringValue = String(nameField.stringValue.prefix(PuppyCloset.longestName)) }
        PuppyCloset.rename(nameField.stringValue, onLeft: onLeft)
        refresh()
    }

    private func changePet() {
        Preferences.set("pet", Pet.allCases[pets.selectedSegment].rawValue)
        PetIcons.applyToRunningApp()
        Menubar.menubarIconCallback(nil)
        SettingsWindow.shared?.petChanged()
        showName()
        // the puppy's locks come and go with it
        showSlot()
        changed()
    }

    private func showSlot() {
        (cells + titles).forEach { $0.removeFromSuperview() }
        (cells, titles) = ([], [])
        var y = Self.gridTop
        for shelf in Wardrobe.shared.shelves(Self.shelves[slots.selectedSegment]) {
            let title = Self.label(13, .semibold)
            title.stringValue = shelf.title
            title.frame = CGRect(x: 6, y: y, width: Self.width - 12, height: 18)
            addSubview(title)
            titles.append(title)
            y = addCells(shelf.pieces, y + 24) + 12
        }
        height.constant = y - 12
        refresh()
    }

    /// Returns where they end.
    private func addCells(_ pieces: [Wardrobe.Piece], _ top: CGFloat) -> CGFloat {
        let side = floor(Self.width / CGFloat(Self.columns))
        for (index, piece) in pieces.enumerated() {
            let cell = WardrobeCell(piece, CGSize(width: side - 8, height: 118))
            cell.setFrameOrigin(CGPoint(x: CGFloat(index % Self.columns) * side + 4, y: top + CGFloat(index / Self.columns) * 126))
            cell.onAction = { [weak self] _ in
                guard let self else { return }
                PuppyCloset.toggle(piece.items, onLeft: onLeft)
                changed()
            }
            addSubview(cell)
            cells.append(cell)
        }
        return top + CGFloat((pieces.count + Self.columns - 1) / Self.columns) * 126
    }

    private func changed() {
        refresh()
        SettingsWindow.shared?.puppy.dress()
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        puppy.hop(0)
    }

    func refresh() {
        let texts = Wardrobe.shared, outfit = PuppyCloset.outfit(onLeft: onLeft), today = max(1, PuppyCloset.days)
        let specials = texts.specials, open = specials.filter { PuppyCloset.isUnlocked($0.day) }, upcoming = specials.filter { !PuppyCloset.isUnlocked($0.day) }.min { $0.day < $1.day }
        puppy.wear(outfit, turned: PuppyCloset.turned(onLeft: onLeft), name: PuppyCloset.name(onLeft: onLeft))
        var x = sides.frame.minX
        for (slot, button) in turners {
            button.isHidden = !outfit.contains { texts.item($0).map { $0.slot == slot && $0.turns } ?? false }
            guard !button.isHidden else { continue }
            button.setFrameOrigin(CGPoint(x: x, y: 172))
            x += button.frame.width + 8
        }
        puppy.show(.happy, animated: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        days.stringValue = texts.level(today) + " · " + texts.text("days", today, "\(open.count)/\(specials.count)")
        progress.maxValue = Double(specials.count)
        progress.doubleValue = Double(open.count)
        let soon = upcoming.map { texts.text("next", $0.name, $0.day) } ?? texts.text("all")
        let reason = PuppyCloset.holiday(onLeft: onLeft) != nil ? "holidayNow" : PuppyCloset.isInPajamas(onLeft: onLeft) ? "nightNow" : nil
        next.stringValue = [soon, reason.map { texts.text($0) }].compactMap { $0 }.joined(separator: "\n")
        let fur = outfit.first { texts.item($0)?.slot == .fur }
        cells.forEach { $0.refresh(isWorn: $0.piece.items.allSatisfy(outfit.contains), fur: fur) }
        SettingsWindow.shared?.puppy.dress()
        PetIcons.outfitChanged()
    }
}

final class WardrobeCell: NSButton {
    private static let scale = CGFloat(0.6)
    private(set) var piece: Wardrobe.Piece!
    /// Every cell is a picture taken of the same puppy.
    private static let model = PuppyView(mirrored: false)
    private static let pictures = NSCache<NSString, NSImage>()
    private var picture: NSImage?
    private let name = NSTextField(labelWithString: "")
    private var isWorn = false

    convenience init(_ piece: Wardrobe.Piece, _ size: CGSize) {
        self.init(frame: CGRect(origin: .zero, size: size))
        self.piece = piece
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        isEnabled = PuppyCloset.isUnlocked(piece.day)
        name.stringValue = isEnabled ? piece.name : "🔒 " + Wardrobe.shared.text("day", piece.day)
        name.font = .systemFont(ofSize: 11.5, weight: .medium)
        name.textColor = isEnabled ? .labelColor : .secondaryLabelColor
        name.alignment = .center
        name.lineBreakMode = .byTruncatingTail
        name.frame = CGRect(x: 2, y: size.height - 20, width: size.width - 4, height: 16)
        toolTip = isEnabled ? piece.name : piece.name + " · " + Wardrobe.shared.text("day", piece.day)
        setAccessibilityLabel(toolTip)
        addSubview(name)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }

    func refresh(isWorn: Bool, fur: String?) {
        self.isWorn = isWorn
        let ownsFur = piece.items.contains { Wardrobe.shared.item($0)?.slot == .fur }
        picture = Self.picture(piece.items + (ownsFur ? [] : [fur].compactMap { $0 }))
        setAccessibilityValue(isWorn)
        needsDisplay = true
    }

    private static func picture(_ items: [String]) -> NSImage? {
        let key = (Pet.look + " " + items.joined(separator: ",")) as NSString
        if let known = pictures.object(forKey: key) { return known }
        model.wear(items)
        model.show(.happy, animated: false)
        guard let image = model.picture(of: CGRect(origin: .zero, size: PuppyView.canvas), scale: scale * 2) else { return nil }
        let picture = NSImage(cgImage: image, size: CGSize(width: PuppyView.canvas.width * scale, height: PuppyView.canvas.height * scale))
        pictures.setObject(picture, forKey: key)
        return picture
    }

    override func draw(_ dirtyRect: NSRect) {
        defer {
            if let picture {
                let place = CGRect(x: (bounds.width - picture.size.width) / 2, y: bounds.height - 20 - picture.size.height, width: picture.size.width, height: picture.size.height)
                picture.draw(in: place, from: .zero, operation: .sourceOver, fraction: isEnabled ? 1 : 0.35, respectFlipped: true, hints: nil)
            }
        }
        let box = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 12, yRadius: 12)
        (isWorn ? NSColor.controlAccentColor.withAlphaComponent(0.18) : NSColor.labelColor.withAlphaComponent(0.04)).setFill()
        box.fill()
        guard isWorn else { return }
        box.lineWidth = 2.5
        NSColor.controlAccentColor.setStroke()
        box.stroke()
    }
}
