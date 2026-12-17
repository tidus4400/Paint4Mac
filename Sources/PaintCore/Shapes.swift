import Foundation

extension Bitmap {
    /// Dragged shapes exclude the larger coordinate on each axis, even when
    /// drawing backwards. Bitmap operations such as clear use inclusive bounds.
    public mutating func rectangle(
        from a: PixelPoint, to b: PixelPoint, color: UInt32, size: Int = 1,
        fill: UInt32? = nil, radius: Int = 0
    ) {
        guard let (first, last) = dragBounds(a, b, curved: radius > 0) else { return }
        rectangle(first, last, color: color, size: size, fill: fill, radius: radius)
    }

    public mutating func ellipse(
        from a: PixelPoint, to b: PixelPoint, color: UInt32, size: Int = 1, fill: UInt32? = nil
    ) {
        guard let (first, last) = dragBounds(a, b, curved: true) else { return }
        ellipse(first, last, color: color, size: size, fill: fill)
    }

    private func dragBounds(_ a: PixelPoint, _ b: PixelPoint, curved: Bool) -> (PixelPoint, PixelPoint)? {
        guard a.x != b.x, a.y != b.y else { return nil }
        let first = PixelPoint(min(a.x, b.x), min(a.y, b.y))
        let last = PixelPoint(max(a.x, b.x) - 1, max(a.y, b.y) - 1)
        // Only a square-cornered rectangle can be one pixel wide or high.
        guard first != last, !curved || (first.x != last.x && first.y != last.y) else { return nil }
        return (first, last)
    }

    /// The unlabelled endpoints are inclusive. A positive radius rounds the corners.
    public mutating func rectangle(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int = 1,
        fill: UInt32? = nil, radius: Int = 0
    ) {
        drawBox(a, b, color: color, size: size, fill: fill, radius: max(0, radius))
    }

    public mutating func ellipse(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int = 1, fill: UInt32? = nil
    ) {
        drawBox(a, b, color: color, size: size, fill: fill, radius: .max)
    }

