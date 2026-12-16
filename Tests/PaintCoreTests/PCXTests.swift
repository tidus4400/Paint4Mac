import Foundation
import XCTest
import PaintCore

final class PCXTests: XCTestCase {
    // All fixtures are assembled here from independently chosen pixels and packets.
    private func header(_ width: Int, _ height: Int, bits: UInt8, planes: UInt8 = 1,
                        stride: Int, compressed: Bool = true, x: Int = 0, y: Int = 0) -> Data {
        var data = Data(repeating: 0, count: 128)
        func word(_ value: Int, at i: Int) {
            data[i] = UInt8(truncatingIfNeeded: value)
            data[i + 1] = UInt8(value >> 8)
        }
        data[0] = 0x0a
        data[1] = 5
        data[2] = compressed ? 1 : 0
        data[3] = bits
        word(x, at: 4)
        word(y, at: 6)
        word(x + width - 1, at: 8)
        word(y + height - 1, at: 10)
        data[65] = planes
        word(stride, at: 66)
        data[68] = 1
        for i in 0..<16 {
            data[16 + i * 3] = UInt8(i)
            data[17 + i * 3] = 0x23
            data[18 + i * 3] = 0x42
        }
        return data
    }

    private var trailer: Data {
        var palette = Data([0x0c])
        for i in 0...255 { palette.append(contentsOf: [0x12, UInt8(i), 0x34]) }
        return palette
    }

    func testMonoBitsCrossByteBoundariesAndIgnorePlanePadding() throws {
        let start = header(10, 2, bits: 1, stride: 4, x: 510, y: 765)
        let rows = Data([0x81, 0x40, 0xc2, 0, 0xc1, 0xc0, 0x80, 0xc2, 0xff])
        let image = try XCTUnwrap(Bitmap(pcx: start + rows))
        XCTAssertEqual(image.width, 10)
        XCTAssertEqual(image.height, 2)
        for i in 0..<20 {
            let on = [0, 7, 9, 10, 11, 18].contains(i)
            XCTAssertEqual(image.pixels[i], on ? 0xff012342 : 0xff002342)
        }
    }

    func testAbsentMonochromePaletteDefaultsToBlackAndWhite() throws {
        var start = header(3, 1, bits: 1, stride: 2)
        for i in 16..<64 { start[i] = 0 }
        let image = try XCTUnwrap(Bitmap(pcx: start + Data([0x40, 0])))
        XCTAssertEqual(image.pixels, [0xff000000, 0xffffffff, 0xff000000])
    }

    func testPlanarPaletteUsesLowBitFirstAndSkipsPaddingBetweenPlanes() throws {
        let row = Data([0x88, 1, 0x48, 2, 0x28, 3, 0x18, 4])
        for planes in 2...4 {
            let start = header(5, 1, bits: 1, planes: UInt8(planes), stride: 2)
            let image = try XCTUnwrap(Bitmap(pcx: start + row.prefix(planes * 2)))
            let mask = (1 << planes) - 1
            let expected = [1, 2, 4, 8, 15].map { 0xff002342 | (UInt32($0 & mask) << 16) }
            XCTAssertEqual(image.pixels, expected)
        }
    }

    func testVersionWithoutEmbeddedPaletteUsesDefaultEGAColors() throws {
        var start = header(3, 1, bits: 1, planes: 4, stride: 2)
        start[1] = 3
        let image = try XCTUnwrap(Bitmap(pcx: start + Data([0x80, 0, 0x40, 0, 0x20, 0, 0, 0])))
        XCTAssertEqual(image.pixels, [0xff0000aa, 0xff00aa00, 0xffaa0000])
    }

    func testPackedTwoAndFourBitIndicesStartWithMostSignificantBits() throws {
        let two = header(4, 1, bits: 2, stride: 2) + Data([0x1b, 0])
        let four = header(3, 1, bits: 4, stride: 2) + Data([0x1f, 0x40])
        XCTAssertEqual(try XCTUnwrap(Bitmap(pcx: two)).pixels, [0xff002342, 0xff012342, 0xff022342, 0xff032342])
        XCTAssertEqual(try XCTUnwrap(Bitmap(pcx: four)).pixels, [0xff012342, 0xff0f2342, 0xff042342])
    }

    func testIndexedTrailerHandlesEscapedBytesAndNonzeroDataOffset() throws {
        let start = header(3, 1, bits: 8, stride: 4)
        let file = start + Data([0, 0xc1, 0xc0, 0xc1, 0xff, 0]) + trailer
        var container = Data([1, 2, 3])
        container.append(file)
        let image = try XCTUnwrap(Bitmap(pcx: container.dropFirst(3)))
        XCTAssertEqual(image.pixels, [0xff120034, 0xff12c034, 0xff12ff34])
    }

