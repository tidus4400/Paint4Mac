import XCTest
import PaintCore

final class BitmapTests: XCTestCase {
    private let white: UInt32 = 0xFFFFFFFF
    private let black: UInt32 = 0xFF000000
    private let red: UInt32 = 0xFFFF0000
    private let blue: UInt32 = 0xFF0000FF

    func testSizeChecksAndClippedPixels() {
        XCTAssertTrue(Bitmap.isValidSize(width: 32768, height: 1024))
        XCTAssertFalse(Bitmap.isValidSize(width: 32768, height: 1025))
        XCTAssertFalse(Bitmap.isValidSize(width: 0, height: 1))
        XCTAssertFalse(Bitmap.isValidSize(width: Int.max, height: Int.max))
        var image = Bitmap(width: 2, height: 2)
        image[-1, 1] = red
        image[2, 0] = red
        image[0, 2] = red
        XCTAssertEqual(image[Int.max, Int.min], 0)
        XCTAssertEqual(image.pixels, [white, white, white, white])
    }

    func testMonochromeTileUsesTheSamePatternAsTheDrawing() {
        var image = Bitmap(width: 31, height: 23, color: 0xff666666)
        var tile = Bitmap(width: 15, height: 11, color: 0xff666666)
        let origin = PixelPoint(13, 7)
        image.makeMonochrome(patterned: true)
        tile.makeMonochrome(patterned: true, origin: origin)
        XCTAssertEqual(Set(tile.pixels), [black, white])
        for y in 0..<tile.height {
            for x in 0..<tile.width {
                XCTAssertEqual(tile[x, y], image[origin.x + x, origin.y + y])
            }
        }
    }

    func testLinesInAllDirectionsAndClipping() {
        let start = PixelPoint(5, 5)
        for x in 0...10 {
            for y in 0...10 {
                let end = PixelPoint(x, y)
                var forward = Bitmap(width: 11, height: 11)
                var backward = forward
                forward.line(start, end, color: red)
                backward.line(end, start, color: red)
                XCTAssertEqual(forward, backward)
                XCTAssertEqual(forward[x, y], red)
                XCTAssertEqual(forward.pixels.filter { $0 == red }.count, 1 + max(abs(x - 5), abs(y - 5)))
            }
        }
        var image = Bitmap(width: 3, height: 1)
        image.line(.init(-100000, 0), .init(100000, 0), color: blue)
        XCTAssertEqual(image.pixels, [blue, blue, blue])
    }

    func testBrushStampsAndColorEraser() {
        let center = PixelPoint(2, 2)
        for tip in BrushTip.allCases {
            var image = Bitmap(width: 5, height: 5)
            image.line(center, center, color: red, size: 3, tip: tip)
            let expected = tip == .round ? 5 : (tip == .square ? 9 : 3)
            XCTAssertEqual(image.pixels.filter { $0 == red }.count, expected)
            XCTAssertEqual(image[2, 2], red)
            if tip == .slash { XCTAssertEqual(image[3, 1], red) }
            if tip == .backslash { XCTAssertEqual(image[1, 1], red) }
            image[1, 1] = blue
            image.line(center, center, color: black, size: 3, tip: .square, replacing: red)
            XCTAssertEqual(image[1, 1], blue)
            XCTAssertEqual(image[2, 2], black)
            XCTAssertFalse(image.pixels.contains(red))
        }
    }

    func testAirbrushRemainsInsideDisk() {
        var image = Bitmap(width: 11, height: 11)
        image.spray(at: .init(5, 5), color: blue, radius: 4, count: 100)
        XCTAssertTrue(image.pixels.contains(blue))
        for y in 0..<11 {
            for x in 0..<11 where image[x, y] == blue {
                let dx = x - 5, dy = y - 5
                XCTAssertLessThanOrEqual(dx * dx + dy * dy, 16)
            }
        }
    }

    func testFloodFillStopsAtDiagonalAndIgnoresOutsideSeed() {
        var image = Bitmap(width: 5, height: 5, color: 0)
        image.line(.init(0, 0), .init(4, 4), color: black)
        image.floodFill(at: .init(0, 2), color: red)
        image.floodFill(at: .init(-1, 2), color: blue)
        image.floodFill(at: .init(1, 3), color: red)
        XCTAssertEqual(image.pixels.filter { $0 == red }.count, 10)
        XCTAssertEqual(image.pixels.filter { $0 == 0 }.count, 10)
        XCTAssertEqual(image[2, 2], black)
    }

    func testReversedRectangleAndRoundedCorners() {
        var image = Bitmap(width: 9, height: 9)
        image.rectangle(.init(8, 8), .init(0, 0), color: red, size: 2, fill: blue)
        XCTAssertEqual(image.pixels.filter { $0 == blue }.count, 25)
        image.rectangle(.init(0, 0), .init(8, 8), color: black, radius: 4)
        XCTAssertEqual(image[0, 0], red)
        XCTAssertEqual(image[4, 0], black)
        XCTAssertEqual(image[4, 4], blue)
        image.rectangle(.init(-2, -2), .init(0, 0), color: white)
        XCTAssertEqual(image[0, 0], white)
    }

