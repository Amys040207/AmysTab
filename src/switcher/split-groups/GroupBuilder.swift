import Cocoa

/// The Group button: pick a layout, then the windows. With the last one they take their places on screen. See `SplitGroupSpecs.md`.
enum GroupBuilder {
    private(set) static var isOn = false
    private(set) static var layout = SplitLayout.halves
    private static var picked = [WeakWindow]()
    private static var pickedWindows: [Window] { picked.compactMap { $0.window } }
    static var pickedCount: Int { pickedWindows.count }

    static func start() {
        guard let session = SwitcherSession.current, !isOn else { return }
        if TilesView.isSearchModeOn { TilesView.disableSearchMode() }
        isOn = true
        picked = []
        // letting the keys go must not close the switcher while the user is picking
        session.forceDoNothingOnRelease = true
        App.refreshUi(true)
    }

    static func cancel() {
        guard isOn else { return }
        reset()
        App.refreshUi(true)
    }

    static func reset() {
        isOn = false
        picked = []
    }

    static func choose(_ layout: SplitLayout) {
        self.layout = layout
        picked = Array(pickedWindows.prefix(layout.cells.count)).map(WeakWindow.init)
        advance()
    }

    /// Picks a window, or puts it back.
    static func pick(_ window: Window) {
        guard canPick(window) else { NSSound.beep(); return }
        var windows = pickedWindows
        if let index = windows.firstIndex(where: { $0 === window }) { windows.remove(at: index) } else { windows.append(window) }
        picked = windows.map(WeakWindow.init)
        advance()
    }

    private static func advance() {
        if pickedWindows.count >= layout.cells.count { arrange() } else { decorate() }
    }

    /// Accessibility can move windows around, but not to another Space.
    private static func canPick(_ window: Window) -> Bool {
        !window.isWindowlessApp && window.axUiElement != nil && window.cgWindowId != nil
            && window.application.pid != ProcessInfo.processInfo.processIdentifier
            && (window.isMinimized || window.isHidden || window.spaceIds.contains { Spaces.visibleSpaces.contains($0) })
    }

    /// Numbers the picked tiles and fades those that can't be picked. Runs on every layout, as tiles are recycled.
    static func decorate() {
        let windows = isOn ? pickedWindows : []
        for (index, view) in TilesView.recycledViews.enumerated() where view.frame != .zero && index < Windows.list.count {
            let window = Windows.list[index]
            view.updatePick(windows.firstIndex { $0 === window }.map { $0 + 1 }, isFaded: isOn && !canPick(window))
        }
        TilesView.searchPill?.updateBuilder()
    }

    private static func arrange() {
        let windows = pickedWindows
        let frames = layout.frames(in: SplitGroups.usableArea(TilesPanel.shared.screen ?? NSScreen.preferred))
        let elements = windows.map { $0.axUiElement! }
        let wasFullscreen = windows.map { $0.isFullscreen }, wasMinimized = windows.map { $0.isMinimized }
        let hiddenApps = windows.filter { $0.isHidden }.map { $0.application.runningApplication }
        App.hideUi()
        hiddenApps.forEach { $0.unhide() }
        SplitGroups.pin(windows, frames)
        let queue = BackgroundWork.accessibilityCommandsQueue!
        queue.addOperation {
            for (index, element) in elements.enumerated() {
                if wasFullscreen[index] { try? element.setAttribute(kAXFullscreenAttribute, false) }
                if wasMinimized[index] { try? element.setAttribute(kAXMinimizedAttribute, false) }
            }
            // a window ignores its new place while macOS still animates it
            let wait = wasFullscreen.contains(true) ? 1.1 : wasMinimized.contains(true) || !hiddenApps.isEmpty ? 0.4 : 0
            queue.addOperationAfter(deadline: .now() + wait) {
                zip(elements, frames).forEach { $0.place($1) }
                DispatchQueue.main.async { windows[0].focus(alongside: Array(windows.dropFirst())) }
            }
        }
    }
}

private extension AXUIElement {
    /// The size goes first so the window fits its new place, and again since the old place may have limited it.
    func place(_ frame: CGRect) {
        var origin = frame.origin, size = frame.size
        guard let position = AXValueCreate(.cgPoint, &origin), let extent = AXValueCreate(.cgSize, &size) else { return }
        try? setAttribute(kAXSizeAttribute, extent)
        try? setAttribute(kAXPositionAttribute, position)
        try? setAttribute(kAXSizeAttribute, extent)
    }
}