    private mutating func drawBox(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int, fill: UInt32?, radius: Int
    ) {
        let left = min(a.x, b.x), right = max(a.x, b.x)
        let top = min(a.y, b.y), bottom = max(a.y, b.y)
        guard left < width, right >= 0, top < height, bottom >= 0 else { return }
        let stroke = max(1, min(size, max(right - left, bottom - top) + 1))
        // Reflect whole-pixel quadrants. Even dimensions repeat the center
        // row or column. Short boxes clip the two corner radii independently.
        let radiusX = min(radius, (right - left) / 2)
        let radiusY = min(radius, (bottom - top) / 2)
        func inset(_ depth: Int, border: Int = 0) -> Int {
            let rx = Double(radiusX - border), ry = Double(radiusY - border)
            guard rx > 0, ry > 0, depth < radiusY else { return border }
            func reach(_ y: Double) -> Double {
                let t = y / ry
                return rx * sqrt(1 - t * t)
            }
            // Evaluate the midpoint ellipse directly at each visible row.
            // From the side, step one row and move inward by at most one
            // column. After the tangent passes 45°, step at least one column
            // and include all remaining columns that round to this row.
            let y = Double(radiusY - depth)
            if rx < ry && y >= ry - 1 {
                // In tall ellipses the last two rows meet at the cap.
                let cap = Int(reach(ry - 0.5))
                if y == ry { return radiusX - cap }
                if cap > 0 && reach(y).rounded() <= Double(cap) { return radiusX - cap - 1 }
            }
            let previous = reach(y - 1).rounded()
            let diagonal = max(0, Int(previous) - 1)
            if previous * ry * ry > (y - 1) * rx * rx {
                let x = max(diagonal, Int(reach(y).rounded()))
                // At a circle's diagonal the two octants share one decision.
                if rx == ry && Double(x) == y && 2 * y * y - rx * rx >= y * 0.5 {
                    return radiusX - x + 1
                }
                return radiusX - x
            }
            return radiusX - min(diagonal, Int(reach(y - 0.5)))
        }
        // A wide outline changes direction one column earlier on its
        // lower-right edge when the quadrants share a middle row. Find
        // that row separately for the outer rim and the hole.
        let wide = stroke > 1 && radiusX > 0 && radiusY > 0 && fill == nil
        let singleCenter = right - left == 2 * radiusX
        func transition(_ border: Int) -> (depth: Int, inset: Int)? {
            guard wide, bottom - top == 2 * radiusY,
                  radiusX > border, radiusY > border else { return nil }
            var current = border
            for d in stride(from: radiusY, to: border, by: -1) {
                let next = inset(d - 1, border: border)
                if next > current + 1 { return (d, next - 1) }
                current = next
            }
            return (border, radiusX)
        }
        let outside = transition(0), inside = transition(stroke)
        let narrowHole = wide && singleCenter && radiusX > stroke && radiusY > stroke
            && inset(stroke, border: stroke) == radiusX
        for y in max(0, top)...min(height - 1, bottom) {
            let fromBottom = bottom - y
            let depth = min(y - top, fromBottom)
            let outer = inset(depth)
            if wide && singleCenter && outer == radiusX { continue }
            let inner: Int
            if depth < stroke || (wide && bottom - top == 2 * stroke) {
                inner = right - left + 1
            } else if stroke == 1 {
                // Bridge adjacent rows so flood fill cannot escape a flat ellipse.
                inner = max(outer + 1, inset(depth - 1))
            } else {
                inner = inset(depth, border: stroke)
            }
            var rightOuter = outer, rightInner = inner
            if let outside, fromBottom == outside.depth { rightOuter = outside.inset }
            if let inside, fromBottom == inside.depth { rightInner = inside.inset }
            if narrowHole {
                // At a single-column tip the two sides touch. A long straight
                // section between the corners extends the inside seam.
                if inner == radiusX { rightInner += 1 }
                if inside?.depth == stroke && radiusX - stroke > 1 &&
                    fromBottom == depth && inner == radiusX - 1 {
                    rightInner = radiusX
                }
                if bottom - top > 2 * radiusY + 1 && fromBottom > stroke && fromBottom <= radiusX + 1 {
                    rightInner += 1
                }
            }
            let start = max(left + outer, 0), end = min(right - rightOuter, width - 1)
            guard start <= end else { continue }
            for x in start...end {
                if x < left + inner || x > right - rightInner { self[x, y] = color }
                else if let fill { self[x, y] = fill }
            }
        }
    }

    public mutating func polygon(
        _ points: [PixelPoint], color: UInt32, size: Int = 1, fill: UInt32? = nil,
        closed: Bool = true, solid: Bool = false
    ) {
        if !closed {
            // Each new edge supplies the previous edge's missing endpoint.
            for (a, b) in zip(points, points.dropFirst()) {
                line(a, b, color: color, size: size, includeEnd: false)
            }
            return
        }
        guard let last = points.last else { return }
        if let fill { fillPolygonInterior(points, color: fill) }
        var a = last
        for b in points {
            // The solid option extends one pixel above and left of the vertices.
            line(a, b, color: color, size: solid ? 2 : size, tip: solid ? .square : .round)
            a = b
        }
    }

    /// Mask pixels include the upper and left edges of a region. A polygon
    /// drawing adds its visible stroke separately, while a lasso uses only the mask.
    mutating func fillPolygonInterior(_ points: [PixelPoint], color: UInt32) {
        guard points.count >= 3, let last = points.last else { return }
        var top = height, bottom = 0
        for point in points {
            top = min(top, point.y)
            bottom = max(bottom, point.y)
        }
        var crossings: [Int] = []
        for y in max(0, top)..<min(height, bottom) {
            crossings.removeAll(keepingCapacity: true)
            var a = last
            for b in points {
                if a.y <= y && y < b.y {
                    crossings.append(a.edgeColumn(to: b, at: y))
                } else if b.y <= y && y < a.y {
                    crossings.append(b.edgeColumn(to: a, at: y))
                }
                a = b
            }
            crossings.sort()
            for index in stride(from: 1, to: crossings.count, by: 2) {
                let start = max(0, crossings[index - 1])
                let end = min(width, crossings[index])
                guard start < end else { continue }
                for x in start..<end { self[x, y] = color }
            }
        }
    }
}
