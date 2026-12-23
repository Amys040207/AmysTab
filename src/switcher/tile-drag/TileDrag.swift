import Cocoa

/// Dragging a tile of the switcher to another place. See `TileDragSpecs.md`.
enum TileDrag {
    private(set) static var isOn = false
    /// The windows as they would be without pins, so the default selection stays the window used before this one.
    private(set) static var unpinned = [String]()
    private static let slop = CGFloat(5)
    private static var pins = TilePins()
    private static var pinsBefore = TilePins()
    private static weak var window: Window?
    /// After trading places the pointer may still be over the other tile, when it is wider. It must leave before they trade again.
    private static weak var passed: Window?
    private static var start = NSPoint.zero
    private static var grab = CGSize.zero
    private static var home = 0
    /// Far enough outside the switcher: letting go closes the window.
    private static var isLeaving = false
    private static let margin = CGFloat(16)
    /// A mouse can report 1000 moves a second: one step per frame is all that shows.
    private static let stepInterval = 1.0 / 120
    private static var steppedAt = 0.0
    private static var isStepPending = false

    /// Runs on every sort of the window list.
    static func arrange(_ windows: [Window]) -> [Window] {
        pins.keepOnly(Set(windows.map { $0.id }))
        unpinned = []
        guard !pins.isEmpty, applies else { return windows }
        unpinned = windows.map { $0.id }
        let shown = windows.indices.filter { Windows.shouldDisplay(windows[$0]) }
        var arranged = windows
        zip(shown, pins.order(shown.map { windows[$0] }, ids: ids)).forEach { arranged[$0] = $1 }
        return arranged
    }

    static func press(_ view: TileView) {
        reset()
        guard applies, !GroupBuilder.isOn, let index = tiles().firstIndex(where: { $0 === view.window_ }) else { return }
        window = view.window_
        home = index
        start = pointer()
        grab = CGSize(width: start.x - view.frame.minX, height: start.y - view.frame.minY)
    }

