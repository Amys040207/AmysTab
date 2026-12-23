import XCTest

final class PuppyMoodTests: XCTestCase {
    private func summon(_ count: Int, previous: Int? = nil, since: TimeInterval? = 60, hour: Int = 14) -> PuppyMood {
        PuppyMoodResolver.onSummon(windowCount: count, previousWindowCount: previous, sinceLastSummon: since, hour: hour)
    }

    func testOrdinarySummonIsHappy() {
        XCTAssertEqual(summon(6), .happy)
        XCTAssertEqual(summon(6, previous: 6), .happy)
        XCTAssertEqual(summon(6, since: nil), .happy)
    }

    func testAnEmptyBatteryComesFirst() {
        XCTAssertEqual(PuppyMoodResolver.onSummon(windowCount: 0, previousWindowCount: nil, sinceLastSummon: nil, hour: 2, isBatteryLow: true), .weak)
    }

    func testNoWindowIsCuriousEvenAfterClosingEverything() {
        XCTAssertEqual(summon(0, previous: 9), .curious)
    }

    func testTooManyWindowsIsSad() {
        XCTAssertEqual(summon(14), .happy)
        XCTAssertEqual(summon(15), .sad)
    }

    func testTidyingUpIsLovedEvenWhenStillCrowded() {
        XCTAssertEqual(summon(6, previous: 8), .happy)
        XCTAssertEqual(summon(6, previous: 9), .love)
        XCTAssertEqual(summon(20, previous: 25), .love)
    }

    func testSleepyAfterALongBreakOrAtNight() {
        XCTAssertEqual(summon(6, since: 29 * 60), .happy)
        XCTAssertEqual(summon(6, since: 30 * 60), .sleepy)
        XCTAssertEqual(summon(6, hour: 22), .happy)
        XCTAssertEqual(summon(6, hour: 23), .sleepy)
        XCTAssertEqual(summon(6, hour: 4), .sleepy)
        XCTAssertEqual(summon(6, hour: 5), .happy)
    }

    func testFastMovesExcite() {
        XCTAssertEqual(PuppyMoodResolver.onMove([10], now: 10), .playful)
        XCTAssertEqual(PuppyMoodResolver.onMove([10, 10.2, 10.4, 10.6, 10.8], now: 10.8), .excited)
        XCTAssertEqual(PuppyMoodResolver.onMove([1, 2, 3, 4, 5], now: 5), .playful)
    }
}
