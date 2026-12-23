import Cocoa
import Carbon.HIToolbox.Events

/// The second group of the search: apps, folders and files of this Mac, next to the open windows. See `FileSearchSpecs.md`.
enum FileResults {
    static let view = FileResultsView()
    static let windowsHeader = SearchGroupHeader()
    private(set) static var items = [FoundItem]()
    private static var files = [FoundItem]()
    private(set) static var kind: FoundKind?
    private(set) static var state = SearchGroupsState(filesFirst: false)
    private static var pressed: FileResultsView.Target?
    /// Whether `files` are for what is typed now
    private static var isAnswered = false
    /// The answer that waits for a second Return
    private(set) static var asked: QuickAnswer?

    static var isShown: Bool { TilesView.isSearchEditing && !GroupBuilder.isOn && !Search.normalizedQuery(query).isEmpty }
    /// Whether Return opens a file: the tiles then show no selection
    static var ownsSelection: Bool { isShown && state.isInFiles }
    private static var query: String { SwitcherSession.current?.searchQuery ?? "" }

    static func queryChanged() {
        if Search.normalizedQuery(query).isEmpty { files = []; kind = nil }
        isAnswered = false
        asked = nil
        state.filesFirst = Preferences.searchFilesFirst
        state.hasWindows = Windows.list.contains { Windows.shouldDisplay($0) }
        mixAnswers()
        state.fileCount = items.count
        state.queryChanged()
        view.scrollToTop()
        search()
    }

    /// An answer needs no files, so it is there at once.
    private static func mixAnswers() {
        let (first, later) = isShown && kind == nil ? QuickActions.find(query) : ([], [])
        items = FileSearchResolver.merged(files, first: first, later: later)
        // alone it would take Return away from the windows
        guard isShown, kind == nil, isAnswered, first.isEmpty, !items.isEmpty || !state.hasWindows, let search = QuickActions.answers.webSearch(query) else { return }
        items.append(FoundItem(search))
    }

    static func answersChanged() {
        guard isShown else { return }
        mixAnswers()
        state.fileCount = items.count
        state.settle()
        refresh()
    }

    private static func search() {
        guard isShown else { return FileSearch.cancel() }
        ask(query, otherwise: QuickActions.answers.withoutVerb(query))
    }

    private static func ask(_ words: String, otherwise less: String?) {
        FileSearch.ask(words, kind, isDeep: Preferences.searchDeep) { found in
            if found.isEmpty, let less { return ask(less, otherwise: nil) }
            files = found
            isAnswered = true
            answersChanged()
        }
    }

    static func reset() {
        FileSearch.cancel()
        (items, files) = ([], [])
        kind = nil
        pressed = nil
        asked = nil
        isAnswered = false
        state = SearchGroupsState(filesFirst: Preferences.searchFilesFirst)
        view.clear()
    }

    /// The mouse chose a window: Return is for that one again.
    static func windowChosen() {
        guard ownsSelection else { return }
        state.choose(file: nil)
        view.needsDisplay = true
    }

    private static func refresh() {
        view.reveal(state.selected)
        view.needsDisplay = true
        TilesView.highlight(SwitcherSession.current?.selectedIndex ?? 0)
        WindowThumbnails.previewSelectedIfNeeded()
    }

    private static func choose(_ newKind: FoundKind?) {
        guard kind != newKind else { return }
        kind = newKind
        state.choose(file: 0)
        view.scrollToTop()
        view.needsDisplay = true
        search()
    }

    /// New files or texts are known: they may hold what is being looked for.
    static func foundMore() {
        guard isShown else { return }
        view.needsDisplay = true
        search()
    }

    private static func toggleDeep() {
        Preferences.set("searchDeep", String(!Preferences.searchDeep))
        FileSearch.queue.async { FileWalk.expire() }
        FileSearch.prepare()
        view.scrollToTop()
        view.needsDisplay = true
        search()
    }

