import XCTest

final class ColorPaletteTests: XCTestCase {
    private func hex(_ color: NSColor) -> [Int] {
        [color.redComponent, color.greenComponent, color.blueComponent].map { Int(($0 * 255).rounded()) }
    }

    func testFlowingPastelVisitsEveryTintAndLoops() {
        let step = FlowingPastel.period / Double(FlowingPastel.tints.count)
        for (index, tint) in FlowingPastel.tints.enumerated() {
            XCTAssertEqual(hex(FlowingPastel.palette(at: Double(index) * step).tintTop), hex(tint))
        }
        XCTAssertEqual(hex(FlowingPastel.palette(at: 0).tintTop), hex(FlowingPastel.palette(at: FlowingPastel.period).tintTop))
    }

    func testFlowingPastelNeverJumps() {
        for tick in 0..<150 {
            let now = hex(FlowingPastel.palette(at: Double(tick) / 10).tintTop), next = hex(FlowingPastel.palette(at: Double(tick + 1) / 10).tintTop)
            XCTAssertLessThanOrEqual(zip(now, next).map { abs($0 - $1) }.max()!, 4)
        }
    }
}