    static func moved() {
        guard window != nil, !isStepPending else { return }
        let wait = steppedAt + stepInterval - ProcessInfo.processInfo.systemUptime
        guard wait > 0 else { return step() }
        isStepPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            isStepPending = false
            step()
        }
    }

    /// One transaction: the new places, the glides that start from the old ones and the lifted tile must reach the screen together.
    private static func step() {
        steppedAt = ProcessInfo.processInfo.systemUptime
        caTransaction { follow() }
    }

    private static func follow() {
        guard let window, let session = SwitcherSession.current else { return }
        let point = pointer()
        if !isOn {
            guard hypot(point.x - start.x, point.y - start.y) > slop else { return }
            isOn = true
            pinsBefore = pins
            session.forceDoNothingOnRelease = true
            TilesView.keepOpenHint.refresh()
            // it leaves from where it is, instead of leaping to make up for the slop
            if let view = view(of: window) { grab = CGSize(width: point.x - view.frame.minX, height: point.y - view.frame.minY) }
            if let index = Windows.list.firstIndex(where: { $0 === window }), index != session.selectedIndex { Windows.updateSelectedAndHoveredWindowIndex(index) }
        }
        isLeaving = !TilesPanel.shared.frame.insetBy(dx: -margin, dy: -margin).contains(NSEvent.mouseLocation) && (!window.isWindowlessApp || window.application.canBeQuit())
        if isLeaving { DropOutTag.show(window) } else { DropOutTag.hide() }
        if passed != nil, windowUnder(point) !== passed { passed = nil }
        if !isLeaving, passed == nil, let under = windowUnder(point, wellInside: true) { trade(window, with: under) }
        lift(window)
    }

    static func end() {
        step()
        caTransaction { drop() }
    }

    private static func drop() {
        let window = window, places = places(), leaves = isLeaving
        reset()
        // back where it was: nothing to remember
        if leaves || tiles().firstIndex(where: { $0 === window }) == home { pins = pinsBefore }
        // what happened to the windows meanwhile was not drawn
        guard Windows.updatesBeforeShowing() else { return App.hideUi() }
        Windows.sort()
        App.refreshUi(true)
        if let window, let view = view(of: window) { raise(view) }
        glide(from: places, dropped: window)
        if leaves, let window { close(window) }
    }

    /// The tile goes once the window is really gone: its app may first ask to save.
    private static func close(_ window: Window) {
        Windows.commitToActionTarget(window, closesOneTab: true)
        window.isWindowlessApp ? window.application.quit() : window.close()
    }

    static func reset() {
        isOn = false
        isLeaving = false
        DropOutTag.hide()
        window = nil
        passed = nil
    }

    private static func trade(_ window: Window, with other: Window) {
        let shown = tiles()
        guard let from = shown.firstIndex(where: { $0 === window }), let to = shown.firstIndex(where: { $0 === other }) else { return }
        let places = places()
        pins.move(shown, from: from, to: to, ids: ids)
        Windows.sort()
        App.refreshUi(true)
        glide(from: places)
        passed = windowUnder(pointer())
    }

    /// The tile follows the pointer, over the others.
    private static func lift(_ window: Window) {
        guard let view = view(of: window) else { return }
        let point = pointer()
        raise(view)
        view.frame.origin = CGPoint(x: point.x - grab.width, y: point.y - grab.height)
        TilesView.thumbnailUnderLayer.updateHighlight(focusedView: view, hoveredView: nil)
    }

    private static func view(of window: Window) -> TileView? {
        TilesView.recycledViews.first { $0.window_ === window && $0.superview != nil }
    }

    private static func raise(_ view: TileView) {
        guard let siblings = view.superview?.subviews, siblings.dropLast().last !== view else { return }
        view.superview!.addSubview(view, positioned: .below, relativeTo: TilesView.thumbnailOverView)
    }

    // MARK: - Gliding

    /// Where each tile is seen on screen, even halfway through a glide. Views are recycled between windows and the panel can move, so neither can be relied on.
    private static func places() -> [String: NSPoint] {
        var places = [String: NSPoint]()
        for (window, view) in shownViews() {
            var origin = view.frame.origin
            if let layer = view.layer, layer.animation(forKey: glideKey) != nil, let seen = layer.presentation() {
                origin.x += seen.position.x - layer.position.x
                origin.y += seen.position.y - layer.position.y
            }
            places[window.id] = TilesPanel.shared.convertPoint(toScreen: TilesView.scrollView.documentView!.convert(origin, to: nil))
        }
        return places
    }

    /// Lets the tiles slide from where they were seen to where they now are.
    private static func glide(from places: [String: NSPoint], dropped: Window? = nil) {
        let isStill = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        for (tileWindow, view) in shownViews() {
            view.layer?.removeAnimation(forKey: glideKey)
            guard !isStill, tileWindow !== window, let place = places[tileWindow.id] else { continue }
            let from = TilesView.scrollView.documentView!.convert(TilesPanel.shared.convertPoint(fromScreen: place), from: nil)
            let shift = CGPoint(x: from.x - view.frame.minX, y: from.y - view.frame.minY)
            guard hypot(shift.x, shift.y) > 0.5 else { continue }
            let animation = CABasicAnimation(keyPath: "position")
            animation.isAdditive = true
            animation.fromValue = NSValue(point: shift)
            animation.toValue = NSValue(point: .zero)
            animation.duration = 0.24
            animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.85, 0.3, 1)
            view.layer?.add(animation, forKey: glideKey)
            if tileWindow === dropped { TilesView.thumbnailUnderLayer.focusedLayer.add(animation, forKey: glideKey) }
        }
    }

    private static let glideKey = "glide"

    private static func shownViews() -> [(Window, TileView)] {
        TilesView.recycledViews.compactMap { view in view.superview == nil ? nil : view.window_.map { ($0, view) } }
    }

    /// Searching ranks by match, and a shortcut limited to some apps shows other windows, so places mean nothing there.
    private static var applies: Bool {
        guard let session = SwitcherSession.current else { return false }
        return Search.normalizedQuery(session.searchQuery).isEmpty && Preferences.appsToShow[session.shortcutIndex] == .all
    }

    private static func tiles() -> [Window] { Windows.list.filter(Windows.shouldDisplay) }

    private static func ids(_ window: Window) -> [String] {
        [window.id] + window.splitMembers.compactMap { $0.window?.id }
    }

    /// `wellInside` leaves out the edges, so a hand resting between two tiles doesn't make them trade back and forth.
    private static func windowUnder(_ point: NSPoint, wellInside: Bool = false) -> Window? {
        TilesView.recycledViews.first {
            guard let other = $0.window_, other !== window, $0.superview != nil else { return false }
            let edge = wellInside ? CGSize(width: $0.frame.width * 0.2, height: $0.frame.height * 0.15) : .zero
            return $0.frame.insetBy(dx: edge.width, dy: edge.height).contains(point)
        }?.window_
    }

    private static func pointer() -> NSPoint {
        TilesView.scrollView.documentView!.convert(TilesPanel.shared.mouseLocationOutsideOfEventStream, from: nil)
    }
}
