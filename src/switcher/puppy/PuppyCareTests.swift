import XCTest

final class PuppyCareTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private func at(_ minutes: Double) -> Date { start + minutes * 60 }

    func testABreakIsSuggestedAfterAnHourAndOnlyOnce() {
        var clock = RestClock(now: start)
        XCTAssertFalse(clock.shouldAsk(now: at(59)))
        XCTAssertTrue(clock.shouldAsk(now: at(61)))
        XCTAssertFalse(clock.shouldAsk(now: at(62)))
        XCTAssertTrue(clock.shouldAsk(now: at(122)))
        clock.askLater(now: at(122))
        XCTAssertFalse(clock.shouldAsk(now: at(136)))
        XCTAssertTrue(clock.shouldAsk(now: at(137)))
    }

    func testADarkScreenIsABreakWhenItLasts() {
        var clock = RestClock(now: start)
        clock.left(now: at(50))
        clock.left(now: at(54))
        clock.cameBack(now: at(56))
        XCTAssertFalse(clock.shouldAsk(now: at(115)))
        XCTAssertTrue(clock.shouldAsk(now: at(116)))
        clock = RestClock(now: start)
        clock.left(now: at(50))
        clock.cameBack(now: at(52))
        XCTAssertTrue(clock.shouldAsk(now: at(60)))
        clock.cameBack(now: at(61))
        XCTAssertTrue(clock.shouldAsk(now: at(120)))
    }

    func testTheBatteryIsMentionedOncePerStep() {
        var watch = BatteryWatch()
        let note = { (percent: Int, isCharging: Bool) in watch.note(Battery(percent: percent, isCharging: isCharging)) }
        XCTAssertNil(note(50, false))
        XCTAssertNil(note(15, true))
        XCTAssertEqual(note(20, false), .low)
        XCTAssertNil(note(19, false))
        XCTAssertEqual(note(9, false), .low)
        XCTAssertNil(note(8, false))
        XCTAssertEqual(note(8, true), .charged)
        XCTAssertNil(note(9, true))
        XCTAssertEqual(note(9, false), .low)
        XCTAssertNil(watch.note(nil))
        XCTAssertTrue(BatteryWatch.isWeak(Battery(percent: 20, isCharging: false)))
        XCTAssertFalse(BatteryWatch.isWeak(Battery(percent: 20, isCharging: true)))
        XCTAssertFalse(BatteryWatch.isWeak(nil))
    }
}
