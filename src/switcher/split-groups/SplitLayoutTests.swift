import XCTest

final class SplitLayoutTests: XCTestCase {
    private let area = CGRect(x: 0, y: 26, width: 1201, height: 701)

    func testEveryLayoutFillsTheScreenAndIsRecognizedAsAGroup() {
        for layout in SplitLayout.allCases {
            let frames = layout.frames(in: area)
            XCTAssertEqual(frames.reduce(0) { $0 + $1.width * $1.height }, area.width * area.height, "\(layout)")
            let tiles = frames.enumerated().map { SplitTile(id: UInt32($0), frame: $1, spaces: [1], isOnVisibleSpace: true) }
            XCTAssertEqual(SplitGroupResolver.groups(tiles, areas: [area]).map { $0.count }, [frames.count], "\(layout)")
        }
    }

    private func tile(_ id: UInt32, _ x: CGFloat, width: CGFloat = 900, space: UInt64 = 1) -> SplitTile {
        SplitTile(id: id, frame: CGRect(x: x, y: 26, width: width, height: 700), spaces: [space], isOnVisibleSpace: true)
    }

    private func places(_ ids: UInt32...) -> [UInt32: CGRect] {
        Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, CGRect(x: CGFloat($0) * 600, y: 26, width: 600, height: 700)) })
    }

    func testAGroupMadeByHandHoldsWhenAWindowRefusesToShrink() {
        var pins = SplitPins()
        let tiles = [tile(1, 0), tile(2, 600)]
        pins.add(places(1, 2), now: 0)
        XCTAssertEqual(pins.current(tiles, now: 0.1), [[1, 2]])
        XCTAssertEqual(pins.current(tiles, now: 5), [[1, 2]])
        XCTAssertEqual(SplitGroupResolver.groups(tiles, areas: [area], pinned: [[1, 2]]), [[1, 2]])
        XCTAssertEqual(pins.current([], now: 6), [])
        XCTAssertEqual(pins.current(tiles, now: 7), [[1, 2]])
        XCTAssertEqual(pins.current([tile(1, 0), tile(2, 620)], now: 8), [])
        XCTAssertEqual(pins.current(tiles, now: 9), [])
    }

    func testAGroupMadeByHandEndsWhenAWindowLeaves() {
        var pins = SplitPins()
        pins.add(places(1, 2), now: 0)
        XCTAssertEqual(pins.current([tile(1, 0), tile(2, 300)], now: 60), [])
        pins.add(places(1, 2), now: 100)
        XCTAssertEqual(pins.current([tile(1, 0), tile(2, 600, space: 2)], now: 105), [])
        pins.add(places(1, 2), now: 200)
        pins.add(places(2, 3), now: 201)
        XCTAssertEqual(pins.current([tile(1, 0), tile(2, 0), tile(3, 600)], now: 202), [[2, 3]])
        XCTAssertEqual(pins.current([tile(2, 0)], now: 210), [])
    }
}
