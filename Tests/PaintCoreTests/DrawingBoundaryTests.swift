import PaintCore
import XCTest

final class DrawingBoundaryTests: XCTestCase {
    private let ink: UInt32 = 0xFF112233
    private let fill: UInt32 = 0xFFABCDEF
    private let white: UInt32 = 0xFFFFFFFF

    func testBrushClippingMatchesDrawingOnLargerCanvas() {
        let segments: [(PixelPoint, PixelPoint)] = [
            (.init(-5, -2), .init(13, 7)), (.init(13, -3), .init(-5, 6)),
            (.init(0, -6), .init(8, 12)), (.init(9, -6), .init(-1, 12)),
            (.init(-3, 0), .init(-3, 6)), (.init(0, 7), .init(8, 7))
        ]
        for tip in BrushTip.allCases {
            for (a, b) in segments {
                var image = Bitmap(width: 9, height: 7)
                var large = Bitmap(width: 29, height: 27)
                image.line(a, b, color: ink, size: 4, tip: tip)
                large.line(.init(b.x + 10, b.y + 10), .init(a.x + 10, a.y + 10),
                           color: ink, size: 4, tip: tip)
                XCTAssertEqual(image, large.cropped(.init(10, 10), .init(18, 16)), "\(tip) \(a) \(b)")
            }
        }
    }

    func testDiagonalNibBridgesOpposingSlope() {
        for tip in [BrushTip.slash, .backslash] {
            var image = Bitmap(width: 9, height: 9)
            let start = PixelPoint(1, tip == .slash ? 1 : 7)
            let end = PixelPoint(7, tip == .slash ? 7 : 1)
            image.line(start, end, color: ink, size: 3, tip: tip)
            for x in 2...6 {
                let y = tip == .slash ? x : 8 - x
                for offset in -1...1 { XCTAssertEqual(image[x, y + offset], ink) }
            }
        }
    }

    func testBrushSizeLimitsAndSinglePixelReplacement() {
        var image = Bitmap(width: 259, height: 1)
        let center = PixelPoint(129, 0)
        image.line(center, center, color: ink, size: Int.max, tip: .square)
        XCTAssertEqual(image.pixels.filter { $0 == ink }.count, 256)
        image.line(.init(0, 0), .init(3, 0), color: fill, size: 0, replacing: ink)
        XCTAssertEqual(Array(image.pixels.prefix(5)), [white, fill, fill, fill, ink])
        image.line(.init(1000, 0), .init(2000, 0), color: white)
        XCTAssertEqual(image.pixels.filter { $0 == fill }.count, 3)
    }

    func testSprayWithNoDotsAndCollapsedRadius() {
        var image = Bitmap(width: 3, height: 1)
        image.spray(at: .init(0, 0), color: ink, radius: 0, count: 0)
        image.spray(at: .init(1, 0), color: ink, radius: -1)
        image.spray(at: .init(2, 0), color: fill, radius: 0, count: 1)
        image.spray(at: .init(50, 50), color: white, radius: 5)
        XCTAssertEqual(image.pixels, [white, ink, fill])
    }

    func testAllThreeByThreeFloodFillPatterns() {
        // An independent four-neighbor walk checks every possible binary
        // barrier pattern, including disconnected runs and shared neighbors.
        for pattern in 0..<512 {
            var image = Bitmap(width: 3, height: 3)
            for i in 0..<9 where pattern & (1 << i) != 0 { image.pixels[i] = ink }
            for seed in 0..<9 {
                let target = image.pixels[seed]
                var expected = image.pixels
                var stack = [seed]
                while let i = stack.popLast() {
                    guard expected[i] == target else { continue }
                    expected[i] = fill
                    if i % 3 > 0 { stack.append(i - 1) }
                    if i % 3 < 2 { stack.append(i + 1) }
                    if i >= 3 { stack.append(i - 3) }
                    if i < 6 { stack.append(i + 3) }
                }
                var painted = image
                painted.floodFill(at: .init(seed % 3, seed / 3), color: fill)
                XCTAssertEqual(painted.pixels, expected, "Pattern \(pattern), seed \(seed)")
            }
        }
    }

