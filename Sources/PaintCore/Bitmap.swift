import Foundation

public struct PixelPoint: Hashable, Sendable {
    public var x: Int
    public var y: Int

    public init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }
}

/// Pixels are in row-major order, with (0, 0) in the upper left.
/// Canvas colors are 0xFFRRGGBB. Selections reserve zero for masked-out pixels.
public struct Bitmap: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt32]

    public static func isValidSize(width: Int, height: Int) -> Bool {
        (1...32768).contains(width) && (1...32768).contains(height) && width * height <= 32 * 1024 * 1024
    }

    /// Check untrusted dimensions with isValidSize(width:height:) first.
    public init(width: Int, height: Int, color: UInt32 = 0xFFFFFFFF) {
        precondition(Self.isValidSize(width: width, height: height))
        self.width = width
        self.height = height
        pixels = Array(repeating: color, count: width * height)
    }

    public subscript(_ x: Int, _ y: Int) -> UInt32 {
        get {
            guard x >= 0, x < width, y >= 0, y < height else { return 0 }
            return pixels[y * width + x]
        }
        set {
            guard x >= 0, x < width, y >= 0, y < height else { return }
            pixels[y * width + x] = newValue
        }
    }

    public mutating func invert() {
        for index in pixels.indices where pixels[index] != 0 {
            pixels[index] ^= 0x00FFFFFF
        }
    }

    /// Include both endpoints. Mask vertices are in canvas coordinates.
    /// The requested width and height must be valid bitmap dimensions.
    public func cropped(_ a: PixelPoint, _ b: PixelPoint, mask: [PixelPoint]? = nil) -> Bitmap {
        let x = min(a.x, b.x), y = min(a.y, b.y)
        var result = Bitmap(width: abs(b.x - a.x) + 1, height: abs(b.y - a.y) + 1, color: mask == nil ? .max : 0)
        if let mask {
            result.polygon(mask.map { PixelPoint($0.x - x, $0.y - y) }, color: .max, fill: .max)
        }
        for row in 0..<result.height {
            for column in 0..<result.width where result[column, row] != 0 {
                result[column, row] = self[x + column, y + row]
            }
        }
        return result
    }

    public mutating func clear(_ a: PixelPoint, _ b: PixelPoint, color: UInt32, mask: [PixelPoint]? = nil) {
        guard let mask else {
            rectangle(a, b, color: color, fill: color)
            return
        }
        let x = max(0, min(a.x, b.x)), y = max(0, min(a.y, b.y))
        let right = min(width - 1, max(a.x, b.x)), bottom = min(height - 1, max(a.y, b.y))
        guard x <= right, y <= bottom else { return }
        var stencil = Bitmap(width: right - x + 1, height: bottom - y + 1, color: 0)
        stencil.polygon(mask.map { PixelPoint($0.x - x, $0.y - y) }, color: .max, fill: .max)
        for row in 0..<stencil.height {
            for column in 0..<stencil.width where stencil[column, row] != 0 {
                self[x + column, y + row] = color
            }
        }
    }

    /// Masked pixels are always skipped. A second color may be ignored for a transparent paste.
    public mutating func paste(_ source: Bitmap, at origin: PixelPoint, transparent: UInt32? = nil) {
        guard origin.x < width, origin.y < height, origin.x > -source.width, origin.y > -source.height else { return }
        let columns = max(0, -origin.x)..<min(source.width, width - origin.x)
        for y in max(0, -origin.y)..<min(source.height, height - origin.y) {
            for x in columns {
                let value = source[x, y]
                if value != 0 && value != transparent {
                    self[origin.x + x, origin.y + y] = value
                }
            }
        }
    }

    public func flipped(horizontal: Bool) -> Bitmap {
        var result = Bitmap(width: width, height: height)
        for y in 0..<height {
            for x in 0..<width {
                result[horizontal ? width - 1 - x : x, horizontal ? y : height - 1 - y] = self[x, y]
            }
        }
        return result
    }

    /// Positive quarter turns go clockwise.
    public func rotated(quarterTurns: Int) -> Bitmap {
        let steps = ((quarterTurns % 4) + 4) % 4
        if steps == 0 { return self }
        if steps == 2 {
            var result = self
            result.pixels.reverse()
            return result
        }
        var result = Bitmap(width: height, height: width)
        for y in 0..<height {
            for x in 0..<width {
                if steps == 1 { result[height - 1 - y, x] = self[x, y] }
                else { result[y, width - 1 - x] = self[x, y] }
            }
        }
        return result
    }

    /// Grow or crop the canvas, anchoring the original image at the upper left.
    public func resized(width: Int, height: Int, color: UInt32 = 0xFFFFFFFF) -> Bitmap {
        var result = Bitmap(width: width, height: height, color: color)
        let count = min(self.width, width)
        for y in 0..<min(self.height, height) {
            let from = y * self.width, to = y * width
            result.pixels[to..<(to + count)] = pixels[from..<(from + count)]
        }
        return result
    }

    /// Sample at pixel centers to keep both sides of the scaled image aligned.
    public func stretched(width: Int, height: Int) -> Bitmap {
        var result = Bitmap(width: width, height: height)
        for y in 0..<height {
            let row = (2 * y + 1) * self.height / (2 * height)
            for x in 0..<width {
                result[x, y] = self[(2 * x + 1) * self.width / (2 * width), row]
            }
        }
        return result
    }

    /// Apply a horizontal shear followed by a vertical one, in degrees.
    /// Each row or column shifts by a whole number of pixels, preserving hard edges.
    public func skewed(horizontal: Int, vertical: Int, color: UInt32 = 0xFFFFFFFF) -> Bitmap? {
        guard (-89...89).contains(horizontal), (-89...89).contains(vertical) else { return nil }
        if horizontal == 0 && vertical == 0 { return self }
        let dx = tan(Double(abs(horizontal)) * .pi / 180)
        let dy = tan(Double(abs(vertical)) * .pi / 180)
        let extraWidth = Int((dx * Double(height)).rounded())
        let newWidth = width + extraWidth
        let extraHeight = Int((dy * Double(newWidth)).rounded())
        let newHeight = height + extraHeight
        guard Self.isValidSize(width: newWidth, height: newHeight) else { return nil }
        var result = Bitmap(width: newWidth, height: newHeight, color: color)
        func shift(_ index: Int, extent: Int, extra: Int, angle: Int) -> Int {
            guard extent > 1 else { return 0 }
            let distance = angle > 0 ? extent - 1 - index : index
            return (distance * extra + (extent - 1) / 2) / (extent - 1)
        }
        let offsets = (0..<newWidth).map { shift($0, extent: newWidth, extra: extraHeight, angle: vertical) }
        for y in 0..<height {
            let start = shift(y, extent: height, extra: extraWidth, angle: horizontal)
            for x in 0..<width {
                let column = x + start
                result[column, y + offsets[column]] = self[x, y]
            }
        }
        return result
    }
}