    func testThinEllipsesHaveClosedOutlines() {
        for (width, height) in [(5, 5), (101, 3), (3, 101), (24, 6), (7, 42)] {
            var image = Bitmap(width: width + 2, height: height + 2)
            image.ellipse(.init(1, 1), .init(width, height), color: black)
            let middle = PixelPoint(1 + width / 2, 1 + height / 2)
            XCTAssertEqual(image[middle.x, middle.y], white)
            image.floodFill(at: middle, color: red)
            XCTAssertEqual(image[0, 0], white)
            XCTAssertEqual(image[middle.x, 1], black)
            XCTAssertEqual(image[1, middle.y], black)
        }
    }

    func testConcavePolygonAndCurves() {
        var image = Bitmap(width: 9, height: 9)
        image.polygon([.init(0, 0), .init(8, 0), .init(8, 3), .init(3, 3),
                       .init(3, 8), .init(0, 8)], color: black, fill: red)
        XCTAssertEqual(image[1, 7], red)
        XCTAssertEqual(image[7, 1], red)
        XCTAssertEqual(image[7, 7], white)
        XCTAssertEqual(image[0, 5], black)
        image.curve(.init(0, 0), .init(8, 0), control: .init(4, 8), color: blue)
        XCTAssertEqual(image[4, 6], blue)
        image.curve(.init(0, 0), .init(8, 0), control: .init(0, 8), control2: .init(8, 8), color: black)
        XCTAssertEqual(image[0, 0], black)
        XCTAssertEqual(image[4, 6], black)
        XCTAssertEqual(image[8, 0], black)
    }

    func testFreeformCutAndPasteAreComplementary() {
        var image = Bitmap(width: 7, height: 6, color: red)
        image[2, 2] = blue
        let a = PixelPoint(1, 1), b = PixelPoint(5, 5)
        let triangle = [a, PixelPoint(5, 1), PixelPoint(1, 5)]
        let original = image
        let selected = image.cropped(b, a, mask: triangle)
        XCTAssertEqual(selected[1, 1], blue)
        XCTAssertEqual(selected[4, 4], 0)
        image.clear(a, b, color: black, mask: triangle)
        XCTAssertEqual(image[2, 2], black)
        XCTAssertEqual(image[5, 5], red)
        image.paste(selected, at: a, transparent: blue)
        XCTAssertEqual(image[2, 2], black)
        XCTAssertEqual(image[1, 1], red)
        image.paste(selected, at: a)
        XCTAssertEqual(image, original)
        image.paste(selected, at: .init(-1, -1))
        XCTAssertEqual(image[0, 0], blue)
    }

    func testTransformsPreservePixelOrderAndMask() {
        var image = Bitmap(width: 3, height: 2)
        image.pixels = [red, blue, black, 0, white, red]
        XCTAssertEqual(image.flipped(horizontal: true).pixels, [black, blue, red, red, white, 0])
        XCTAssertEqual(image.flipped(horizontal: false).pixels, [0, white, red, red, blue, black])
        let clockwise = image.rotated(quarterTurns: 1)
        XCTAssertEqual(clockwise.width, 2)
        XCTAssertEqual(clockwise.height, 3)
        XCTAssertEqual(clockwise.pixels, [0, red, white, blue, red, black])
        XCTAssertEqual(clockwise.rotated(quarterTurns: -1), image)
        XCTAssertEqual(image.rotated(quarterTurns: 2).pixels, Array(image.pixels.reversed()))
        XCTAssertEqual(image.rotated(quarterTurns: 3), image.rotated(quarterTurns: -1))
        XCTAssertEqual(image.resized(width: 2, height: 3, color: black).pixels, [red, blue, 0, white, black, black])
        let doubled = image.stretched(width: 6, height: 4)
        XCTAssertEqual(Array(doubled.pixels.prefix(6)), [red, red, blue, blue, black, black])
        XCTAssertEqual(doubled.stretched(width: 3, height: 2), image)
        image.invert()
        XCTAssertEqual(image[0, 0], 0xFF00FFFF)
        XCTAssertEqual(image[0, 1], 0)
        XCTAssertEqual(image[1, 1], black)
    }

    func testSkewDimensionsAndDirection() throws {
        var image = Bitmap(width: 100, height: 80)
        image[0, 0] = red
        image[99, 0] = blue
        image[0, 79] = black
        let horizontal = try XCTUnwrap(image.skewed(horizontal: 45, vertical: 0, color: 0))
        XCTAssertEqual(horizontal.width, 180)
        XCTAssertEqual(horizontal.height, 80)
        XCTAssertEqual(horizontal[80, 0], red)
        XCTAssertEqual(horizontal[0, 79], black)
        XCTAssertEqual(horizontal[0, 0], 0)
        let vertical = try XCTUnwrap(image.skewed(horizontal: 0, vertical: 45))
        XCTAssertEqual(vertical.width, 100)
        XCTAssertEqual(vertical.height, 180)
        XCTAssertEqual(vertical[0, 100], red)
        XCTAssertEqual(vertical[99, 0], blue)
        XCTAssertNil(image.skewed(horizontal: -90, vertical: 0))
        XCTAssertNil(image.skewed(horizontal: 89, vertical: 89))
    }
}
