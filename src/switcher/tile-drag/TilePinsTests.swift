import XCTest

final class TilePinsTests: XCTestCase {
    private func ids(_ tile: String) -> [String] { tile.map(String.init) }
    private func tiles(_ names: String) -> [String] { names.map(String.init) }
    private func order(_ pins: TilePins, _ names: String) -> String { pins.order(tiles(names), ids: ids).joined() }

    func testADraggedTileStaysWhileTheOthersKeepFlowing() {
        var pins = TilePins()
        XCTAssertEqual(pins.move(tiles("ABCD"), from: 0, to: 2, ids: ids).joined(), "BCAD")
        XCTAssertEqual(order(pins, "ABCD"), "BCAD")
        XCTAssertEqual(order(pins, "DBCA"), "DBAC")
        XCTAssertEqual(order(pins, "DEBA"), "DEAB")
    }

    func testEarlierDragsKeepThePlaceTheyShowAt() {
        var pins = TilePins()
        let once = pins.move(tiles("ABCD"), from: 3, to: 0, ids: ids)
        XCTAssertEqual(pins.move(once, from: 3, to: 0, ids: ids).joined(), "CDAB")
        XCTAssertEqual(order(pins, "BACD"), "CDBA")
    }

    func testWithFewerWindowsAPinnedTileGoesLastAndComesBack() {
        var pins = TilePins()
        pins.move(tiles("ABCD"), from: 0, to: 3, ids: ids)
        XCTAssertEqual(order(pins, "AB"), "BA")
        XCTAssertEqual(order(pins, "ABCD"), "BCDA")
        pins.keepOnly(["B", "C", "D"])
        XCTAssertTrue(pins.isEmpty)
    }

    func testAGroupIsHeldByAnyOfItsWindows() {
        var pins = TilePins()
        pins.move(["AB", "C", "D"], from: 0, to: 2, ids: ids)
        XCTAssertEqual(pins.order(["BA", "C", "D"], ids: ids), ["C", "D", "BA"])
        XCTAssertEqual(pins.order(["A", "B", "C", "D"], ids: ids), ["C", "D", "A", "B"])
    }
}
