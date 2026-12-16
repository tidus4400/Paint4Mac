import Foundation

public extension Bitmap {
    /// Decode one PCX bitmap. See the ZSoft PCX file format manual for field layout.
    /// https://techheap.packetizer.com/compression/graphics/pcxfmt.html
    init?(pcx data: Data) {
        guard let result = data.withUnsafeBytes({ bytes -> Bitmap? in
            guard var decoder = PCXDecoder(bytes) else { return nil }
            return decoder.decode()
        }) else { return nil }
        self = result
    }
}

/// The source buffer is borrowed only within Data.withUnsafeBytes. All offsets are
/// relative to the beginning of that buffer, including for slices of a larger file.
private struct PCXDecoder {
    private let bytes: UnsafeRawBufferPointer
    private let width, height, bits, planes, stride, imageEnd: Int
    private let compressed: Bool
    private let palette: [UInt32]?
    private var cursor = 128

    init?(_ bytes: UnsafeRawBufferPointer) {
        guard bytes.count >= 128, bytes[0] == 0x0a, [0, 2, 3, 4, 5].contains(bytes[1]),
              bytes[2] <= 1 else { return nil }
        func word(_ i: Int) -> Int { Int(bytes[i]) | (Int(bytes[i + 1]) << 8) }
        func rgb(_ i: Int) -> UInt32 {
            0xff000000 | (UInt32(bytes[i]) << 16) | (UInt32(bytes[i + 1]) << 8) | UInt32(bytes[i + 2])
        }

        self.bytes = bytes
        compressed = bytes[2] == 1
        width = word(8) - word(4) + 1
        height = word(10) - word(6) + 1
        bits = Int(bytes[3])
        planes = Int(bytes[65])
        stride = word(66)
        guard Bitmap.isValidSize(width: width, height: height),
              stride >= (width * bits + 7) / 8 else { return nil }

        // A run packs up to 63 samples into two bytes. Reject impossible input
        // sizes and excessive padding before allocating the destination bitmap.
        let rowLength = planes * stride
        let minBytes = compressed ? 2 * (rowLength / 63) + min(2, rowLength % 63) : rowLength
        guard rowLength * height <= 128 * 1024 * 1024,
              minBytes * height <= bytes.count - cursor else { return nil }

        var end = bytes.count
        switch (bits, planes) {
        case (8, 3):
            palette = nil
        case (8, 1):
            // Exclude the full palette and its marker from the compressed stream.
            if end >= 128 + minBytes * height + 769, bytes[end - 769] == 0x0c {
                end -= 769
                palette = (0..<256).map { rgb(end + 1 + 3 * $0) }
            } else if word(68) == 2 {
                palette = (0..<256).map { 0xff000000 | (UInt32($0) * 0x010101) }
            } else {
                return nil
            }
        case (1, 1...4), (2, 1), (4, 1):
            let count = 1 << (bits * planes)
            let colors = (0..<count).map { rgb(16 + 3 * $0) }
            let noPalette = bytes[1] == 0 || bytes[1] == 3
            if count == 2 && (noPalette || colors[0] == colors[1]) {
                palette = [0xff000000, 0xffffffff]
            } else {
                palette = noPalette ? Self.legacyColors : colors
            }
        default:
            return nil
        }
        imageEnd = end
    }

    /// The original 16-color EGA defaults for versions lacking an RGB table.
    private static let legacyColors: [UInt32] = [
        0xff000000, 0xff0000aa, 0xff00aa00, 0xff00aaaa, 0xffaa0000, 0xffaa00aa, 0xffaa5500, 0xffaaaaaa,
        0xff555555, 0xff5555ff, 0xff55ff55, 0xff55ffff, 0xffff5555, 0xffff55ff, 0xffffff55, 0xffffffff
    ]

    mutating func decode() -> Bitmap? {
        var bitmap = Bitmap(width: width, height: height)
        var row = [UInt8](repeating: 0, count: planes * stride)
        for y in 0..<height {
            guard readRow(into: &row) else { return nil }
            for x in 0..<width {
                let color: UInt32
                if let palette {
                    let index: Int
                    switch bits {
                    case 8:
                        index = Int(row[x])
                    case 1:
                        let mask = UInt8(0x80) >> (x % 8)
                        var value = 0
                        for plane in 0..<planes where row[plane * stride + x / 8] & mask != 0 {
                            value |= 1 << plane
                        }
                        index = value
                    default:
                        let shift = 8 - bits - (x * bits) % 8
                        index = (Int(row[x * bits / 8]) >> shift) & ((1 << bits) - 1)
                    }
                    color = palette[index]
                } else {
                    let r = UInt32(row[x]), g = UInt32(row[stride + x]), b = UInt32(row[2 * stride + x])
                    color = 0xff000000 | (r << 16) | (g << 8) | b
                }
                bitmap.pixels[y * width + x] = color
            }
        }
        // Grayscale without a palette must end at the last row. A partial
        // palette must not quietly turn a damaged color image into grayscale.
        if bits == 8 && planes == 1 && imageEnd == bytes.count && cursor != imageEnd { return nil }
        return bitmap
    }

    /// A packet may span planes within one row, but cannot extend into the next row.
    private mutating func readRow(into row: inout [UInt8]) -> Bool {
        var position = 0
        while position < row.count {
            guard cursor < imageEnd else { return false }
            let code = bytes[cursor]
            cursor += 1
            if compressed && code >= 0xc0 {
                let length = Int(code & 0x3f)
                guard length > 0, length <= row.count - position, cursor < imageEnd else { return false }
                let value = bytes[cursor]
                cursor += 1
                for i in position..<(position + length) { row[i] = value }
                position += length
            } else {
                row[position] = code
                position += 1
            }
        }
        return true
    }
}
