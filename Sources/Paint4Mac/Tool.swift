import SwiftUI
import PaintCore

enum Tool: String, CaseIterable {
    case lasso = "Free selection", select = "Select", eraser = "Eraser", bucket = "Fill"
    case sample = "Pick color", zoom = "Magnifier", pencil = "Pencil", brush = "Brush"
    case spray = "Airbrush", text = "Text", line = "Line", curve = "Curve"
    case rectangle = "Rectangle", polygon = "Polygon", ellipse = "Ellipse", rounded = "Rounded rectangle"

    var isSelection: Bool { self == .lasso || self == .select }
    var isShape: Bool { [.rectangle, .polygon, .ellipse, .rounded].contains(self) }
    var hasWidth: Bool { isShape || [.brush, .eraser, .line, .curve, .spray].contains(self) }
    var tip: String {
        switch self {
        case .lasso: return "Trace a shape and release to close it. Drag inside to move or Option-drag to copy."
        case .select: return "Drag a rectangle. Drag inside to move or Option-drag to copy."
        case .eraser: return "Right-drag to replace only the foreground color."
        case .bucket: return "Click a region to fill it with the foreground or background."
        case .sample: return "Click to sample foreground. Right-click for background."
        case .zoom: return "Click to zoom in. Right-click to zoom out. You can also ⌘-scroll or pinch."
        case .spray: return "Hold to spray at the pointer."
        case .text: return "Click the upper-left corner for your text."
        case .polygon: return "Click for each corner. Double-click to close. Esc cancels."
        case .curve: return "Draw a line, then drag twice to bend it. Esc cancels."
        case .line, .rectangle, .ellipse, .rounded: return "Hold Shift to constrain. Right-drag swaps colors."
        case .brush, .pencil: return "Drag to draw. Right-drag uses the background."
        }
    }
}

enum FillMode: String, CaseIterable {
    case outline = "Outline", both = "Outline & fill", solid = "Solid"
}

extension UInt32 {
    var color: Color {
        Color(.sRGB, red: Double((self >> 16) & 255) / 255, green: Double((self >> 8) & 255) / 255,
              blue: Double(self & 255) / 255)
    }
    // Resolve picker colors (including Display P3 and grayscale) in the bitmap's color space.
    init(rgb color: Color) {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .black
        let r = UInt32((c.redComponent * 255).rounded())
        let g = UInt32((c.greenComponent * 255).rounded())
        let b = UInt32((c.blueComponent * 255).rounded())
        self = 0xff000000 | r << 16 | g << 8 | b
    }
}

extension PixelPoint {
    func offset(_ dx: Int, _ dy: Int) -> PixelPoint { PixelPoint(x + dx, y + dy) }
    func constrained(from a: PixelPoint, line: Bool) -> PixelPoint {
        let dx = x - a.x, dy = y - a.y
        if line && abs(dx) * 2 < abs(dy) { return PixelPoint(a.x, y) }
        if line && abs(dy) * 2 < abs(dx) { return PixelPoint(x, a.y) }
        let d = max(abs(dx), abs(dy))
        return a.offset(dx < 0 ? -d : d, dy < 0 ? -d : d)
    }
}
