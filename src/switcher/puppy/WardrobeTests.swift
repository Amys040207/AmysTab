import XCTest

final class WardrobeTests: XCTestCase {
    private let wardrobe: Wardrobe = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../resources/puppy/wardrobe.txt")
        return Wardrobe(try! String(contentsOf: root, encoding: .utf8))
    }()

    func testEveryItemIsNamedAndDrawn() {
        XCTAssertEqual(Set(wardrobe.items.map { $0.id }).count, wardrobe.items.count)
        for item in wardrobe.items {
            XCTAssertEqual(item.names.count, 2, item.id)
            XCTAssertEqual(item.slot == .fur ? item.coat.count : min(item.strokes.count, 1), item.slot == .fur ? 3 : 1, item.id)
        }
        for slot in Wardrobe.Slot.allCases { XCTAssertTrue(wardrobe.items(slot).contains { $0.day <= 1 }, "\(slot) starts empty") }
    }

    func testHolidaysWearOneKnownItemPerSlot() {
        for holiday in wardrobe.holidays {
            let slots = holiday.items.compactMap { wardrobe.item($0)?.slot }
            XCTAssertEqual(slots.count, holiday.items.count, holiday.id)
            XCTAssertEqual(Set(slots).count, slots.count, holiday.id)
        }
    }

    func testHolidayDates() {
        XCTAssertEqual(wardrobe.holiday(on: "2026-12-24")?.id, "noel")
        XCTAssertEqual(wardrobe.holiday(on: "2031-12-10")?.id, "noel")
        XCTAssertEqual(wardrobe.holiday(on: "2026-12-31")?.id, "newyear")
        XCTAssertEqual(wardrobe.holiday(on: "2027-01-01")?.id, "newyear")
        XCTAssertNil(wardrobe.holiday(on: "2027-01-02"))
        XCTAssertEqual(wardrobe.holiday(on: "2027-02-06")?.id, "tet")
        XCTAssertNil(wardrobe.holiday(on: "2027-03-01"))
    }

    func testLunarHolidaysMatchTheCalendar() {
        let lunar = Calendar(identifier: .chinese), format = DateFormatter()
        format.calendar = Calendar(identifier: .gregorian)
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        for (id, month, day) in [("tet", 1, 1), ("moon", 8, 15)] {
            for holiday in wardrobe.holidays where holiday.id == id {
                let days = (0...20).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: format.date(from: holiday.from)!) }.filter { format.string(from: $0) <= holiday.to }
                XCTAssertTrue(days.contains { lunar.component(.month, from: $0) == month && lunar.component(.day, from: $0) == day }, holiday.from)
            }
        }
    }

    func testOneItemPerSlot() {
        XCTAssertEqual(wardrobe.toggling(["cap"], in: ["santa", "bone"]), ["bone", "cap"])
        XCTAssertEqual(wardrobe.toggling(["cap"], in: ["cap", "bone"]), ["bone"])
        XCTAssertEqual(wardrobe.toggling(["gone"], in: ["cap"]), ["cap"])
    }

    func testASetIsWornAndTakenOffTogether() {
        let berry = ["strawberry", "strawberrysuit"]
        XCTAssertEqual(wardrobe.toggling(berry, in: ["cap", "bone"]), ["bone"] + berry)
        XCTAssertEqual(wardrobe.toggling(berry, in: ["strawberry", "bone"]), ["bone"] + berry)
        XCTAssertEqual(wardrobe.toggling(berry, in: berry + ["bone"]), ["bone"])
    }

    func testEveryPieceIsOnANamedShelf() {
        for slot in Wardrobe.Slot.allCases {
            XCTAssertEqual(wardrobe.shelves(slot).flatMap { $0.pieces }.count, wardrobe.items(slot).count, "\(slot)")
        }
        let sets = wardrobe.shelves(nil).flatMap { $0.pieces }
        XCTAssertGreaterThan(sets.count, 30)
        for set in sets {
            let slots = set.items.compactMap { wardrobe.item($0)?.slot }
            XCTAssertEqual(slots.count, set.items.count, set.name)
            XCTAssertEqual(Set(slots).count, slots.count, set.name)
        }
        XCTAssertEqual(Set(wardrobe.specials.map { $0.day }).count, wardrobe.specials.count, "one new item a day")
        XCTAssertTrue(wardrobe.shelves(.hat).last!.pieces.allSatisfy { $0.day > 0 })
    }

    func testTheSealTurnsGrayAsItGrowsUp() {
        XCTAssertEqual([0, 14, 15, 29, 30, 300].map { wardrobe.sealStage($0) }, [0, 0, 1, 1, 2, 2])
        XCTAssertEqual(wardrobe.sealCoat(1).first, Wardrobe.color("FFFFFF"))
        XCTAssertTrue([0, 15, 30].allSatisfy { wardrobe.sealCoat($0).count == 3 })
    }

    func testEveryAnimalIsNamed() {
        for pet in Pet.allCases { XCTAssertNotEqual(wardrobe.text(pet.rawValue + "s"), pet.rawValue + "s") }
    }

    func testTextsAreFilledIn() {
        XCTAssertTrue(wardrobe.text("next", "Cap", 3).contains("Cap"))
        XCTAssertFalse(wardrobe.text("days", 3, "4").contains("{"))
        XCTAssertNotEqual(wardrobe.level(1), wardrobe.level(100))
    }
}
