import Cocoa
import ShortcutRecorder

/// Lets ⌥⇥ and ⌘⇥ both open shortcut 1. `ControlsTab.shortcuts` holds the keys of one of them at a time: pressing
/// the other one swaps its keys in until the switcher closes, so whatever reads "the keys being held" (release, H,
/// search, repeat) follows the keys the user really pressed. See `SecondHoldSpecs.md`.
enum SecondHold {
    struct Keys {
        let hold: Shortcut
        let next: Shortcut
    }

    static let controlId = "otherWindowShortcut"
    static var globalId: Int { Preferences.maxShortcutCount * 2 }
    private(set) static var main: Keys?
    private(set) static var other: Keys?
    private static let hold = "holdShortcut", next = "nextWindowShortcut"

    static func owns(_ controlId: String) -> Bool { controlId == hold || controlId == next }

    /// Call with the main keys in the registry.
    static func derive(isOn: Bool) {
        (main, other) = (nil, nil)
        guard isOn, let hold = ControlsTab.shortcuts[hold]?.shortcut, let next = ControlsTab.shortcuts[next]?.shortcut,
              hold.modifierFlags == .option || hold.modifierFlags == .command else { return }
        let flags: NSEvent.ModifierFlags = hold.modifierFlags == .option ? .command : .option
        let otherNext = with(next, next.modifierFlags.subtracting(hold.modifierFlags).union(flags))
        let isTaken = ControlsTab.shortcuts.values.contains {
            $0.scope == .global && $0.shortcut.keyCode == otherNext.keyCode && $0.shortcut.modifierFlags == otherNext.modifierFlags
        }
        guard !isTaken else { return }
        (main, other) = (Keys(hold: hold, next: next), Keys(hold: with(hold, flags), next: otherNext))
    }

    /// Returns the hotkey that the rest of the app knows.
    static func pressed(_ id: Int) -> Int {
        if id == globalId {
            use(other, isHeld: true)
            return 0
        }
        if id == 0 { use(main, isHeld: true) }
        return id
    }

    static func released(_ id: Int) -> Int { id == globalId ? 0 : id }

    static func restoreMain() { use(main, isHeld: false) }

    private static func use(_ keys: Keys?, isHeld: Bool) {
        guard let keys, let holdEntry = ControlsTab.shortcuts[hold], let nextEntry = ControlsTab.shortcuts[next],
              holdEntry.shortcut.modifierFlags != keys.hold.modifierFlags else { return }
        // a release that never arrived belongs to the keys being swapped out
        if isHeld { holdEntry.settleLostRelease() }
        holdEntry.shortcut = keys.hold
        nextEntry.shortcut = keys.next
        // its modifier went down before the swap, so the coming release has to count as a change
        holdEntry.state = isHeld ? .down : .up
    }

    private static func with(_ shortcut: Shortcut, _ flags: NSEvent.ModifierFlags) -> Shortcut {
        Shortcut(code: shortcut.keyCode, modifierFlags: flags, characters: shortcut.characters, charactersIgnoringModifiers: shortcut.charactersIgnoringModifiers)
    }
}
