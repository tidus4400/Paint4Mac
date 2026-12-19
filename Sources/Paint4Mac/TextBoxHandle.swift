import AppKit

@MainActor
extension TextBoxAction {
    var cursor: NSCursor {
        switch self {
        case .move: return Self.moveCursor
        case .resize(0, _): return .resizeUpDown
        case .resize(_, 0): return .resizeLeftRight
        case .resize(let x, let y): return x == y ? Self.downward : Self.upward
        }
    }

    // macOS 11–14 lack public diagonal resize cursors. Use the same outlined
    // arrows on all systems so the direction is legible over light and dark ink.
    private static let downward = arrows([(-6, -6), (6, 6)])
    private static let upward = arrows([(-6, 6), (6, -6)])
    private static let moveCursor = arrows([(-10, 0), (10, 0), (0, -10), (0, 10)], head: 3)

    private static func arrows(_ tips: [(CGFloat, CGFloat)], head: CGFloat = 4) -> NSCursor {
        let center = NSPoint(x: 12, y: 12)
        let image = NSImage(size: NSSize(width: 24, height: 24), flipped: true) { _ in
            let path = NSBezierPath()
            path.lineJoinStyle = .round
            path.lineCapStyle = .round
            for (dx, dy) in tips {
                let tip = NSPoint(x: center.x + dx, y: center.y + dy)
                let factor = head / hypot(dx, dy)
                let x = dx * factor, y = dy * factor
                path.move(to: center)
                path.line(to: tip)
                path.move(to: NSPoint(x: tip.x - x + y, y: tip.y - y - x))
                path.line(to: tip)
                path.line(to: NSPoint(x: tip.x - x - y, y: tip.y - y + x))
            }
            NSColor.white.setStroke()
            path.lineWidth = 4
            path.stroke()
            NSColor.black.setStroke()
            path.lineWidth = 2
            path.stroke()
            return true
        }
        return NSCursor(image: image, hotSpot: center)
    }
}

/// Keep the grips above the text view without covering the rest of the box
/// with another layer. Leave a draggable gap between adjacent grips.
final class TextBoxHandle: NSView {
    private let horizontal: Int
    private let vertical: Int
    var action: TextBoxAction { .resize(horizontal: horizontal, vertical: vertical) }
    private let legacy: Bool

    init(horizontal: Int, vertical: Int, legacy: Bool) {
        self.horizontal = horizontal
        self.vertical = vertical
        self.legacy = legacy
        super.init(frame: NSRect(x: 0, y: 0, width: 11, height: 11))
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    func place(around box: CGRect, in paper: CGRect) {
        // Favor the outside of the border so the first character stays selectable.
        // At the canvas limits keep at least half the grip on the paper.
        func center(_ side: Int, _ low: CGFloat, _ high: CGFloat, _ limit: CGFloat) -> CGFloat {
            if side < 0 { return max(0, low - 2) }
            if side > 0 { return min(limit - 1, high + 1) }
            return floor((low + high) / 2)
        }
        let x = center(horizontal, box.minX, box.maxX, paper.width)
        let y = center(vertical, box.minY, box.maxY, paper.height)
        // A click creates a 25 × 14 box. Full-size hit targets would cover
        // both short borders entirely, leaving no place to grab them.
        let halfWidth: CGFloat = box.width < 28 ? 3 : 5
        let halfHeight: CGFloat = box.height < 24 ? 3 : 5
        let target = NSRect(x: x - halfWidth, y: y - halfHeight,
                            width: 2 * halfWidth + 1, height: 2 * halfHeight + 1)
        if target != frame {
            frame = target
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let grip = NSRect(x: bounds.midX - 3.5, y: bounds.midY - 3.5, width: 7, height: 7)
        let ink = legacy ? NSColor(LegacyStyle.blue) : NSColor.controlAccentColor
        NSColor.white.setFill()
        grip.fill()
        ink.setFill()
        grip.insetBy(dx: 1, dy: 1).fill()
        if !legacy {
            NSColor.white.setFill()
            grip.insetBy(dx: 2, dy: 2).fill()
        }
    }

    override func resetCursorRects() {
        addCursorRect(visibleRect, cursor: legacy ? LegacyCursor.handle(action, text: true) : action.cursor)
    }
}
