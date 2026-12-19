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
        case .sample: return "Drag to preview a color. Release to set Ink, or right-drag to set Paper."
        case .zoom: return "Click to switch between actual size and the last magnifier setting."
        case .spray: return "Hold to spray at the pointer."
        case .text: return "Drag a box to type. Drag its border to move or a handle to resize. Option-click for the text sheet."
        case .polygon: return "Drag the first edge, then click each corner. Return to the start or double-click to close."
        case .curve: return "Click both endpoints or drag a line, then bend it twice."
        case .line, .rectangle, .ellipse, .rounded: return "Hold Shift to constrain. Right-drag swaps colors."
        case .brush: return "Drag to draw. Right-drag uses the background."
        case .pencil: return "Drag to draw. Hold Shift to lock direction. Right-drag uses the background."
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
        // The measured Line boundary includes (500,207) on the diagonal.
        if line && abs(dx) * 1000 < abs(dy) * 414 { return PixelPoint(a.x, y) }
        if line && abs(dy) * 1000 < abs(dx) * 414 { return PixelPoint(x, a.y) }
        let d = line ? (abs(dx) + abs(dy)) / 2 : min(abs(dx), abs(dy))
        return a.offset(dx < 0 ? -d : d, dy < 0 ? -d : d)
    }
}

/// The first motion with Shift held locks the pencil until a freehand move.
enum PencilDirection {
    case horizontal, vertical, diagonal(slope: Int)

    init?(from start: PixelPoint, to end: PixelPoint) {
        guard start != end else { return nil }
        if start.y == end.y { self = .horizontal }
        else if start.x == end.x { self = .vertical }
        else { self = .diagonal(slope: (end.x - start.x).signum() * (end.y - start.y).signum()) }
    }

    func advance(from last: PixelPoint, toward p: PixelPoint) -> PixelPoint {
        switch self {
        case .horizontal: return .init(p.x, last.y)
        case .vertical: return .init(last.x, p.y)
        case let .diagonal(slope):
            let dx = p.x - last.x, dy = (p.y - last.y) * slope
            // In the mixed quadrants the reference advances toward increasing x.
            let step = min(abs(dx), abs(dy)) * (dx < 0 && dy < 0 ? -1 : 1)
            return last.offset(step, slope * step)
        }
    }
}
