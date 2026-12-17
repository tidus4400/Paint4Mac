import Foundation

public enum BrushTip: CaseIterable, Sendable {
    case round, square, slash, backslash
}

extension PixelPoint {
    /// Scanline intersection for an edge from the upper point to the lower
    /// point. Count the upper vertex only so adjacent edges meet once.
    func edgeColumn(to end: PixelPoint, at row: Int) -> Int {
        precondition(y <= row && row < end.y)
        let offset = row - y
        if offset == 0 { return x }
        let dx = end.x - x, dy = end.y - y
        if abs(dx) <= dy {
            // Nearest column, with half-pixel ties going to the right.
            let bias = (dx < 0 ? dy - 1 : dy) / 2
            return x + dx.signum() * ((offset * abs(dx) + bias) / dy)
        }
        // Shallow edges run up to the last column before the row midpoint.
        return x + dx.signum() * (((2 * offset + 1) * abs(dx) - 1) / (2 * dy))
    }
}

/// All coordinates are relative to the pointer. The top and left edges are
/// inclusive, so an even-sized tip extends one pixel farther up and left.
private struct Nib {
    let tip: BrushTip
    let size: Int
    var top: Int { -size / 2 }
    var bottom: Int { top + size }

    func span(at y: Int) -> Range<Int> {
        switch tip {
        case .round:
            // The three-pixel pen has a cross-shaped cap.
            let diameter = size == 3 ? 2 : size
            let dy = 2 * (y - top) + 1 - size
            let chord = Int(sqrt(Double(diameter * diameter - dy * dy)))
            let inset = (size - chord) / 2
            return (top + inset)..<(bottom - inset)
        case .square: return top..<bottom
        case .slash:
            let x = top + bottom - 1 - y
            return x..<(x + 1)
        case .backslash: return y..<(y + 1)
        }
    }

    /// Where the two long edges of a stroke meet the cap. A diagonal nib
    /// switches which end leads when the stroke crosses the nib's slope.
    func edges(dx: Int, dy: Int) -> (left: PixelPoint, right: PixelPoint) {
        if tip == .slash || tip == .backslash {
            let forward = dx > (tip == .backslash ? dy : -dy)
            let l = forward ? bottom : top, r = forward ? top : bottom
            return (.init(span(at: l).lowerBound, l), .init(span(at: r).upperBound, r))
        }
        // The observed round pens cut the corners back by about a third.
        let inset = tip == .square ? 0 : (size + 1) / 3
        let low = top + inset, high = bottom - inset
        if dy >= abs(dx) {
            // The 4- and 5-pixel round pens change the trailing edge one
            // row sooner between slopes 1:16 and 1:20, in either direction.
            let narrow = tip == .round && (4...5).contains(size)
                && 16 * abs(dx) <= dy && dy <= 20 * abs(dx)
            let trailing = narrow ? high - 1 : high
            return (.init(top, dx < 0 ? low : trailing), .init(bottom, dx < 0 ? trailing : low))
        }
        return (.init(low, dx < 0 ? top : bottom), .init(high, dx < 0 ? bottom : top))
    }
}

extension Bitmap {
    /// A zero-length line makes a single brush stamp. With a replacement color
    /// specified, only matching pixels under the brush may change. One-pixel
    /// curve segments can omit the final pixel without erasing any existing ink.
    public mutating func line(
        _ a: PixelPoint, _ b: PixelPoint, color: UInt32, size: Int = 1,
        tip: BrushTip = .round, replacing: UInt32? = nil, includeEnd: Bool = true
    ) {
        if size > 1 {
            let nib = Nib(tip: tip, size: min(256, size))
            let (p, q) = (a.y, a.x) <= (b.y, b.x) ? (a, b) : (b, a)
            wideLine(p, q, color: color, nib: nib, replacing: replacing)
            return
        }
        // Walk the longer axis in increasing order for the same coverage in
        // either direction. Clip that axis first to bound off-canvas work.
        let steep = abs(b.y - a.y) > abs(b.x - a.x)
        var p = steep ? PixelPoint(a.y, a.x) : a
        var q = steep ? PixelPoint(b.y, b.x) : b
        if p.x > q.x { swap(&p, &q) }
        let start = max(p.x, 0), end = min(q.x, (steep ? height : width) - 1)
        guard start <= end else { return }
        // At an exact half-pixel the sample favors the upper endpoint,
        // regardless of the direction of the drag.
        let run = max(1, q.x - p.x), rise = q.y - p.y
        let bias = (!steep && rise < 0 ? run : run - 1) / 2
        for x in start...end {
            if !includeEnd && x == (steep ? b.y : b.x) { continue }
            let y = p.y + ((x - p.x) * rise + bias * rise.signum()) / run
            let (column, row) = steep ? (y, x) : (x, y)
            if replacing == nil || self[column, row] == replacing { self[column, row] = color }
        }
    }

