import Foundation

public extension Bitmap {
    /// Converting an existing image uses the BMP threshold. New ink can
    /// represent intermediate grays with a repeating 8×8 ordered pattern.
    /// For a preview tile, anchor the pattern at its position in the drawing.
    mutating func makeMonochrome(patterned: Bool, origin: PixelPoint = PixelPoint(0, 0)) {
        let dx = origin.x & 7, dy = origin.y & 7
        for i in pixels.indices {
            let rgb = pixels[i]
            guard rgb != 0xff000000, rgb != 0xffffffff, rgb != 0 else { continue }
            let r = Int(rgb >> 16 & 255), g = Int(rgb >> 8 & 255), b = Int(rgb & 255)
            let luma = 299 * r + 587 * g + 114 * b
            let x = (i % width + dx) % 8, y = (i / width + dy) % 8
            let cutoff = patterned ? (4 * Self.thresholds[y * 8 + x] + 2) * 1000 : 128000
            pixels[i] = luma >= cutoff ? 0xffffffff : 0xff000000
        }
    }

    private static let thresholds = [
         0, 48, 12, 60,  3, 51, 15, 63,
        32, 16, 44, 28, 35, 19, 47, 31,
         8, 56,  4, 52, 11, 59,  7, 55,
        40, 24, 36, 20, 43, 27, 39, 23,
         2, 50, 14, 62,  1, 49, 13, 61,
        34, 18, 46, 30, 33, 17, 45, 29,
        10, 58,  6, 54,  9, 57,  5, 53,
        42, 26, 38, 22, 41, 25, 37, 21
    ]
}
