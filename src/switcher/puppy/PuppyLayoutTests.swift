import XCTest

final class PuppyLayoutTests: XCTestCase {
    private func fit(_ switcher: CGRect, screenTop: CGFloat = 1100) -> PuppyLayout {
        PuppyLayout.fit(switcher: switcher, screen: CGRect(x: 0, y: 0, width: 1700, height: screenTop), cornerRadius: 40)
    }

    func testFullSizeAndSymmetricalWhenThereIsRoom() {
        let switcher = CGRect(x: 100, y: 300, width: 1500, height: 500)
        let layout = fit(switcher)
        XCTAssertEqual(layout.scale, PuppyLayout.fullScale)
        XCTAssertEqual(layout.left!.minX - switcher.minX, switcher.maxX - layout.right.maxX, accuracy: 0.01)
        XCTAssertEqual(layout.left!.minY, layout.right.minY)
    }

    func testShrinksUnderATallSwitcherButNeverToNothing() {
        XCTAssertEqual(fit(CGRect(x: 100, y: 100, width: 1500, height: 892)).scale, 1.2, accuracy: 0.001)
        XCTAssertEqual(fit(CGRect(x: 100, y: 100, width: 1500, height: 990)).scale, 0.6)
    }

    func testStandsOnBothSidesOfASwitcherThatReachesTheTop() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982), tall = CGRect(x: 362, y: 145, width: 788, height: 750)
        let layout = PuppyLayout.fit(switcher: tall, screen: screen, cornerRadius: 40, headroom: 130)
        XCTAssertTrue(layout.isBeside)
        XCTAssertEqual(layout.scale, PuppyLayout.fullScale)
        for seat in [layout.left!, layout.right] {
            XCTAssertTrue(screen.contains(seat))
            XCTAssertFalse(seat.intersects(tall))
            XCTAssertEqual(seat.minY + PuppyLayout.edgeY * layout.scale, tall.minY, accuracy: 0.01)
        }
        XCTAssertFalse(PuppyLayout.fit(switcher: tall.insetBy(dx: 0, dy: 150), screen: screen, cornerRadius: 40, headroom: 130).isBeside)
        // no room there either
        XCTAssertFalse(PuppyLayout.fit(switcher: CGRect(x: 100, y: 145, width: 1312, height: 750), screen: screen, cornerRadius: 40, headroom: 130).isBeside)
    }

    private func bodies(_ layout: PuppyLayout) -> [CGRect] {
        [layout.left, layout.right].compactMap { $0?.insetBy(dx: 20 * layout.scale, dy: 0) }
    }

    func testStaysPutWhenTheBoxIsElsewhere() {
        let switcher = CGRect(x: 100, y: 300, width: 1500, height: 300), layout = fit(switcher)
        XCTAssertEqual(layout.avoiding(CGRect(x: 650, y: 500, width: 350, height: 230), switcher: switcher, screenTop: 1100), layout)
        XCTAssertEqual(layout.avoiding(CGRect(x: 110, y: 300, width: 350, height: 230), switcher: switcher, screenTop: 1100), layout)
    }

    func testJumpsToTheCornerThenBesideTheBox() {
        let switcher = CGRect(x: 100, y: 300, width: 1500, height: 300), layout = fit(switcher)
        let corner = layout.avoiding(CGRect(x: 270, y: 500, width: 350, height: 230), switcher: switcher, screenTop: 1100)
        XCTAssertLessThan(corner.left!.minX, layout.left!.minX)
        XCTAssertEqual(corner.right, layout.right)
        let beside = layout.avoiding(CGRect(x: 110, y: 500, width: 350, height: 230), switcher: switcher, screenTop: 1100)
        XCTAssertGreaterThan(bodies(beside)[0].minX, 460)
        XCTAssertEqual(beside.left!.minY, layout.left!.minY)
    }

    func testPuppiesAreNeverCoveredOnAWideSwitcher() {
        let switcher = CGRect(x: 100, y: 300, width: 1500, height: 300), layout = fit(switcher)
        for x in stride(from: CGFloat(100), through: 1250, by: 10) {
            let box = CGRect(x: x, y: 500, width: 350, height: 230)
            let seats = bodies(layout.avoiding(box, switcher: switcher, screenTop: 700))
            XCTAssertFalse(seats.contains { $0.intersects(box) }, "box at \(x)")
            XCTAssertFalse(seats[0].intersects(seats[1]), "box at \(x)")
        }
    }

    func testClimbsOnTheBoxWhenTheEdgeIsFull() {
        let switcher = CGRect(x: 100, y: 300, width: 500, height: 300), layout = fit(switcher)
        let box = CGRect(x: 150, y: 500, width: 400, height: 230)
        XCTAssertEqual(layout.avoiding(box, switcher: switcher, screenTop: 1100).right.minY + PuppyLayout.edgeY * layout.scale, box.maxY, accuracy: 0.01)
        XCTAssertEqual(layout.avoiding(box, switcher: switcher, screenTop: 760).right, layout.right)
    }

    func testOnlyOnePuppyOnANarrowSwitcher() {
        XCTAssertNil(fit(CGRect(x: 100, y: 300, width: 400, height: 300)).left)
        XCTAssertNotNil(fit(CGRect(x: 100, y: 300, width: 600, height: 300)).left)
    }
}
