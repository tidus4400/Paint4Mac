import Foundation

public enum BMPDepth: Int, CaseIterable {
    case monochrome = 1, sixteen = 4, indexed = 8, trueColor = 24
}

public extension Bitmap {
    /// An uncompressed, bottom-up Windows bitmap. The canvas is opaque.
    func bmpData(depth: BMPDepth = .trueColor) -> Data {
        let bits = depth.rawValue
        let stride = ((width * bits + 31) / 32) * 4
        let palette = BMPPalette(depth: depth, pixels: pixels)
        let offset = 14 + 40 + palette.colors.count * 4
        let length = offset + stride * height
        precondition(length <= Int(UInt32.max), "Image exceeds the BMP file size limit")

        // Zero initialization also supplies reserved fields, BI_RGB, and row padding.
        var data = Data(count: length)
        data.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            func put(_ value: Int, at start: Int, count: Int = 4) {
                for i in 0..<count {
                    bytes[start + i] = UInt8(truncatingIfNeeded: value >> (8 * i))
                }
            }

            put(0x4D42, at: 0, count: 2)
            put(length, at: 2)
            put(offset, at: 10)
            put(40, at: 14)
            put(width, at: 18)
            put(height, at: 22)
            put(1, at: 26, count: 2)
            put(bits, at: 28, count: 2)
            put(stride * height, at: 34)
            put(palette.colors.count, at: 46)
            for (index, color) in palette.colors.enumerated() {
                put(Int(color), at: 54 + index * 4, count: 3)
            }

            for y in 0..<height {
                let row = offset + (height - 1 - y) * stride
                for x in 0..<width {
                    let color = pixels[y * width + x] & 0xFFFFFF
                    if depth == .trueColor {
                        put(Int(color), at: row + 3 * x, count: 3)
                    } else {
                        // Each row starts at the most significant bit of its first byte.
                        let bit = x * bits
                        bytes[row + bit / 8] |= palette.index(of: color) << (8 - bits - bit % 8)
                    }
                }
            }
        }
        return data
    }
}

private struct BMPPalette {
    let colors: [UInt32]
    private var exact: [UInt32: UInt8]?

    init(depth: BMPDepth, pixels: [UInt32]) {
        switch depth {
        case .trueColor:
            colors = []
            return
        case .monochrome:
            colors = [0, 0xFFFFFF]
            return
        case .sixteen, .indexed:
            break
        }

        // Retain every color in order of first use whenever the palette can hold it.
        let capacity = 1 << depth.rawValue
        var entries = [UInt32](repeating: 0, count: capacity)
        var indices: [UInt32: UInt8] = [:]
        for pixel in pixels {
            let rgb = pixel & 0xFFFFFF
            if indices[rgb] != nil { continue }
            if indices.count == capacity {
                colors = depth == .sixteen ? Self.basic : Self.cube
                return
            }
            entries[indices.count] = rgb
            indices[rgb] = UInt8(indices.count)
        }
        colors = entries
        exact = indices
    }

    private static let basic: [UInt32] = [
        0x000000, 0x800000, 0x008000, 0x808000, 0x000080, 0x800080, 0x008080, 0xC0C0C0,
        0x808080, 0xFF0000, 0x00FF00, 0xFFFF00, 0x0000FF, 0xFF00FF, 0x00FFFF, 0xFFFFFF
    ]

    // A six-level RGB cube plus forty additional shades of gray.
    private static let cube: [UInt32] = {
        var entries: [UInt32] = []
        for red in 0..<6 {
            for green in 0..<6 {
                for blue in 0..<6 {
                    entries.append(UInt32(red * 65536 + green * 256 + blue) * 51)
                }
            }
        }
        for i in 1...40 {
            entries.append(UInt32((i * 255 + 20) / 41) * 0x010101)
        }
        return entries
    }()

    func index(of rgb: UInt32) -> UInt8 {
        if let index = exact?[rgb] { return index }
        let r = Int(rgb >> 16)
        let g = Int(rgb >> 8 & 255)
        let b = Int(rgb & 255)
        if colors.count == 2 {
            return 299 * r + 587 * g + 114 * b >= 128_000 ? 1 : 0
        }

        func distance(_ index: Int) -> Int {
            let entry = colors[index]
            let dr = r - Int(entry >> 16)
            let dg = g - Int(entry >> 8 & 255)
            let db = b - Int(entry & 255)
            return dr * dr + dg * dg + db * db
        }

        if colors.count == 16 {
            var best = 0
            for i in 1..<16 where distance(i) < distance(best) { best = i }
            return UInt8(best)
        }
        // Only the nearest point in the cube and on the gray ramp can win.
        let cubeIndex = ((r + 25) / 51 * 6 + (g + 25) / 51) * 6 + (b + 25) / 51
        // Compare both neighbors of the mean. Rounding the ramp to byte values
        // moves its midpoints, so rounding the mean to one index can miss a shade.
        let lower = 215 + (r + g + b) * 41 / 765
        var best = cubeIndex
        for index in lower...lower + 1 where colors.indices.contains(index) && index >= 216 {
            if distance(index) < distance(best) { best = index }
        }
        return UInt8(best)
    }
}