    func testDegenerateAndStraightCurves() {
        let p = PixelPoint(4, 4)
        var image = Bitmap(width: 9, height: 9)
        image.curve(p, p, control: p, control2: p, color: ink, size: 3)
        var expected = Bitmap(width: 9, height: 9)
        expected.line(p, p, color: ink, size: 3, tip: .square)
        XCTAssertEqual(image, expected)
        let a = PixelPoint(-8, 0), b = PixelPoint(12, 0)
        image.curve(a, b, control: .init(6, 0), color: fill)
        expected.line(a, b, color: fill)
        XCTAssertEqual(image, expected)
    }

    func testFlatShapesAndOversizedBordersStayWithinBounds() {
        var image = Bitmap(width: 5, height: 4)
        image.ellipse(.init(3, 1), .init(1, 1), color: ink, fill: fill)
        image.rectangle(.init(1, 2), .init(3, 2), color: ink, size: 50, fill: fill, radius: 50)
        image.ellipse(.init(4, 1), .init(4, 2), color: ink)
        image.rectangle(.init(20, 20), .init(22, 30), color: fill)
        image.ellipse(.init(-5, -6), .init(-1, -1), color: fill)
        XCTAssertEqual(image.pixels, [
            white, white, white, white, white,
            white, ink, ink, ink, ink,
            white, ink, ink, ink, ink,
            white, white, white, white, white
        ])
    }

    func testFilledAndRoundedShapesPreserveSymmetryAndInterior() {
        for ellipse in [false, true] {
            var image = Bitmap(width: 18, height: 11)
            let a = PixelPoint(0, 0), b = PixelPoint(17, 10)
            if ellipse {
                image.ellipse(b, a, color: ink, size: 2, fill: fill)
            } else {
                image.rectangle(a, b, color: ink, size: 2, fill: fill, radius: 4)
            }
            XCTAssertEqual(image, image.flipped(horizontal: true))
            XCTAssertEqual(image, image.flipped(horizontal: false))
            XCTAssertEqual(image[0, 0], white)
            XCTAssertEqual(image[9, 0], ink)
            XCTAssertEqual(image[9, 1], ink)
            XCTAssertEqual(image[9, 2], fill)
            XCTAssertEqual(image[9, 5], fill)
        }
    }

    func testClippingWhenOnlyAnEmptyCornerIntersectsCanvas() {
        var image = Bitmap(width: 4, height: 4)
        image.ellipse(.init(3, 3), .init(15, 15), color: ink, fill: fill)
        image.polygon([.init(3, 10), .init(10, 3), .init(10, 10)], color: ink, fill: fill)
        XCTAssertEqual(image, Bitmap(width: 4, height: 4))
    }

    func testPolygonWithFewerThanThreeDistinctPoints() {
        var image = Bitmap(width: 4, height: 1)
        image.polygon([], color: ink, fill: fill)
        image.polygon([.init(1, 0)], color: ink, fill: fill)
        XCTAssertEqual(image.pixels, [white, ink, white, white])
        image.polygon([.init(1, 0), .init(3, 0)], color: ink, fill: fill)
        XCTAssertEqual(image.pixels, [white, ink, ink, ink])
    }

    func testPolygonCrossingsClipAndRetainInteriorHole() {
        // The contour travels around the outer box and back along a bridge
        // after tracing the inner one. The repeated bridge has zero area.
        let points: [PixelPoint] = [
            .init(-2, -2), .init(10, -2), .init(10, 10), .init(-2, 10), .init(-2, -2),
            .init(2, 2), .init(6, 2), .init(6, 6), .init(2, 6), .init(2, 2)
        ]
        var image = Bitmap(width: 9, height: 9)
        image.polygon(points, color: ink, fill: fill)
        XCTAssertEqual(image[4, 4], white)
        XCTAssertEqual(image[2, 4], ink)
        XCTAssertEqual(image[1, 4], fill)
        XCTAssertEqual(image[8, 8], fill)
        var reversed = Bitmap(width: 9, height: 9)
        reversed.polygon(points.reversed(), color: ink, fill: fill)
        XCTAssertEqual(image, reversed)
    }
}
