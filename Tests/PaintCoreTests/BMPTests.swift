import CoreGraphics
import Foundation
import ImageIO
import PaintCore
import XCTest

final class BMPTests: XCTestCase {
    // Use the system decoder as an independent reader. On Intel and Apple Silicon
    // this pixel layout gives UInt32 values in the same format as Bitmap.
    private func decode(_ data: Data, width: Int, height: Int) throws -> [UInt32] {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, width)
        XCTAssertEqual(image.height, height)
        let rgb = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        var pixels = [UInt32](repeating: 0, count: width * height)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: rgb, bitmapInfo: info
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }

    func testHeadersAndOddWidthRoundTrip() throws {
        for depth in BMPDepth.allCases {
            var bitmap = Bitmap(width: 11, height: 2, color: 0xFF000000)
            bitmap[0, 0] = 0xFFFFFFFF
            bitmap[7, 0] = 0xFFFFFFFF
            bitmap[9, 0] = 0xFFFFFFFF
            if depth != .monochrome {
                bitmap[1, 0] = 0xFF174FA2
                bitmap[10, 1] = 0xFF017302
            }
            let data = bitmap.bmpData(depth: depth)
            func field(_ start: Int, _ count: Int = 4) -> Int {
                data[start..<(start + count)].reversed().reduce(0) { ($0 << 8) | Int($1) }
            }
            let paletteSize = depth == .trueColor ? 0 : 1 << depth.rawValue
            let offset = 54 + 4 * paletteSize
            let stride: Int
            switch depth {
            case .monochrome: stride = 4
            case .sixteen: stride = 8
            case .indexed: stride = 12
            case .trueColor: stride = 36
            }
            XCTAssertEqual(data.count, offset + stride * 2)
            XCTAssertEqual(field(0, 2), 0x4D42)
            XCTAssertEqual(field(2), data.count)
            XCTAssertEqual(field(10), offset)
            XCTAssertEqual(field(14), 40)
            XCTAssertEqual(field(18), 11)
            XCTAssertEqual(field(22), 2)
            XCTAssertEqual(field(26, 2), 1)
            XCTAssertEqual(field(28, 2), depth.rawValue)
            XCTAssertEqual(field(30), 0)
            XCTAssertEqual(field(34), stride * 2)
            XCTAssertEqual(field(46), paletteSize)
            if depth == .monochrome {
                XCTAssertEqual(Array(data.suffix(8)), [0, 0, 0, 0, 0x81, 0x40, 0, 0])
            }
            XCTAssertEqual(try decode(data, width: 11, height: 2), bitmap.pixels, "\(depth)")
        }
    }

    func testDefaultStoresBottomRowFirstInBGRWithPadding() {
        var bitmap = Bitmap(width: 1, height: 2)
        bitmap[0, 0] = 0xFF123456
        bitmap[0, 1] = 0xFFABCDEF
        XCTAssertEqual(Array(bitmap.bmpData().suffix(8)), [0xEF, 0xCD, 0xAB, 0, 0x56, 0x34, 0x12, 0])
    }

    func testFullPalettesPreserveCustomColorsAndRepeatedIndices() throws {
        for depth in [BMPDepth.sixteen, .indexed] {
            let count = 1 << depth.rawValue
            var bitmap = Bitmap(width: count + 1, height: 1)
            for x in 0...count { bitmap[x, 0] = 0xFF307300 | UInt32(x % count) }
            let data = bitmap.bmpData(depth: depth)
            XCTAssertEqual(try decode(data, width: count + 1, height: 1), bitmap.pixels)
        }
    }

    func testOversubscribedPalettesReduceColorAndRetainPrimaries() throws {
        var bitmap = Bitmap(width: 259, height: 1)
        for i in 0..<256 { bitmap[i, 0] = 0xFF000000 | (UInt32(i) * 0x010101) }
        bitmap[256, 0] = 0xFFFF0000
        bitmap[257, 0] = 0xFF00FF00
        bitmap[258, 0] = 0xFF0000FF
        for depth in [BMPDepth.sixteen, .indexed] {
            let data = bitmap.bmpData(depth: depth)
            let colors = try decode(data, width: 259, height: 1)
            XCTAssertLessThanOrEqual(Set(colors).count, 1 << depth.rawValue)
            XCTAssertEqual(colors.first, 0xFF000000)
            XCTAssertEqual(colors.suffix(4), bitmap.pixels.suffix(4))
        }
        let mono = try decode(bitmap.bmpData(depth: .monochrome), width: 259, height: 1)
        XCTAssertEqual(mono[127], 0xFF000000)
        XCTAssertEqual(mono[128], 0xFFFFFFFF)
        XCTAssertEqual(Array(mono.suffix(3)), [0xFF000000, 0xFFFFFFFF, 0xFF000000])
    }
}
