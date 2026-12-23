import XCTest

final class CardScenesTests: XCTestCase {
    func testEveryBackgroundIsDrawnWithinReach() {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../resources/puppy/cards.txt")
        let scenes = CardScenes(try! String(contentsOf: root, encoding: .utf8)).scenes
        XCTAssertGreaterThanOrEqual(scenes.count, 12)
        XCTAssertEqual(Set(scenes.map { $0.names[0] }).count, scenes.count)
        let near = CGRect(x: 0, y: 0, width: 1080, height: 1350)
        for scene in scenes {
            XCTAssertEqual(scene.names.count, 2)
            XCTAssertGreaterThan(scene.strokes.count, 20)
            for stroke in scene.strokes {
                switch stroke {
                case .fill(let path, _), .line(let path, _, _): XCTAssertTrue(path.boundingBoxOfPath.insetBy(dx: -60, dy: -60).intersects(near), scene.names[1])
                }
            }
        }
    }
}
