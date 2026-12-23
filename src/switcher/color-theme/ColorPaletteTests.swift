import XCTest

final class ColorPaletteTests: XCTestCase {
    private func pixels(_ colors: [(UInt8, UInt8, UInt8, Int)]) -> [UInt8] {
        colors.flatMap { color in (0..<color.3).flatMap { _ in [color.0, color.1, color.2, 255] } }
    }

    func testGrayscaleHasNoDominantColor() {
        XCTAssertNil(DominantColor.find(pixels([(0, 0, 0, 50), (128, 128, 128, 50), (255, 255, 255, 50)])))
        XCTAssertNil(DominantColor.find([]))
    }

    func testVividColorWinsOverALargerGrayArea() {
        let color = DominantColor.find(pixels([(200, 200, 200, 80), (30, 90, 220, 20)]))
        XCTAssertEqual(color!.hueComponent, 0.614, accuracy: 0.02)
    }

    func testAFewColoredPixelsAreIgnored() {
        XCTAssertNil(DominantColor.find(pixels([(120, 120, 120, 990), (255, 0, 0, 10)])))
    }

    func testReddishHuesBelowZeroWrapAround() {
        let color = DominantColor.find(pixels([(220, 30, 60, 10)]))
        XCTAssertEqual(color!.hueComponent, 0.974, accuracy: 0.02)
    }

    func testDarkColorsAreBrightenedToStayVisible() {
        let color = DominantColor.find(pixels([(10, 60, 20, 10)]))
        XCTAssertGreaterThanOrEqual(color!.brightnessComponent, 0.74)
        XCTAssertLessThanOrEqual(color!.saturationComponent, 0.86)
    }
}
