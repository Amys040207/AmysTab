import Cocoa

/// The right pet tells something while the switcher is closed: a reminder stays until it is answered, news leaves by itself.
final class PetNote: NSPanel {
    typealias Answer = (title: String, action: () -> Void)
    private static var shared: PetNote?
    private static let shortTime: TimeInterval = 2.4
    private static let pet = CGSize(width: 84, height: 100)
    private static let pad = CGFloat(14)
    private static let textWidth = CGFloat(250)
    private var actions = [() -> Void]()
    override var canBecomeKey: Bool { false }

    static func show(_ text: String, mood: PuppyMood = .love, _ answers: [Answer] = []) {
        shared?.orderOut(nil)
        let note = PetNote(text, mood, answers)
        shared = note
        note.appear()
        guard answers.isEmpty else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + shortTime) { if shared === note { note.leave() } }
    }

    private init(_ text: String, _ mood: PuppyMood, _ answers: [Answer]) {
        super.init(contentRect: .zero, styleMask: .nonactivatingPanel, backing: .buffered, defer: false)
        applyFloatingPanelChrome()
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        actions = answers.map { $0.action }
        fill(text, mood, answers)
    }

    private func fill(_ text: String, _ mood: PuppyMood, _ answers: [Answer]) {
        let label = NSTextField(wrappingLabelWithString: text), pad = Self.pad
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.isSelectable = false
        label.preferredMaxLayoutWidth = Self.textWidth
        let words = label.sizeThatFits(NSSize(width: Self.textWidth, height: 400)), row = answers.isEmpty ? CGFloat(0) : 38
        let size = NSSize(width: Self.pet.width + Self.textWidth + pad * 3, height: max(Self.pet.height, words.height + row + pad) + pad)
        let back = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        back.material = .popover
        back.state = .active
        back.wantsLayer = true
        back.layer!.cornerRadius = 20
        back.layer!.masksToBounds = true
        let picture = NSImageView(frame: NSRect(origin: NSPoint(x: pad, y: pad / 2), size: Self.pet))
        picture.image = Self.portrait(mood)
        let top = size.height / 2 + (words.height + row) / 2
        label.frame = NSRect(x: Self.pet.width + pad * 2, y: top - words.height, width: Self.textWidth, height: words.height)
        [picture, label].forEach(back.addSubview)
        var x = Self.pet.width + pad * 2
        for (index, answer) in answers.enumerated() {
            let button = NSButton(title: answer.title, target: self, action: #selector(answered(_:)))
            button.bezelStyle = .rounded
            button.tag = index
            button.sizeToFit()
            button.frame.origin = NSPoint(x: x - 4, y: top - words.height - row)
            x = button.frame.maxX + 6
            back.addSubview(button)
        }
        contentView = back
        setContentSize(size)
        setAccessibilityLabel(text)
    }

    private static func portrait(_ mood: PuppyMood) -> NSImage? {
        let puppy = PuppyView(mirrored: false)
        puppy.wear(PuppyCloset.outfit(onLeft: false), turned: PuppyCloset.turned(onLeft: false), name: "")
        puppy.show(mood, animated: false)
        return puppy.picture(of: CGRect(origin: .zero, size: PuppyView.canvas), scale: pet.width * 2 / PuppyView.canvas.width, hasShadow: false).map { NSImage(cgImage: $0, size: pet) }
    }

    @objc private func answered(_ button: NSButton) {
        leave()
        actions[button.tag]()
    }

    private func appear() {
        let room = NSScreen.preferred.visibleFrame, seat = NSPoint(x: room.midX - frame.width / 2, y: room.maxY - frame.height - 12)
        alphaValue = 0
        setFrameOrigin(NSPoint(x: seat.x, y: seat.y + 24))
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.25
            animator().alphaValue = 1
            animator().setFrameOrigin(seat)
        }
    }

    private func leave() {
        NSAnimationContext.runAnimationGroup({
            $0.duration = 0.2
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
            if PetNote.shared === self { PetNote.shared = nil }
        })
    }
}
