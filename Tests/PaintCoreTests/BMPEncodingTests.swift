import Foundation
import PaintCore
import XCTest

final class BMPEncodingTests: XCTestCase {
    // At the edges of a row, check both unused bits in the last byte and whole
    // padding bytes. Each sample has an all-black top row and all-white bottom row.
    func testRowsOnEitherSideOfPackingBoundaries() {
        for depth in BMPDepth.allCases {
            for width in 1...35 {
                var image = Bitmap(width: width, height: 2)
                for x in 0..<width { image[x, 0] = 0xFF000000 }
                let data = image.bmpData(depth: depth)
                let offset = depth == .trueColor ? 54 : 54 + 4 * (1 << depth.rawValue)
                let row: [UInt8]
                switch depth {
                case .monochrome:
                    let tail = width % 8 == 0 ? [] : [UInt8.max << (8 - width % 8)]
                    row = Array(repeating: 0xFF, count: width / 8) + tail
                case .sixteen:
                    row = Array(repeating: 0x11, count: width / 2) + (width.isMultiple(of: 2) ? [] : [0x10])
                case .indexed:
                    row = Array(repeating: 1, count: width)
                case .trueColor:
                    row = Array(repeating: 0xFF, count: width * 3)
                }
                let padded = ((row.count + 3) / 4) * 4
                let expected = row + Array(repeating: UInt8(0), count: padded * 2 - row.count)
                XCTAssertEqual(Array(data.dropFirst(offset)), expected, "Depth \(depth), width \(width)")
            }
        }
    }

    func testPaletteEntriesAreBGRWithReservedBytesAndUnusedSlotsZeroed() {
        var image = Bitmap(width: 4, height: 1)
        image.pixels = [0xFF102030, 0xFFAABBCC, 0xFF102030, 0xFF123456]
        for depth in [BMPDepth.sixteen, .indexed] {
            let data = image.bmpData(depth: depth)
            let end = 54 + 4 * (1 << depth.rawValue)
            XCTAssertEqual(Array(data[54..<66]), [0x30, 0x20, 0x10, 0, 0xCC, 0xBB, 0xAA, 0, 0x56, 0x34, 0x12, 0])
            XCTAssertTrue(data[66..<end].allSatisfy { $0 == 0 })
            let packed: [UInt8] = depth == .sixteen ? [0x01, 0x02, 0, 0] : [0, 1, 0, 2]
            XCTAssertEqual(Array(data.suffix(4)), packed)
        }
    }

    func testMonochromeThresholdOnColoredPixels() {
        var image = Bitmap(width: 6, height: 1)
        // The first pair falls just below and above the same brightness as 50% gray.
        image.pixels = [0xFFFF5800, 0xFFFF5900, 0xFF7F7F7F, 0xFF808080, 0xFF0000FF, 0xFFFFFF00]
        let data = image.bmpData(depth: .monochrome)
        XCTAssertEqual(Array(data.suffix(4)), [0b01010100, 0, 0, 0])
    }

    func testReducedColorsChooseNearestActualPaletteEntry() {
        // More than 256 colors forces both fixed palettes. Include colors close
        // to boundaries between adjacent rounded shades on the gray ramp.
        let samples: [UInt32] = [
            0xFF2E2F2F, 0xFF252F38, 0xFFCCCCCB, 0xFF191919, 0xFF1A1A1A, 0xFF808080,
            0xFFFF4900, 0xFF00A7FF, 0xFFB63F83, 0xFF000000, 0xFFFFFFFF
        ]
        var image = Bitmap(width: 256 + samples.count, height: 1)
        for i in 0..<256 { image[i, 0] = 0xFF004000 | UInt32(i) }
        for (i, sample) in samples.enumerated() { image[256 + i, 0] = sample }

        for depth in [BMPDepth.sixteen, .indexed] {
            let data = image.bmpData(depth: depth)
            let count = 1 << depth.rawValue
            let row = 54 + 4 * count
            let palette = (0..<count).map { index -> (Int, Int, Int) in
                let start = 54 + 4 * index
                return (Int(data[start + 2]), Int(data[start + 1]), Int(data[start]))
            }
            for (i, pixel) in samples.enumerated() {
                let x = 256 + i
                let r = Int(pixel >> 16 & 255), g = Int(pixel >> 8 & 255), b = Int(pixel & 255)
                let byte = Int(data[row + (depth == .indexed ? x : x / 2)])
                let index = depth == .indexed ? byte : (x.isMultiple(of: 2) ? byte >> 4 : byte & 15)
                // Exhaustively search the encoded palette independently of the writer.
                func distance(_ entry: (Int, Int, Int)) -> Int {
                    let dr = r - entry.0, dg = g - entry.1, db = b - entry.2
                    return dr * dr + dg * dg + db * db
                }
                let chosen = distance(palette[index])
                XCTAssertTrue(palette.allSatisfy { distance($0) >= chosen },
                              "A closer color exists for RGB(\(r), \(g), \(b)) in \(depth).")
            }
        }
    }
}
