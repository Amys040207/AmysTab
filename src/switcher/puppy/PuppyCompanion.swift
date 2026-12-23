import Cocoa
import IOKit.ps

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
    private static var picker: CGRect?
    private static var idle = IdleWindows()
    private static var news: Wardrobe.Item?
    private static var rest = RestClock(now: Date())
    private static var batteryWatch = BatteryWatch()
    private static var batteryNews: (news: BatteryWatch.News, percent: Int)?
    private static var isWatchingBreaks = false
    private static var talk: DispatchWorkItem?
    private static let talkDelay: TimeInterval = 0.7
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
        let battery = Preferences.puppyCares ? Self.battery : nil
        if let news = batteryWatch.note(battery) { batteryNews = (news, battery!.percent) }
        restingMood = PuppyMoodResolver.onSummon(windowCount: windowCount, previousWindowCount: previousWindowCount,
            sinceLastSummon: lastSummonAt.map { now - $0 }, hour: Calendar.current.component(.hour, from: Date()), isBatteryLow: BatteryWatch.isWeak(battery))
        previousWindowCount = windowCount
        lastSummonAt = now
        lastIndex = session.selectedIndex
        moves.removeAll()
        if pack.isEmpty { pack = [PuppyPanel(onLeft: false), PuppyPanel(onLeft: true)] }
        if let item = PuppyCloset.countToday().last { news = item }
        dress()
        pack.forEach { $0.puppy.show(restingMood, animated: animated) }
        sit()
        pack.forEach { $0.orderFront(nil) }
        if animated && restingMood == .happy { pack.forEach { $0.puppy.hop(0) } }
        scheduleSleep()
        idle.note(windowsInUse(), now: Date())
        // someone who only passes through is left alone
        let work = DispatchWorkItem { speakUp() }
        talk = work
        DispatchQueue.main.asyncAfter(deadline: .now() + talkDelay, execute: work)
    }

    private static func dress() {
        zip(pack, [false, true]).forEach { $0.puppy.wear(PuppyCloset.outfit(onLeft: $1), turned: PuppyCloset.turned(onLeft: $1), name: PuppyCloset.name(onLeft: $1)) }
        PetIcons.outfitChanged()
    }

    // MARK: - Speech bubble

    private static func windowsInUse() -> [(id: CGWindowID, mark: TimeInterval)] {
        Windows.list.compactMap { window in window.cgWindowId.map { ($0, window.focusedAt) } }
    }

    private static func speakUp() {
        guard isOut, SwitcherSession.isActive, !TileDrag.isOn else { return }
        if let (news, percent) = batteryNews { return tellBattery(news, percent) }
        if let item = news { return tellNews(item) }
        if Preferences.puppyCares, rest.shouldAsk(now: Date()) { return suggestBreak() }
        guard Preferences.puppyTidies else { return }
        let shown = Windows.list.filter { Windows.shouldDisplay($0) && $0.canBeClosed() }.compactMap { $0.cgWindowId }
        guard let id = idle.pick(shown, now: Date()), let window = Windows.list.first(where: { $0.cgWindowId == id }) else { return }
        askToClose(window, id)
    }

    /// Starts with the app: the hours before the first switch count too.
    static func watchBreaks() {
        guard !isWatchingBreaks else { return }
        isWatchingBreaks = true
        let screens = NSWorkspace.shared.notificationCenter, locks = DistributedNotificationCenter.default()
        for (center, name) in [(screens, NSWorkspace.screensDidSleepNotification), (locks, Notification.Name("com.apple.screenIsLocked"))] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in rest.left(now: Date()) }
        }
        for (center, name) in [(screens, NSWorkspace.screensDidWakeNotification), (locks, Notification.Name("com.apple.screenIsUnlocked"))] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in rest.cameBack(now: Date()) }
        }
    }

    private static var battery: Battery? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        guard let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        let facts = sources.compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
        guard let own = facts.first(where: { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }), let level = own[kIOPSCurrentCapacityKey] as? Int, let full = own[kIOPSMaxCapacityKey] as? Int, full > 0 else { return nil }
        return Battery(percent: level * 100 / full, isCharging: own[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
    }

    private static func tellBattery(_ news: BatteryWatch.News, _ percent: Int) {
        batteryNews = nil
        guard news == .low else { return thank("charged") }
        say(.weak, Wardrobe.shared.text("batteryLow", percent), [(Wardrobe.shared.text("okay"), { PuppyBubble.hide() })])
    }

    private static func suggestBreak() {
        say(.curious, Wardrobe.shared.text(["restWater", "restEyes", "restStretch"].randomElement()!), [
            (Wardrobe.shared.text("restNow"), { thank("restThanks") }),
            (Wardrobe.shared.text("restLater"), {
                rest.askLater(now: Date())
                PuppyBubble.hide()
            }),
        ])
    }

    private static func thank(_ text: String) {
        say(.love, Wardrobe.shared.text(text), [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { PuppyBubble.hideThanks() }
    }

    private static func tellNews(_ item: Wardrobe.Item) {
        news = nil
        say(.love, Wardrobe.shared.text("news", item.name), [
            (Wardrobe.shared.text("try"), {
                PuppyCloset.wear(item.id, onLeft: false)
                dress()
                PuppyBubble.hide()
                sit()
                cheer(.excited)
            }),
            (Wardrobe.shared.text("later"), { PuppyBubble.hide() }),
        ])
    }

    private static func askToClose(_ window: Window, _ id: CGWindowID) {
        let title: String = window.title
        say(.curious, Wardrobe.shared.text("ask", title.count > 40 ? title.prefix(39) + "…" : title), [
            (Wardrobe.shared.text("close"), { [weak window] in
                window?.close()
                thank("thanks")
            }),
            (Wardrobe.shared.text("keep"), {
                idle.keep(id)
                PuppyBubble.hide()
            }),
        ])
    }

    private static func say(_ mood: PuppyMood, _ text: String, _ answers: [PuppyBubble.Answer]) {
        PuppyBubble.say(text, answers)
        cheer(mood)
        sit()
    }

    static func switcherMoved() {
        guard isOut, SwitcherSession.isActive else { return }
        sit()
    }

    /// A puppy that the split picker would cover jumps out of its way.
    static func pickerMoved(_ frame: CGRect?) {
        guard picker != frame else { return }
        picker = frame
        switcherMoved()
    }

    private static func sit() {
        let switcher = TilesPanel.shared.frame
        let screen = TilesPanel.shared.screen ?? NSScreen.preferred, screenTop = screen.frame.maxY
        // the Dock may be on a side
        let room = CGRect(x: screen.visibleFrame.minX, y: screen.frame.minY, width: screen.visibleFrame.width, height: screen.frame.height)
        let headroom = pack.map { $0.puppy.headroom }.max() ?? PuppyLayout.bodyHeight
        let home = PuppyLayout.fit(switcher: switcher, screen: room, cornerRadius: Appearance.windowCornerRadius, headroom: headroom)
        let layout = picker.map { home.avoiding($0, switcher: switcher, screenTop: screenTop) } ?? home
        pack.forEach { $0.sit(layout, animated: animated) }
        PuppyBubble.sit(picker == nil ? layout : nil, headroom: pack.first?.puppy.headroom ?? 0, screen: room, appearance: TilesPanel.shared.effectiveAppearance)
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

    /// The switcher heard the click that keeps it open.
    static func cheer(_ mood: PuppyMood = .playful) {
        guard isOut else { return }
        pack.forEach {
            $0.puppy.show(mood, animated: animated)
            if animated { $0.puppy.hop(0) }
        }
        schedule(restingMood, after: PuppyMoodResolver.playDuration)
    }

    /// Out of power is worse than tired.
    private static func scheduleSleep() {
        if restingMood != .weak { schedule(.sleeping, after: PuppyMoodResolver.fallAsleepDelay) }
    }

    private static func schedule(_ mood: PuppyMood, after delay: TimeInterval) {
        nextMood?.cancel()
        let work = DispatchWorkItem {
            guard SwitcherSession.isActive else { return }
            pack.forEach { $0.puppy.show(mood, animated: animated) }
            if mood != .sleeping { scheduleSleep() }
        }
        nextMood = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// The puppies leave the screen in the same frame as the switcher; ordering their windows out can wait.
    static func switcherHidden() {
        nextMood?.cancel()
        nextMood = nil
        talk?.cancel()
        talk = nil
        PuppyBubble.hide()
        lastIndex = nil
        picker = nil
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
    private var seat = CGRect.zero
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

    func sit(_ layout: PuppyLayout, animated: Bool) {
        let resizes = frame.size != layout.right.size
        if resizes { puppy.setDrawingScale(layout.scale) }
        let next = onLeft ? layout.left ?? layout.right : layout.right
        let isJump = animated && isVisible && alphaValue == 1 && seat != next
        if isJump {
            if resizes { setFrame(CGRect(origin: frame.origin, size: next.size), display: false) }
            jump(to: next)
        } else if seat != next || frame != next && !isVisible { setFrame(next, display: false) }
        seat = next
        alphaValue = onLeft && layout.left == nil ? 0 : 1
    }

    private func jump(to next: CGRect) {
        puppy.hop(next.minX > frame.minX ? 1 : -1)
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.28
            animator().setFrame(next, display: false)
        }
    }
}
