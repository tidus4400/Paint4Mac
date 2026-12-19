import AppKit
import PaintCore

/// Canvas pointers have their own silhouettes and click points. One authored
/// pixel occupies one view point, independent of the screen's backing scale.
struct LegacyCursor {
    let bitmap: Bitmap
    let hotSpot: NSPoint
    var inverse: [PixelPoint] = []

    @MainActor func makeCursor() -> NSCursor {
        let image = bitmap.nsImage
        let enlarged = bitmap.stretched(width: bitmap.width * 2, height: bitmap.height * 2)
        let retina = NSBitmapImageRep(cgImage: enlarged.cgImage)
        retina.size = image.size
        image.addRepresentation(retina)
        return NSCursor(image: image, hotSpot: hotSpot)
    }

    static func drawing(for tool: Tool) -> LegacyCursor {
        switch tool {
        case .pencil: return pencil
        case .bucket: return fill
        case .sample: return dropper
        case .spray: return airbrush
        case .zoom: return magnifier
        case .brush: return brush
        case .eraser: return eraser
        case .select, .lasso, .text, .line, .curve, .rectangle, .ellipse, .polygon, .rounded:
            return cross
        }
    }

    // The eraser itself is a grid-aligned preview. Hiding the pointer globally
    // would also hide it over menus, other windows and outside the canvas.
    private static let eraser = LegacyCursor(bitmap: Bitmap(width: 1, height: 1, color: 0), hotSpot: .zero)
    private static let cross = reticle(radius: 10, gap: 2)
    private static let brush = reticle(radius: 9, gap: 5)

    private static func reticle(radius: Int, gap: Int) -> LegacyCursor {
        let side = radius * 2 + 1
        var image = Bitmap(width: side, height: side, color: 0)
        for i in 0..<side where abs(i - radius) >= gap {
            image[i, radius] = black
            image[radius, i] = black
            for edge in [radius - 1, radius + 1] {
                image[i, edge] = .max
                image[edge, i] = .max
            }
        }
        return LegacyCursor(bitmap: image, hotSpot: NSPoint(x: radius, y: radius),
                            inverse: gap == 2 ? [PixelPoint(radius, radius)] : [])
    }

    private static let black: UInt32 = 0xff000000

    // Inverting details are drawn by the preview against the underlying ink.
    // The rest of the pointer stays attached to the system cursor.
    private static func glyph(_ x: Int, _ y: Int, _ art: String) -> LegacyCursor {
        let lines = art.split(separator: "\n")
        var image = Bitmap(width: lines[0].count, height: lines.count, color: 0)
        var inverse: [PixelPoint] = []
        for (row, line) in lines.enumerated() {
            precondition(line.count == image.width)
            for (col, mark) in line.enumerated() {
                switch mark {
                case "#": image[col, row] = black
                case "w": image[col, row] = .max
                case "*": inverse.append(PixelPoint(col, row))
                default: precondition(mark == ".")
                }
            }
        }
        return LegacyCursor(bitmap: image, hotSpot: NSPoint(x: x, y: y), inverse: inverse)
    }

    private static let pencil = glyph(0, 16, """
    .......www.
    ......w##w.
    .....w#ww#w
    .....w#w##w
    ....w####w.
    ....w#ww#w.
    ...w#ww#w..
    ...w#ww#w..
    ..w#ww#w...
    ..w#ww#w...
    .w#ww#w....
    .w#ww#w....
    w#ww#w.....
    w###w......
    w#w#w......
    w##w.......
    www........
    """)

    private static let dropper = glyph(0, 15, """
    ...........www..
    ..........w###w.
    .........w#####w
    ........w######w
    ......w#w######w
    .....ww#######w.
    .....w##w####w..
    ....w##ww###w...
    ...w##ww##w##w..
    ..w##ww##w.w#w..
    .w##ww##w...w...
    .w#ww##w........
    .w#w##w.........
    w#w##w..........
    w##w............
    www.............
    """)

