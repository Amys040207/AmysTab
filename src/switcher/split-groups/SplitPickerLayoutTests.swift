import XCTest

final class SplitPickerLayoutTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1200, height: 800)
    private let size = CGSize(width: 400, height: 180)

    func testSitsAboveTheTileWithoutAGap() {
        let frame = SplitPickerLayout.place(size, above: CGRect(x: 500, y: 300, width: 200, height: 160), in: screen)
        XCTAssertEqual(frame.midX, 600)
        XCTAssertEqual(frame.minY, 460 - SplitPickerLayout.overlap)
    }

    func testLabelsDropWhatEveryTitleStartsWith() {
        XCTAssertEqual(SplitPickerLayout.labels(["me — a — zsh", "me — b — zsh"]), ["a — zsh", "b — zsh"])
        XCTAssertEqual(SplitPickerLayout.labels(["same — x", "same — x"]), ["x", "x"])
        XCTAssertEqual(SplitPickerLayout.labels(["Notes", "Notes"]), ["Notes", "Notes"])
        XCTAssertEqual(SplitPickerLayout.labels(["me — a", "Safari"]), ["me — a", "Safari"])
    }

    func testPicturesShrinkWhenThereIsLittleRoom() {
        XCTAssertEqual(SplitPickerLayout.pictureHeight(roomAbove: 600, chrome: 60), 170)
        XCTAssertEqual(SplitPickerLayout.pictureHeight(roomAbove: 200, chrome: 60), 140)
        XCTAssertEqual(SplitPickerLayout.pictureHeight(roomAbove: 20, chrome: 60), 110)
    }

    func testSearchBoxMovesBesideThePicker() {
        let bounds = CGRect(x: 0, y: 0, width: 1500, height: 500), home = CGRect(x: 560, y: 440, width: 380, height: 46)
        func dodge(_ x: CGFloat, _ width: CGFloat = 350, y: CGFloat = 400) -> CGRect? {
            SplitPickerLayout.dodge(home, CGRect(x: x, y: y, width: width, height: 230), in: bounds)
        }
        XCTAssertEqual(dodge(300), CGRect(x: 664, y: 440, width: 380, height: 46))
        XCTAssertEqual(dodge(850), CGRect(x: 456, y: 440, width: 380, height: 46))
        XCTAssertEqual(dodge(300, y: 100), home)
        XCTAssertEqual(dodge(20), home)
        XCTAssertNil(dodge(100, 1300))
    }

    func testStaysOnScreen() {
        XCTAssertEqual(SplitPickerLayout.place(size, above: CGRect(x: 10, y: 300, width: 200, height: 160), in: screen).minX, 0)
        XCTAssertEqual(SplitPickerLayout.place(size, above: CGRect(x: 990, y: 300, width: 200, height: 160), in: screen).maxX, 1200)
    }

    func testGoesBelowWhenThereIsNoRoomAbove() {
        let frame = SplitPickerLayout.place(size, above: CGRect(x: 500, y: 600, width: 200, height: 160), in: screen)
        XCTAssertEqual(frame.maxY, 600 + SplitPickerLayout.overlap)
    }
}