    func testRawGrayscaleTreatsHighBytesAsLiteral() throws {
        var start = header(4, 1, bits: 8, stride: 4, compressed: false)
        start[68] = 2
        let image = try XCTUnwrap(Bitmap(pcx: start + Data([0, 127, 192, 255])))
        XCTAssertEqual(image.pixels, [0xff000000, 0xff7f7f7f, 0xffc0c0c0, 0xffffffff])
    }

    func testGrayscaleSampleAtTrailerPositionIsNotMistakenForPaletteMarker() throws {
        var start = header(770, 1, bits: 8, stride: 770, compressed: false)
        start[68] = 2
        var samples = Data(repeating: 0, count: 770)
        samples[1] = 0x0c
        let image = try XCTUnwrap(Bitmap(pcx: start + samples))
        XCTAssertEqual(image[1, 0], 0xff0c0c0c)
        XCTAssertNil(Bitmap(pcx: start + samples + trailer.dropLast()))
    }

    func testTrueColorRLEMayCrossAPlaneBoundaryWithinOneRow() throws {
        let start = header(3, 2, bits: 8, planes: 3, stride: 4)
        // The three zeroes straddle red padding and the first two green samples.
        let row = Data([0x11, 0x22, 0x33, 0xc3, 0, 0x44, 0x55, 0xc1, 0xc0, 0xc1, 0xff, 0xab, 0])
        let image = try XCTUnwrap(Bitmap(pcx: start + row + Data([0xcc, 0x6a])))
        XCTAssertEqual(image.pixels, [0xff1100c0, 0xff2200ff, 0xff3344ab, 0xff6a6a6a, 0xff6a6a6a, 0xff6a6a6a])
    }

    func testMaxPacketCountAndExactScanlineBoundary() throws {
        let start = header(63, 1, bits: 8, planes: 3, stride: 64)
        let image = try XCTUnwrap(Bitmap(pcx: start + Data([0xff, 7, 0xff, 7, 0xff, 7, 0xc3, 7])))
        XCTAssertEqual(image.pixels, Array(repeating: 0xff070707, count: 63))
    }

    func testMalformedAndTruncatedPacketsCannotBorrowFromNextRowOrPalette() {
        let mono = header(8, 2, bits: 1, stride: 2)
        XCTAssertNil(Bitmap(pcx: mono + Data([0xc3, 0, 1, 2])), "Run spills into next row")
        XCTAssertNil(Bitmap(pcx: mono + Data([0xc0, 1, 0, 0, 0, 0])), "Zero-length run")
        XCTAssertNil(Bitmap(pcx: mono + Data([0, 1, 2, 0xc1])), "Missing run value")
        let indexed = header(4, 1, bits: 8, stride: 4)
        XCTAssertNil(Bitmap(pcx: indexed + Data([0, 1, 2, 0xc1]) + trailer))
        XCTAssertNil(Bitmap(pcx: indexed + Data([0, 1, 2, 3]) + trailer.dropFirst()))
        XCTAssertNil(Bitmap(pcx: indexed + Data([0, 1, 2, 3]) + trailer.dropLast()))
    }

    func testEveryTruncatedPrefixOfRawRGBIsRejected() {
        let file = header(2, 2, bits: 8, planes: 3, stride: 2, compressed: false) + Data(0..<12)
        for end in 0..<file.count { XCTAssertNil(Bitmap(pcx: file.prefix(end)), "Prefix of length \(end)") }
        XCTAssertEqual(Bitmap(pcx: file)?.pixels, [0xff000204, 0xff010305, 0xff06080a, 0xff07090b])
    }

    func testInvalidHeadersAndUnreasonableDimensionsAreRejected() {
        let start = header(3, 1, bits: 8, planes: 3, stride: 4) + Data(repeating: 0, count: 12)
        for (field, byte) in [(0, 9), (1, 127), (2, 2), (3, 0), (3, 3), (4, 4), (6, 1),
                              (65, 0), (65, 2), (65, 4), (66, 0), (66, 2)] {
            var bad = start
            bad[field] = UInt8(byte)
            XCTAssertNil(Bitmap(pcx: bad), "Field \(field) contains \(byte)")
        }
        XCTAssertNil(Bitmap(pcx: header(65536, 1, bits: 1, stride: 8192)))
        XCTAssertNil(Bitmap(pcx: header(32768, 1025, bits: 1, stride: 4096)))
        XCTAssertNil(Bitmap(pcx: header(1, 32768, bits: 8, planes: 3, stride: 65534)))
    }
}
