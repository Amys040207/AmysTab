import XCTest

final class SplitGroupResolverTests: XCTestCase {
    private let area = CGRect(x: 0, y: 26, width: 1200, height: 700)

    private func tile(_ id: UInt32, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, space: UInt64 = 1, visible: Bool = true) -> SplitTile {
        SplitTile(id: id, frame: CGRect(x: x, y: y, width: width, height: height), spaces: [space], isOnVisibleSpace: visible)
    }
    private func left(_ id: UInt32, space: UInt64 = 1, visible: Bool = true) -> SplitTile { tile(id, 0, 30, 598, 694, space: space, visible: visible) }
    private func right(_ id: UInt32, space: UInt64 = 1, visible: Bool = true) -> SplitTile { tile(id, 596, 26, 604, 700, space: space, visible: visible) }
    private func full(_ id: UInt32) -> SplitTile { tile(id, 0, 26, 1200, 700) }
    private func groups(_ tiles: [SplitTile], _ remembered: [[UInt32]] = []) -> [Set<UInt32>] {
        SplitGroupResolver.groups(tiles, areas: [area], remembered: remembered).map { Set($0) }
    }

    func testTwoHalvesFormAGroupEvenUnderAnotherWindow() {
        XCTAssertEqual(groups([left(1), right(2)]), [[1, 2]])
        XCTAssertEqual(groups([full(3), left(1), right(2)]), [[1, 2]])
    }

    func testThirdsAndQuarters() {
        XCTAssertEqual(groups([tile(1, 0, 26, 400, 700), tile(2, 400, 26, 400, 700), tile(3, 800, 26, 400, 700)]), [[1, 2, 3]])
        XCTAssertEqual(groups([tile(1, 0, 26, 600, 350), tile(2, 600, 26, 600, 350), tile(3, 0, 376, 600, 350), tile(4, 600, 376, 600, 350)]), [[1, 2, 3, 4]])
        XCTAssertEqual(groups([left(1), tile(2, 600, 26, 600, 350), tile(3, 600, 376, 600, 350)]), [[1, 2, 3]])
    }

    func testTopmostNeighborWins() {
        XCTAssertEqual(groups([left(1), right(2), left(3), right(4)]), [[1, 2], [3, 4]])
        XCTAssertEqual(groups([right(4), left(1), right(2), left(3)]), [[1, 4], [2, 3]])
    }

    func testLooseWindowsStayAlone() {
        XCTAssertEqual(groups([left(1), full(2)]), [])
        XCTAssertEqual(groups([left(1), tile(2, 700, 200, 300, 300)]), [])
        XCTAssertEqual(groups([tile(1, 100, 100, 300, 300), tile(2, 400, 100, 300, 300)]), [])
        XCTAssertEqual(groups([left(1), tile(2, 500, 26, 700, 700)]), [])
    }

    func testASmallWindowInFrontDoesNotBreakTheSplit() {
        XCTAssertEqual(groups([tile(9, 700, 200, 300, 300), left(1), right(2)]), [[1, 2]])
    }

    func testWindowsOfDifferentSpacesNeverMix() {
        XCTAssertEqual(groups([left(1), right(2, space: 2)]), [])
    }

    func testAHiddenSpaceKeepsTheGroupsLastSeenThere() {
        let hidden = [left(1, visible: false), right(4, visible: false), right(2, visible: false), left(3, visible: false)]
        XCTAssertEqual(groups(hidden, [[1, 2], [3, 4]]), [[1, 2], [3, 4]])
        XCTAssertEqual(groups([left(1), right(4), right(2), left(3)], [[1, 2]]), [[1, 4], [2, 3]])
    }
}
