import Cocoa

/// Dragging a tile of the switcher to another place. See `TileDragSpecs.md`.
enum TileDrag {
    private(set) static var isOn = false
    /// The windows as they would be without pins, so the default selection stays the window used before this one.
    private(set) static var unpinned = [String]()
    private static let slop = CGFloat(8)
    private static var pins = TilePins()
    private static var pinsBefore = TilePins()
    private static weak var window: Window?
    /// After trading places the pointer may still be over the other tile, when it is wider. It must leave before they trade again.
    private static weak var passed: Window?
    private static var start = NSPoint.zero
    private static var grab = CGSize.zero
    private static var home = 0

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
        guard let window, let session = SwitcherSession.current else { return }
        let point = pointer()
        if !isOn {
            guard hypot(point.x - start.x, point.y - start.y) > slop else { return }
            isOn = true
            pinsBefore = pins
            session.forceDoNothingOnRelease = true
            TilesView.keepOpenHint.refresh()
            if let index = Windows.list.firstIndex(where: { $0 === window }) { Windows.updateSelectedAndHoveredWindowIndex(index) }
        }
        let under = windowUnder(point)
        if under == nil || under !== passed { passed = nil }
        if let under, passed == nil { trade(window, with: under) }
        lift(window)
    }

    static func end() {
        let window = window
        reset()
        // back where it was: nothing to remember
        if tiles().firstIndex(where: { $0 === window }) == home { pins = pinsBefore }
        Windows.sort()
        App.refreshUi(true)
    }

    static func reset() {
        isOn = false
        window = nil
        passed = nil
    }

    private static func trade(_ window: Window, with other: Window) {
        let shown = tiles()
        guard let from = shown.firstIndex(where: { $0 === window }), let to = shown.firstIndex(where: { $0 === other }) else { return }
        pins.move(shown, from: from, to: to, ids: ids)
        Windows.sort()
        App.refreshUi(true)
        passed = windowUnder(pointer())
    }

    /// The tile follows the pointer, over the others.
    private static func lift(_ window: Window) {
        guard let index = Windows.list.firstIndex(where: { $0 === window }), index < TilesView.recycledViews.count else { return }
        let view = TilesView.recycledViews[index], point = pointer()
        view.superview?.addSubview(view, positioned: .below, relativeTo: TilesView.thumbnailOverView)
        view.frame.origin = CGPoint(x: point.x - grab.width, y: point.y - grab.height)
        TilesView.highlight(index)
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

    private static func windowUnder(_ point: NSPoint) -> Window? {
        TilesView.recycledViews.first { $0.window_ != nil && $0.window_ !== window && $0.frame.contains(point) }?.window_
    }

    private static func pointer() -> NSPoint {
        TilesView.scrollView.documentView!.convert(TilesPanel.shared.mouseLocationOutsideOfEventStream, from: nil)
    }
}
