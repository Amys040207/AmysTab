import Cocoa

/// Shows windows laid out side by side as one tile, and brings them back together. See `SplitGroupSpecs.md`.
enum SplitGroups {
    private static var remembered = [[CGWindowID]]()
    private static var pins = SplitPins()

    /// Runs on every render, after the windows to show are known.
    static func refresh(_ windows: [Window], appsToShow: AppsToShowPreference) {
        windows.forEach { $0.splitMembers = []; $0.splitLeader = nil }
        guard appsToShow == .all, !Preferences.showsOneWindowPerApp() else { return }
        let candidates = windows.filter(canBeSplit)
        guard candidates.count > 1 else { return }
        let depths = depthsOnScreen()
        let ordered = candidates.sorted {
            (depths[$0.cgWindowId!] ?? .max, $0.lastFocusOrder) < (depths[$1.cgWindowId!] ?? .max, $1.lastFocusOrder)
        }
        let tiles = ordered.map {
            SplitTile(id: $0.cgWindowId!, frame: $0.frame!, spaces: $0.spaceIds, isOnVisibleSpace: depths[$0.cgWindowId!] != nil)
        }
        remembered = SplitGroupResolver.groups(tiles, areas: NSScreen.screens.map(usableArea), remembered: remembered,
            pinned: pins.current(tiles, now: ProcessInfo.processInfo.systemUptime))
        for ids in remembered {
            let members = ordered.filter { ids.contains($0.cgWindowId!) }
            guard let leader = members.min(by: { $0.lastFocusOrder < $1.lastFocusOrder }) else { continue }
            leader.splitMembers = members.sorted { ($0.frame!.minX, $0.frame!.minY) < ($1.frame!.minX, $1.frame!.minY) }.map(WeakWindow.init)
            members.forEach { if $0 !== leader { $0.splitLeader = leader } }
        }
    }

    static func pin(_ windows: [Window], _ frames: [CGRect]) {
        pins.add(Dictionary(zip(windows.compactMap { $0.cgWindowId }, frames)) { $1 }, now: ProcessInfo.processInfo.systemUptime)
    }

    /// While the user searches or makes a group, every window has its own tile, so any of them can be found and picked.
    static var areShown: Bool { !GroupBuilder.isOn && Search.normalizedQuery(SwitcherSession.current?.searchQuery ?? "").isEmpty }

    /// The windows the tile of `window` stands for, left to right. Empty for an ordinary tile.
    static func members(_ window: Window) -> [Window] {
        guard areShown, !window.splitMembers.isEmpty else { return [] }
        let members = window.splitMembers.compactMap { $0.window }
        return members.count > 1 ? members : []
    }

    static func area(_ members: [Window]) -> CGRect {
        members.compactMap { $0.frame }.reduce(CGRect.null) { $0.union($1) }
    }

    static func pieces(_ members: [Window], sharp: Bool) -> [LightImageLayer.Piece] {
        let mixesApps = Set(members.map { $0.application.pid }).count > 1
        return members.compactMap { member in
            guard let id = member.cgWindowId, let frame = member.frame else { return nil }
            let frameContents = sharp ? SwitcherSession.current?.previewFrame(id)?.contents : nil
            let icon = member.icon.map { CALayerContents.cgImage($0) }
            return LightImageLayer.Piece(id: id, frame: frame, contents: frameContents ?? member.thumbnail,
                icon: mixesApps && !sharp || member.thumbnail == nil ? icon : nil)
        }
    }

    private static func canBeSplit(_ window: Window) -> Bool {
        guard window.shouldShowTheUser, let id = window.cgWindowId, id != CGWindowID(bitPattern: -1), let frame = window.frame else { return false }
        return !window.isWindowlessApp && !window.isMinimized && !window.isHidden && frame.width > 0 && frame.height > 0
            && window.application.pid != ProcessInfo.processInfo.processIdentifier
    }

    private static func depthsOnScreen() -> [CGWindowID: Int] {
        var depths = [CGWindowID: Int]()
        for (depth, window) in CGWindow.windows(.optionOnScreenOnly).enumerated() {
            if let id = window.id() { depths[id] = depth }
        }
        return depths
    }

    /// Top-left origin, like window frames.
    static func usableArea(_ screen: NSScreen) -> CGRect {
        var area = screen.visibleFrame
        area.origin.y = NSScreen.screens[0].frame.maxY - area.maxY
        return area
    }
}

struct WeakWindow {
    weak var window: Window?
}
