import XCTest

final class IdleWindowsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0)

    private func after(_ hours: Double) -> Date { start.addingTimeInterval(hours * 3600) }

    func testAsksAboutTheWindowUnusedForTheLongest() {
        var idle = IdleWindows()
        idle.note([(1, 0), (2, 0)], now: start)
        idle.note([(1, 0), (2, 0), (3, 0)], now: after(1))
        idle.note([(1, 9), (2, 0), (3, 0)], now: after(23))
        XCTAssertNil(idle.pick([1, 2, 3], now: after(23)))
        XCTAssertEqual(idle.pick([1, 2, 3], now: after(26)), 2)
    }

    func testWaitsBetweenQuestionsAndRemembersNo() {
        var idle = IdleWindows()
        idle.note([(1, 0), (2, 0)], now: start)
        let first = idle.pick([1, 2], now: after(25))!
        XCTAssertNil(idle.pick([1, 2], now: after(26)))
        idle.keep(first)
        XCTAssertEqual(idle.pick([1, 2], now: after(30)), 3 - first)
        idle.keep(3 - first)
        XCTAssertNil(idle.pick([1, 2], now: after(40)))
    }

    func testOnlyShownWindowsCount() {
        var idle = IdleWindows()
        idle.note([(1, 0)], now: start)
        XCTAssertNil(idle.pick([], now: after(30)))
        XCTAssertEqual(idle.pick([1], now: after(30)), 1)
    }
}
