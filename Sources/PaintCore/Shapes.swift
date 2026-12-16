import Foundation

extension Bitmap {
    /// Rectangles and ellipses include both corner pixels and keep their
    /// outlines inside the bounds. A positive radius rounds the corners.
    public mutating func rectangle(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int = 1,
        fill: UInt32? = nil, radius: Int = 0
    ) {
        let r = min(Double(max(0, radius)), Double(min(abs(a.x - b.x), abs(a.y - b.y)) + 1) / 2)
        drawBox(a, b, color: color, size: size, fill: fill, radiusX: r, radiusY: r)
    }

    public mutating func ellipse(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int = 1, fill: UInt32? = nil
    ) {
        drawBox(a, b, color: color, size: size, fill: fill,
                radiusX: Double(abs(a.x - b.x) + 1) / 2, radiusY: Double(abs(a.y - b.y) + 1) / 2)
    }

    private mutating func drawBox(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int,
        fill: UInt32?, radiusX: Double, radiusY: Double
    ) {
        let left = min(a.x, b.x), right = max(a.x, b.x)
        let top = min(a.y, b.y), bottom = max(a.y, b.y)
        guard left < width, right >= 0, top < height, bottom >= 0 else { return }
        let stroke = max(1, size)
        // Find the edge at this pixel row's center. An ellipse is the special
        // case where the rounded corners meet in the middle on both axes.
        func inset(_ depth: Int, _ border: Int) -> Int {
            let rx = radiusX - Double(border), ry = radiusY - Double(border)
            let d = Double(depth - border) + 0.5
            guard rx > 0, d < ry else { return border }
            let t = 1 - d / ry
            let extra = Int((rx * (1 - sqrt(1 - t * t))).rounded())
            return min((right - left) / 2, border + extra)
        }
        for y in max(0, top)...min(height - 1, bottom) {
            let depth = min(y - top, bottom - y)
            let outer = inset(depth, 0)
            // A very flat ellipse can jump many columns between rows.
            // Bridge that gap so a four-connected fill stays inside the outline.
            let inner = depth < stroke
                ? right - left + 1
                : max(outer + 1, inset(depth, stroke), inset(depth - stroke, 0))
            let start = max(left + outer, 0), end = min(right - outer, width - 1)
            guard start <= end else { continue }
            for x in start...end {
                if x < left + inner || x > right - inner { self[x, y] = color }
                else if let fill { self[x, y] = fill }
            }
        }
    }

    /// Fill alternating intervals between edge crossings. An edge contributes
    /// its upper end only, so a shared vertex is counted once on a slope.
    public mutating func polygon(
        _ points: [PixelPoint], color: UInt32, size: Int = 1, fill: UInt32? = nil
    ) {
        guard let last = points.last else { return }
        if let fill, points.count >= 3 {
            var top = height, bottom = 0
            for point in points {
                top = min(top, point.y)
                bottom = max(bottom, point.y)
            }
            var crossings: [Double] = []
            for y in max(0, top)..<min(height, bottom) {
                crossings.removeAll(keepingCapacity: true)
                var a = last
                for b in points {
                    if (a.y > y) != (b.y > y) {
                        let t = Double(y - a.y) / Double(b.y - a.y)
                        crossings.append(Double(a.x) + t * Double(b.x - a.x))
                    }
                    a = b
                }
                crossings.sort()
                for index in stride(from: 1, to: crossings.count, by: 2) {
                    let start = max(0, Int(ceil(crossings[index - 1])))
                    let end = min(width - 1, Int(floor(crossings[index])))
                    guard start <= end else { continue }
                    for x in start...end { self[x, y] = fill }
                }
            }
        }
        var a = last
        for b in points {
            line(a, b, color: color, size: size)
            a = b
        }
    }
}
