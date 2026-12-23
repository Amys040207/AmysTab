import Cocoa

/// Shows the puppy next to the switcher and feeds it what the user does. See `PuppySpecs.md`.
enum PuppyCompanion {
    private static var pack = [PuppyPanel]()
    private static var isOut: Bool { pack.contains { $0.isVisible } }
    private static var restingMood = PuppyMood.happy
    private static var lastIndex: Int?
    private static var moves = [TimeInterval]()
    private static var nextMood: DispatchWorkItem?
    private static var previousWindowCount: Int?
    private static var lastSummonAt: TimeInterval?
    private static var animated: Bool { !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Deferred: creating and ordering a window can stall, and the switcher must be on screen first.
    static func switcherShown() {
        guard Preferences.puppyShown else { return }
        DispatchQueue.main.async {
            guard let session = SwitcherSession.current, TilesPanel.shared.isVisible else { return }
            greet(session)
        }
    }

    private static func greet(_ session: SwitcherSession) {
        let now = ProcessInfo.processInfo.systemUptime
        let windowCount = Windows.list.filter { Windows.shouldDisplay($0) }.count
        restingMood = PuppyMoodResolver.onSummon(windowCount: windowCount, previousWindowCount: previousWindowCount,
            sinceLastSummon: lastSummonAt.map { now - $0 }, hour: Calendar.current.component(.hour, from: Date()))
        previousWindowCount = windowCount
        lastSummonAt = now
        lastIndex = session.selectedIndex
        moves.removeAll()
        if pack.isEmpty { pack = [PuppyPanel(onLeft: false), PuppyPanel(onLeft: true)] }
        pack.forEach { $0.puppy.show(restingMood, animated: animated) }
        sit()
        pack.forEach { $0.orderFront(nil) }
        schedule(.sleeping, after: PuppyMoodResolver.fallAsleepDelay)
    }

    static func switcherMoved() {
        guard isOut, SwitcherSession.isActive else { return }
        sit()
    }

    private static func sit() {
        let switcher = TilesPanel.shared.frame
        let screenTop = (TilesPanel.shared.screen ?? NSScreen.preferred).frame.maxY
        let layout = PuppyLayout.fit(switcher: switcher, screenTop: screenTop, cornerRadius: Appearance.windowCornerRadius)
        pack.forEach { $0.sit(layout) }
    }

    static func selectionChanged(to index: Int) {
        guard isOut, SwitcherSession.isActive, let previous = lastIndex, previous != index else { return }
        lastIndex = index
        let now = ProcessInfo.processInfo.systemUptime
        moves = PuppyMoodResolver.recentMoves(moves + [now], now: now)
        let mood = PuppyMoodResolver.onMove(moves, now: now)
        pack.forEach {
            $0.puppy.show(mood, animated: animated)
            if animated && mood == .playful { $0.puppy.hop(index > previous ? 1 : -1) }
        }
        schedule(restingMood, after: PuppyMoodResolver.playDuration)
    }

    private static func schedule(_ mood: PuppyMood, after delay: TimeInterval) {
        nextMood?.cancel()
        let work = DispatchWorkItem {
            guard SwitcherSession.isActive else { return }
            pack.forEach { $0.puppy.show(mood, animated: animated) }
            if mood != .sleeping { schedule(.sleeping, after: PuppyMoodResolver.fallAsleepDelay) }
        }
        nextMood = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// The puppies leave the screen in the same frame as the switcher; ordering their windows out can wait.
    static func switcherHidden() {
        nextMood?.cancel()
        nextMood = nil
        lastIndex = nil
        guard isOut else { return }
        pack.forEach { $0.alphaValue = 0 }
        DispatchQueue.main.async {
            guard !SwitcherSession.isActive else { return }
            pack.forEach { $0.orderOut(nil); $0.puppy.reset() }
        }
    }
}

class PuppyPanel: NSPanel {
    private(set) var puppy: PuppyView!
    private var onLeft = false
    override var canBecomeKey: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    convenience init(onLeft: Bool) {
        self.init(contentRect: CGRect(origin: .zero, size: PuppyView.canvas), styleMask: .nonactivatingPanel, backing: .buffered, defer: false)
        self.onLeft = onLeft
        puppy = PuppyView(mirrored: onLeft)
        applyFloatingPanelChrome()
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = true
        level = .popUpMenu
        contentView = puppy
        setAccessibilityElement(false)
    }

    func sit(_ layout: PuppyLayout) {
        if frame.size != layout.right.size { puppy.setDrawingScale(layout.scale) }
        setFrame(onLeft ? layout.left ?? layout.right : layout.right, display: false)
        alphaValue = onLeft && layout.left == nil ? 0 : 1
    }
}
