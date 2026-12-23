import XCTest

final class PuppyLayoutTests: XCTestCase {
    private func fit(_ switcher: CGRect, screenTop: CGFloat = 1100) -> PuppyLayout {
        PuppyLayout.fit(switcher: switcher, screenTop: screenTop, cornerRadius: 40)
    }

    func testFullSizeAndSymmetricalWhenThereIsRoom() {
        let switcher = CGRect(x: 100, y: 300, width: 1500, height: 500)
        let layout = fit(switcher)
        XCTAssertEqual(layout.scale, PuppyLayout.fullScale)
        XCTAssertEqual(layout.left!.minX - switcher.minX, switcher.maxX - layout.right.maxX, accuracy: 0.01)
        XCTAssertEqual(layout.left!.minY, layout.right.minY)
    }

    func testShrinksUnderATallSwitcherButNeverBelowBaseSize() {
        XCTAssertEqual(fit(CGRect(x: 100, y: 100, width: 1500, height: 892)).scale, 1.2, accuracy: 0.001)
        XCTAssertEqual(fit(CGRect(x: 100, y: 100, width: 1500, height: 990)).scale, 1)
    }

    func testOnlyOnePuppyOnANarrowSwitcher() {
        XCTAssertNil(fit(CGRect(x: 100, y: 300, width: 400, height: 300)).left)
        XCTAssertNotNil(fit(CGRect(x: 100, y: 300, width: 600, height: 300)).left)
    }
}