    /// Fill the span between the two pen edges on each scanline, including
    /// both caps. Repeated stamps on the one-pixel path lose edge pixels.
    private mutating func wideLine(
        _ p: PixelPoint, _ q: PixelPoint, color: UInt32, nib: Nib, replacing: UInt32?
    ) {
        let start = max(0, p.y + nib.top), end = min(height, q.y + nib.bottom)
        guard start < end else { return }
        let edges = nib.edges(dx: q.x - p.x, dy: q.y - p.y)
        func crossing(_ edge: PixelPoint, _ y: Int) -> Int? {
            let row = y - edge.y
            guard row >= p.y, row < q.y else { return nil }
            return p.edgeColumn(to: q, at: row) + edge.x
        }
        for y in start..<end {
            var left = crossing(edges.left, y) ?? width
            var right = crossing(edges.right, y) ?? 0
            func includeCap(_ center: PixelPoint) {
                guard (nib.top..<nib.bottom).contains(y - center.y) else { return }
                let span = nib.span(at: y - center.y)
                left = min(left, center.x + span.lowerBound)
                right = max(right, center.x + span.upperBound)
            }
            includeCap(p)
            includeCap(q)
            left = max(0, left)
            right = min(width, right)
            guard left < right else { continue }
            for x in left..<right where replacing == nil || self[x, y] == replacing {
                self[x, y] = color
            }
        }
    }

    /// A tap samples with replacement. Multiple drops can land on the same pixel.
    public static let dropsPerTap = 10

    /// Accept a generator for reproducible coverage checks.
    public mutating func spray<R: RandomNumberGenerator>(
        at point: PixelPoint, color: UInt32, radius: Int, using generator: inout R, count: Int = Bitmap.dropsPerTap
    ) {
        guard count > 0 else { return }
        let radius = min(4096, max(0, radius))
        for _ in 0..<count {
            var x: Int, y: Int
            repeat {
                x = Int.random(in: -radius...radius, using: &generator)
                y = Int.random(in: -radius...radius, using: &generator)
            } while x * x + y * y > radius * radius
            self[point.x + x, point.y + y] = color
        }
    }

    public mutating func spray(at point: PixelPoint, color: UInt32, radius: Int, count: Int = Bitmap.dropsPerTap) {
        var generator = SystemRandomNumberGenerator()
        spray(at: point, color: color, radius: radius, using: &generator, count: count)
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

    /// One bend places both handles at the pointer. The second moves just
    /// the outgoing handle. Round only the vertices of the flattened curve.
    public mutating func curve(
        _ a: PixelPoint, _ b: PixelPoint, control: PixelPoint, control2: PixelPoint? = nil,
        color: UInt32, size: Int = 1
    ) {
        typealias Point = SIMD2<Double>
        func exact(_ p: PixelPoint) -> Point { Point(Double(p.x), Double(p.y)) }
        func pixel(_ p: Point) -> PixelPoint {
            PixelPoint(Int(floor(p.x + 0.5)), Int(floor(p.y + 0.5)))
        }

        // The chord error in each axis is bounded by 3/4 of the largest
        // second difference. Split at t = 1/2 until it fits half a pixel.
        func flat(_ p: Point, _ q: Point, _ r: Point) -> Bool {
            let delta = p - 2 * q + r
            return max(abs(delta.x), abs(delta.y)) * 3 <= 2
        }
        func draw(_ p: Point, _ q: Point, _ r: Point, _ s: Point, depth: Int) {
            if depth == 0 || (flat(p, q, r) && flat(q, r, s)) {
                line(pixel(p), pixel(s), color: color, size: size, tip: .square, includeEnd: false)
                return
            }
            let pq = (p + q) / 2, qr = (q + r) / 2, rs = (r + s) / 2
            let left = (pq + qr) / 2, right = (qr + rs) / 2
            let middle = (left + right) / 2
            draw(p, pq, left, middle, depth: depth - 1)
            draw(middle, right, rs, s, depth: depth - 1)
        }
        draw(exact(a), exact(control), exact(control2 ?? control), exact(b), depth: 16)
    }
}
