import PaintCore
import XCTest

final class SelectionTransformTests: XCTestCase {
    private let a: UInt32 = 0xFF010203
    private let b: UInt32 = 0xFF102030
    private let c: UInt32 = 0xFF112233
    private let d: UInt32 = 0xFF445566
    private let e: UInt32 = 0xFF778899
    private let paper: UInt32 = 0xFFEEDDCC

    private var sample: Bitmap {
        var image = Bitmap(width: 3, height: 2)
        image.pixels = [a, b, c, d, 0, e]
        return image
    }

    func testSizeLimitsOnBothAxesAndSinglePixelAccess() {
        for invalid in [Int.min, -1, 0, 32769, Int.max] {
            XCTAssertFalse(Bitmap.isValidSize(width: invalid, height: 1))
            XCTAssertFalse(Bitmap.isValidSize(width: 1, height: invalid))
        }
        XCTAssertTrue(Bitmap.isValidSize(width: 1024, height: 32768))
        XCTAssertFalse(Bitmap.isValidSize(width: 1025, height: 32768))
        var single = Bitmap(width: 1, height: 1)
        single[0, 0] = a
        single[Int.min, 0] = b
        single[0, Int.max] = b
        XCTAssertEqual(single.pixels, [a])
        XCTAssertEqual(single[0, -1], 0)
    }

    func testReversedCropIncludesBothCornersAndPadsMissingPixels() {
        XCTAssertEqual(sample.cropped(.init(2, 1), .init(2, 1)).pixels, [e])
        let crop = sample.cropped(.init(3, 2), .init(-1, -1))
        XCTAssertEqual(crop.width, 5)
        XCTAssertEqual(crop.height, 4)
        XCTAssertEqual(crop.pixels, [
            0, 0, 0, 0, 0,
            0, a, b, c, 0,
            0, d, 0, e, 0,
            0, 0, 0, 0, 0
        ])
    }

    func testClearClipsUnmaskedAndMaskedBounds() {
        var image = sample
        image.clear(.init(10, -1), .init(1, 0), color: paper)
        XCTAssertEqual(image.pixels, [a, paper, paper, d, 0, e])
        image.clear(.init(0, 0), .init(2, 1), color: c, mask: [])
        let mask: [PixelPoint] = [.init(-3, -3), .init(8, -3), .init(8, 8), .init(-3, 8)]
        image.clear(.init(-5, 0), .init(-1, 1), color: c, mask: mask)
        XCTAssertEqual(image.pixels, [a, paper, paper, d, 0, e])
        image.clear(.init(1, 1), .init(5, 4), color: c, mask: mask)
        XCTAssertEqual(image.pixels, [a, paper, paper, d, c, c])
    }

    func testOffCanvasLassoCutRestoresEverySelectedPixel() {
        var image = sample
        image[1, 1] = paper
        let original = image
        let start = PixelPoint(-2, -2), end = PixelPoint(3, 2)
        let mask: [PixelPoint] = [.init(-2, -2), .init(3, -2), .init(0, 2)]
        let selected = image.cropped(start, end, mask: mask)
        image.clear(end, start, color: 0, mask: mask)
        XCTAssertEqual(image[0, 0], 0)
        XCTAssertEqual(image[2, 1], e)
        image.paste(selected, at: start)
        XCTAssertEqual(image, original)
    }

    func testPasteClipsAtEveryEdgeAndSkipsMaskAndOptionalKey() {
        let source = sample
        for key in [nil, b, e] as [UInt32?] {
            for y in -2...3 {
                for x in -3...4 {
                    var image = Bitmap(width: 4, height: 3, color: paper)
                    image.paste(source, at: .init(x, y), transparent: key)
                    // Sample from each destination pixel, including positions outside the source.
                    for row in 0..<image.height {
                        for column in 0..<image.width {
                            let value = source[column - x, row - y]
                            let expected = value == 0 || value == key ? paper : value
                            XCTAssertEqual(image[column, row], expected, "Origin (\(x), \(y))")
                        }
                    }
                }
            }
        }
        var image = source
        image.paste(source, at: .init(Int.min, 0))
        image.paste(source, at: .init(0, Int.max))
        XCTAssertEqual(image, source)
    }