    private static let fill = glyph(2, 14, """
    .......www.......
    ......w##w.......
    .....w#ww#w......
    .....w#w##w......
    .....w##ww#w.....
    ....w###www#w....
    ...w#ww#wwww#w...
    ..w#www#wwwww#w..
    ..w##wwwwwwwwww#w
    ..*.##wwwwwwww#w.
    .**.w##wwwww##w..
    .**..w##www##w...
    ***...w##w##w....
    .**....w###w.....
    ..*.....www......
    """)

    private static let airbrush = glyph(0, 12, """
    .......www.......
    ......w###www....
    .....w#w##ww#w...
    .....w##wwwww#w..
    .....w#www##ww#w.
    ...*.w####wwww#w.
    ......#wwwwwwww#w
    .*..*.w#wwwwwww#w
    ...*..w#wwwww##w.
    *....*.w#ww##ww..
    ..*....w###ww....
    ....*...www......
    *................
    """)

    private static let magnifier = glyph(2, 2, """
    ....wwwww........
    ...w#####w.......
    ..w#wwwww#w......
    .w#w.....w#w.....
    w#w.......w#w....
    w#w.......w#w....
    w#w.......w#w....
    w#w.......w#w....
    w#w.......w#w....
    .w#w.....w#w.....
    ..w#wwwww##w.....
    ...w######w#w....
    ....wwwwww#w#w...
    ..........w#w#w..
    ...........w#w#w.
    ............w##w.
    .............w##w
    ..............ww.
    """)
}

// The direction of a handle follows its hit area, independent of bitmap zoom.
@MainActor
extension LegacyCursor {
    static func handle(_ action: TextBoxAction, text: Bool) -> NSCursor {
        switch action {
        case .move: return move
        case .resize(0, _): return text ? textVertical : vertical
        case .resize(_, 0): return text ? textHorizontal : horizontal
        case .resize(let x, let y):
            if text { return x == y ? textDown : textUp }
            return x == y ? down : up
        }
    }

    private static let move = arrows(18, 18, [(1, 0), (0, 1)])
    private static let horizontal = arrows(19, 9, [(1, 0)])
    private static let vertical = arrows(9, 17, [(0, 1)])
    private static let down = arrows(13, 13, [(1, 1)])
    private static let up = arrows(13, 13, [(1, -1)])
    private static let textHorizontal = arrows(21, 9, [(1, 0)])
    private static let textVertical = arrows(9, 20, [(0, 1)])
    private static let textDown = arrows(15, 15, [(1, 1)])
    private static let textUp = arrows(15, 15, [(1, -1)])

    private static func arrows(_ w: Int, _ h: Int, _ axes: [(Int, Int)]) -> NSCursor {
        var ink = Bitmap(width: w, height: h, color: 0)
        let center = PixelPoint(w / 2, axes.count == 2 ? h / 2 : (h - 1) / 2)
        for (x, y) in axes {
            for sign in [-1, 1] {
                let dx = x * sign, dy = y * sign
                let length = dx != 0 ? (dx > 0 ? w - 2 - center.x : center.x - 1)
                                     : (dy > 0 ? h - 2 - center.y : center.y - 1)
                let end = center.offset(dx * length, dy * length)
                ink.line(center, end, color: black)
                for i in 1...3 {
                    if dx * dy == 0 {
                        ink[end.x - i * (dx - dy), end.y - i * (dy + dx)] = black
                        ink[end.x - i * (dx + dy), end.y - i * (dy - dx)] = black
                    } else {
                        ink[end.x - i * dx, end.y] = black
                        ink[end.x, end.y - i * dy] = black
                    }
                }
            }
        }
        var image = ink
        for y in 0..<h {
            for x in 0..<w where ink[x, y] != 0 {
                for j in (y - 1)...(y + 1) {
                    for i in (x - 1)...(x + 1) where ink[i, j] == 0 { image[i, j] = .max }
                }
            }
        }
        return LegacyCursor(bitmap: image, hotSpot: NSPoint(x: center.x, y: center.y)).makeCursor()
    }
}
