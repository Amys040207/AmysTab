import XCTest
import ShortcutRecorder

final class SecondHoldTests: XCTestCase {
    private var flags: [NSEvent.ModifierFlags?] { ["holdShortcut", "nextWindowShortcut"].map { ControlsTab.shortcuts[$0]?.shortcut.modifierFlags } }

    override func setUp() {
        super.setUp()
        ControlsTab.shortcuts = [
            "holdShortcut": ATShortcut(Shortcut(keyEquivalent: "⌥")!, "holdShortcut", .global, .up, 0),
            "nextWindowShortcut": ATShortcut(Shortcut(keyEquivalent: "⌥⇥")!, "nextWindowShortcut", .global, .down),
        ]
    }

    override func tearDown() {
        ControlsTab.shortcuts = ControlsTab.defaultShortcuts
        SecondHold.derive(isOn: false)
        super.tearDown()
    }

    func testThePressedKeysAreTheOnesInTheRegistry() {
        SecondHold.derive(isOn: true)
        XCTAssertEqual(SecondHold.pressed(SecondHold.globalId), 0)
        XCTAssertEqual(flags, [.command, .command])
        XCTAssertEqual(ControlsTab.shortcuts["holdShortcut"]?.state, .down)
        XCTAssertEqual(SecondHold.pressed(0), 0)
        XCTAssertEqual(flags, [.option, .option])
    }

    func testClosingBringsTheMainKeysBack() {
        SecondHold.derive(isOn: true)
        _ = SecondHold.pressed(SecondHold.globalId)
        SecondHold.restoreMain()
        XCTAssertEqual(flags, [.option, .option])
        XCTAssertEqual(ControlsTab.shortcuts["holdShortcut"]?.state, .up)
    }

    func testReleasingTheOtherModifierCountsAsTheRelease() {
        SecondHold.derive(isOn: true)
        _ = SecondHold.pressed(SecondHold.globalId)
        let hold = ControlsTab.shortcuts["holdShortcut"]!
        XCTAssertFalse(hold.matches(nil, nil, nil, .command))
        XCTAssertTrue(hold.matches(nil, nil, nil, []))
    }

    func testOffOrTakenMeansNoSecondKeys() {
        SecondHold.derive(isOn: false)
        XCTAssertNil(SecondHold.other)
        ControlsTab.shortcuts["nextWindowShortcut2"] = ATShortcut(Shortcut(keyEquivalent: "⌘⇥")!, "nextWindowShortcut2", .global, .down)
        SecondHold.derive(isOn: true)
        XCTAssertNil(SecondHold.other)
    }
}