    private static func putFirst(files: Bool) {
        Preferences.set("searchFilesFirst", String(files))
        state.filesFirst = files
        state.queryChanged()
        App.refreshUi(true)
        refresh()
    }

    private static func open(_ index: Int, revealing: Bool) {
        guard items.indices.contains(index) else { return }
        let item = items[index], url = URL(fileURLWithPath: item.path)
        if let answer = item.answer, answer.asksTwice, asked != answer {
            asked = answer
            view.needsDisplay = true
            return
        }
        App.hideUi()
        if let answer = item.answer { return QuickActions.perform(answer.act) }
        if revealing { NSWorkspace.shared.activateFileViewerSelecting([url]) } else { NSWorkspace.shared.open(url) }
    }

    // MARK: - Keyboard

    /// ⌘D searches inside the files too, Return opens, ⌘Return shows in Finder, Tab changes group, the arrows walk through both groups.
    static func handleKey(_ event: NSEvent) -> Bool {
        guard isShown, !TilesView.hasMarkedText(), !ContextMenuEvents.isMenuOpen else { return false }
        switch Int(event.keyCode) {
            case kVK_ANSI_D where event.modifierFlags.contains(.command):
                toggleDeep()
                return true
            case kVK_Tab:
                guard state.hasWindows, state.fileCount > 0 else { return true }
                state.choose(file: state.isInFiles ? nil : state.selected)
            case kVK_DownArrow, kVK_UpArrow:
                let down = Int(event.keyCode) == kVK_DownArrow
                let leaves = TilesView.nextRow(down ? .down : .up, allowWrap: false) == nil
                guard state.move(down: down, leavesWindows: leaves, pageEnd: FileResultsView.visibleRows - 1) else { return false }
            case kVK_LeftArrow, kVK_RightArrow:
                guard state.isInFiles || !state.hasWindows else { return false }
                let kinds = [nil] + FoundKind.filters.map { $0 as FoundKind? }
                let step = Int(event.keyCode) == kVK_RightArrow ? 1 : -1
                choose(kinds[(kinds.firstIndex(of: kind)! + step + kinds.count) % kinds.count])
                return true
            case kVK_Return, kVK_ANSI_KeypadEnter:
                guard state.isInFiles else { return false }
                guard !event.isARepeat else { return true }
                open(state.selected, revealing: event.modifierFlags.contains(.command))
                return true
            default: return false
        }
        refresh()
        return true
    }

    // MARK: - Mouse (the switcher sees clicks before any view does, see `CursorEvents`)

    private static func targetUnderMouse() -> FileResultsView.Target? {
        guard isShown else { return nil }
        let point = TilesPanel.shared.mouseLocationOutsideOfEventStream
        if windowsHeader.containsButton(windowsHeader.convert(point, from: nil)) { return .windowsFirst }
        let local = view.convert(point, from: nil)
        return view.bounds.contains(local) ? view.target(at: local) : nil
    }

    static func mouseDown() -> Bool {
        pressed = targetUnderMouse()
        return pressed != nil
    }

    /// False when the click did not start here.
    static func mouseUp() -> Bool {
        guard let target = pressed else { return false }
        pressed = nil
        guard target == targetUnderMouse() else { return true }
        switch target {
            case .row(let index): open(index, revealing: false)
            case .kind(let kind): choose(kind)
            case .deep: toggleDeep()
            case .open: open(state.selected, revealing: false)
            case .reveal: open(state.selected, revealing: true)
            case .filesFirst: putFirst(files: true)
            case .windowsFirst: putFirst(files: false)
            case .nothing: break
        }
        return true
    }

    /// True when the pointer is over this group, so the tiles must not react.
    static func mouseMoved() -> Bool {
        guard let target = targetUnderMouse() else { return false }
        TilesView.clearHover()
        if case .row(let index) = target, !(state.isInFiles && state.selected == index) {
            state.choose(file: index)
            refresh()
        }
        return true
    }
}
