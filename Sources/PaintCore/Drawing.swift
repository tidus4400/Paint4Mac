import Foundation

public enum BrushTip: CaseIterable, Sendable {
    case round, square, slash, backslash
}

extension Bitmap {
    /// A zero-length line makes a single brush stamp. With a replacement color
    /// specified, only matching pixels under the brush may change.
    public mutating func line(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int = 1,
        tip: BrushTip = .round, replacing: UInt32? = nil
    ) {
        let size = min(256, max(1, size))
        // Walk the longer axis in increasing order for the same coverage in
        // either direction. Clip that axis first to bound off-canvas work.
        let steep = abs(b.y - a.y) > abs(b.x - a.x)
        var p = steep ? PixelPoint(a.y, a.x) : a
        var q = steep ? PixelPoint(b.y, b.x) : b
        if p.x > q.x { swap(&p, &q) }
        let start = max(p.x, -size), end = min(q.x, (steep ? height : width) + size)
        guard start <= end else { return }
        let slope = Double(q.y - p.y) / Double(max(1, q.x - p.x))
        var previous: Int?
        for x in start...end {
            let y = p.y + Int((Double(x - p.x) * slope).rounded())
            if size > 1, let previous,
               (tip == .slash && y > previous) || (tip == .backslash && y < previous) {
                // A slanted nib moving across its diagonal needs a connecting stamp.
                stamp(steep ? PixelPoint(previous, x) : PixelPoint(x, previous),
                      color: color, size: size, tip: tip, replacing: replacing)
            }
            stamp(steep ? PixelPoint(y, x) : PixelPoint(x, y),
                  color: color, size: size, tip: tip, replacing: replacing)
            previous = y
        }
    }

    private mutating func stamp(
        _ point: PixelPoint, color: UInt32, size: Int, tip: BrushTip, replacing: UInt32?
    ) {
        if size == 1 {
            if replacing == nil || self[point.x, point.y] == replacing { self[point.x, point.y] = color }
            return
        }
        let left = point.x - size / 2, top = point.y - size / 2
        guard left < width, top < height, left + size > 0, top + size > 0 else { return }
        let diameter = size - size % 2
        for row in 0..<size {
            let y = top + row
            var first = 0, last = size - 1
            switch tip {
            case .round:
                let dy = 2 * row + 1 - size
                let span = Int(sqrt(Double(diameter * diameter - dy * dy)))
                first = (size - span) / 2
                last = size - 1 - first
            case .square: break
            case .slash: first = size - 1 - row; last = first
            case .backslash: first = row; last = first
            }
            for x in (left + first)...(left + last) where replacing == nil || self[x, y] == replacing {
                self[x, y] = color
            }
        }
    }

    public mutating func spray(at point: PixelPoint, color: UInt32, radius: Int, count: Int = 12) {
        guard count > 0 else { return }
        let radius = min(4096, max(0, radius))
        for _ in 0..<count {
            var x: Int, y: Int
            repeat {
                x = Int.random(in: -radius...radius)
                y = Int.random(in: -radius...radius)
            } while x * x + y * y > radius * radius
            self[point.x + x, point.y + y] = color
        }
    }

    /// Four-connected fill. Queue one seed per adjacent run rather than
    /// recursing once per pixel, even on a large blank drawing.
    public mutating func floodFill(at point: PixelPoint, color: UInt32) {
        guard point.x >= 0, point.x < width, point.y >= 0, point.y < height else { return }
        let target = self[point.x, point.y]
        guard target != color else { return }
        var pending = [point]
        while let seed = pending.popLast() {
            guard self[seed.x, seed.y] == target else { continue }
            var left = seed.x, right = seed.x
            while left > 0, self[left - 1, seed.y] == target { left -= 1 }
            while right + 1 < width, self[right + 1, seed.y] == target { right += 1 }
            for x in left...right { self[x, seed.y] = color }
            for y in [seed.y - 1, seed.y + 1] where y >= 0 && y < height {
                var inRun = false
                for x in left...right {
                    let match = self[x, y] == target
                    if match && !inRun { pending.append(PixelPoint(x, y)) }
                    inRun = match
                }
            }
        }
    }

    /// Bézier curve with one (quadratic) or two (cubic) control points.
    public mutating func curve(
        _ a: PixelPoint, _ b: PixelPoint, control: PixelPoint, control2: PixelPoint? = nil,
        color: UInt32, size: Int = 1
    ) {
        let last = control2 ?? control
        func distance(_ p: PixelPoint, _ q: PixelPoint) -> Int {
            max(abs(p.x - q.x), abs(p.y - q.y))
        }
        let length = distance(a, control) + distance(control, last) + distance(last, b)
        let steps = min(131072, max(1, length))
        var previous = a
        for i in 1...steps {
            let t = Double(i) / Double(steps), u = 1 - t
            func coordinate(_ start: Int, _ c1: Int, _ c2: Int, _ end: Int) -> Int {
                let p = Double(start), q = Double(end), r = Double(c1), s = Double(c2)
                if control2 == nil { return Int((p * u * u + 2 * r * u * t + q * t * t).rounded()) }
                let firstHalf = p * u * u * u + 3 * r * u * u * t
                return Int((firstHalf + 3 * s * u * t * t + q * t * t * t).rounded())
            }
            let point = PixelPoint(coordinate(a.x, control.x, last.x, b.x),
                                   coordinate(a.y, control.y, last.y, b.y))
            if point != previous || i == 1 {
                line(previous, point, color: color, size: size)
                previous = point
            }
        }
    }
}