    func testOverlappingCopyReadsOriginalAndKeepsSourceValue() {
        var image = sample
        let snapshot = image
        image.paste(snapshot, at: .init(1, 0))
        XCTAssertEqual(image.pixels, [a, a, b, d, d, e])
        XCTAssertEqual(snapshot, sample)
    }

    func testLosslessTransformsAreReversibleOnMaskedPixels() {
        let image = sample
        for n in -9...9 {
            XCTAssertEqual(image.rotated(quarterTurns: n).rotated(quarterTurns: -n), image)
            XCTAssertEqual(image.rotated(quarterTurns: n), image.rotated(quarterTurns: n + 4))
        }
        XCTAssertEqual(image.rotated(quarterTurns: Int.min), image)
        XCTAssertEqual(image.rotated(quarterTurns: Int.max), image.rotated(quarterTurns: -1))
        let both = image.flipped(horizontal: true).flipped(horizontal: false)
        XCTAssertEqual(both, image.rotated(quarterTurns: 2))
        var inverted = image
        inverted.invert()
        XCTAssertEqual(inverted[0, 0], 0xFFFEFDFC)
        XCTAssertEqual(inverted[1, 1], 0)
        inverted.invert()
        XCTAssertEqual(inverted, image)
    }

    func testResizePadsAtRightAndBottomWhileStretchSamplesCenters() {
        let expanded = sample.resized(width: 4, height: 3, color: paper)
        XCTAssertEqual(expanded.pixels, [a, b, c, paper, d, 0, e, paper, paper, paper, paper, paper])
        XCTAssertEqual(expanded.resized(width: 3, height: 2), sample)
        XCTAssertEqual(sample.stretched(width: 2, height: 2).pixels, [a, c, d, e])
        XCTAssertEqual(sample.stretched(width: 5, height: 2).pixels, [a, a, b, c, c, d, d, 0, e, e])
        XCTAssertEqual(sample.stretched(width: 1, height: 1).pixels, [0])
        XCTAssertEqual(sample.stretched(width: 3, height: 2), sample)
    }

    func testSkewHandlesBothDirectionsAndSequentialAxes() throws {
        let image = sample
        XCTAssertEqual(image.skewed(horizontal: 0, vertical: 0), image)
        let negative = try XCTUnwrap(image.skewed(horizontal: -45, vertical: 0, color: paper))
        XCTAssertEqual(negative.pixels, [a, b, c, paper, paper, paper, paper, d, 0, e])
        let combined = try XCTUnwrap(image.skewed(horizontal: -45, vertical: -45, color: paper))
        XCTAssertEqual(combined, negative.skewed(horizontal: 0, vertical: -45, color: paper))
        XCTAssertEqual(combined[0, 0], a)
        XCTAssertEqual(combined[4, 6], e)
        XCTAssertEqual(combined.pixels.filter { $0 == 0 }.count, 1)
        XCTAssertNil(image.skewed(horizontal: 0, vertical: 90))
        XCTAssertNil(image.skewed(horizontal: Int.min, vertical: 0))
    }

    func testSkewPreservesSingleRowsAndColumnsAndRejectsOversize() throws {
        let row = sample.cropped(.init(0, 0), .init(2, 0))
        let horizontal = try XCTUnwrap(row.skewed(horizontal: 45, vertical: 0, color: paper))
        XCTAssertEqual(horizontal.pixels, [a, b, c, paper])
        let column = row.rotated(quarterTurns: 1)
        let vertical = try XCTUnwrap(column.skewed(horizontal: 0, vertical: 45, color: paper))
        XCTAssertEqual(vertical.pixels, [a, b, c, paper])
        let wide = Bitmap(width: 32768, height: 1)
        XCTAssertNil(wide.skewed(horizontal: 45, vertical: 0))
        XCTAssertNil(wide.skewed(horizontal: 0, vertical: 89))
    }
}
