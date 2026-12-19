import AppKit
import PaintCore

/// The parts of a pointer that track drawing pixels live on their own layer.
/// Moving this view neither copies the paper bitmap nor changes hit testing.
final class LegacyCursorPreview: NSView {
    enum Mark: Equatable {
        case brush(BrushTip, Int, UInt32)
        case eraser(Int, UInt32)
        case magnifier(Int)
        case contrast(Tool)

        init?(_ editor: Editor) {
            guard editor.legacyMode else { return nil }
            switch editor.tool {
            case .brush:
                self = .brush(editor.brushTip, editor.brush, editor.brushPreviewColor)
            case .eraser:
                self = .eraser(editor.eraser, editor.background)
            case .zoom where editor.zoom == 1:
                self = .magnifier(editor.magnification)
            default:
                guard !LegacyCursor.drawing(for: editor.tool).inverse.isEmpty else { return nil }
                self = .contrast(editor.tool)
            }
        }

        func frame(at pixel: PixelPoint, zoom: Int, viewport: CGRect, bounds: CGRect, pointer: NSPoint = .zero) -> CGRect {
            switch self {
            case .brush(_, let size, _), .eraser(let size, _):
                // Match PaintCore's upper-left bias for even-width strokes.
                return CGRect(x: (pixel.x - size / 2) * zoom, y: (pixel.y - size / 2) * zoom,
                              width: size * zoom, height: size * zoom)
            case .contrast(let tool):
                let glyph = LegacyCursor.drawing(for: tool)
                return CGRect(x: floor(pointer.x) - glyph.hotSpot.x, y: floor(pointer.y) - glyph.hotSpot.y,
                              width: CGFloat(glyph.bitmap.width), height: CGFloat(glyph.bitmap.height))
            case .magnifier(let scale):
                let w = min(bounds.width, max(1, (viewport.width / CGFloat(scale)).rounded()))
                let h = min(bounds.height, max(1, (viewport.height / CGFloat(scale)).rounded()))
                let x = min(max(0, CGFloat(pixel.x) - floor(w / 2)), bounds.width - w)
                let y = min(max(0, CGFloat(pixel.y) - floor(h / 2)), bounds.height - h)
                return CGRect(x: x, y: y, width: w, height: h)
            }
        }
    }

    private var mark: Mark?
    private var stamp: CGImage?
    private var patternOrigin: PixelPoint?
    private var revision: UInt64?
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func place(_ next: Mark, at pixel: PixelPoint, pointer: NSPoint, on paper: Paper) {
        let editor = paper.editor
        let target = next.frame(at: pixel, zoom: editor.zoom,
                                viewport: paper.enclosingScrollView?.contentView.bounds ?? paper.bounds,
                                bounds: paper.bounds, pointer: pointer)
        if frame != target {
            frame = target
            needsDisplay = true
        }
        if revision != editor.revision {
            revision = editor.revision
            needsDisplay = true
        }
        let origin = editor.monochrome ? PixelPoint(Int(target.minX) / editor.zoom,
                                                  Int(target.minY) / editor.zoom) : nil
        guard mark != next || patternOrigin != origin else { return }
        mark = next
        patternOrigin = origin
        needsDisplay = true
        var mask: Bitmap
        switch next {
        case .brush(let tip, let size, let ink):
            mask = Bitmap(width: size, height: size, color: 0)
            let center = PixelPoint(size / 2, size / 2)
            mask.line(center, center, color: ink, size: size, tip: tip)
        case .eraser(let size, let paper):
            mask = Bitmap(width: size, height: size, color: paper)
        case .magnifier, .contrast:
            stamp = nil
            return
        }
        if let origin { mask.makeMonochrome(patterned: true, origin: origin) }
        stamp = mask.cgImage
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext, let mark else { return }
        c.setShouldAntialias(false)
        c.interpolationQuality = .none
        if let stamp {
            c.saveGState()
            c.translateBy(x: 0, y: bounds.height)
            c.scaleBy(x: 1, y: -1)
            c.draw(stamp, in: bounds)
            c.restoreGState()
            if case .brush = mark { return }
            c.setStrokeColor(NSColor.black.cgColor)
            c.stroke(bounds.insetBy(dx: 0.5, dy: 0.5), width: 1)
            return
        }

        // A system cursor cannot invert pixels. Read just the few points
        // under the moving marks, or the perimeter of the zoom frame.
        guard let editor = (superview as? Paper)?.editor else { return }
        let zoom = editor.zoom
        func invert(_ x: Int, _ y: Int) {
            let px = Int(frame.minX) + x, py = Int(frame.minY) + y
            let ink = editor.image[px / zoom, py / zoom] ^ 0x00ffffff
            c.setFillColor(red: CGFloat((ink >> 16) & 255) / 255,
                           green: CGFloat((ink >> 8) & 255) / 255,
                           blue: CGFloat(ink & 255) / 255, alpha: 1)
            c.fill(CGRect(x: x, y: y, width: 1, height: 1))
        }
        if case .contrast(let tool) = mark {
            for p in LegacyCursor.drawing(for: tool).inverse { invert(p.x, p.y) }
        } else {
            let right = Int(bounds.width) - 1, bottom = Int(bounds.height) - 1
            for x in 0...right {
                invert(x, 0)
                invert(x, bottom)
            }
            for y in 0...bottom {
                invert(0, y)
                invert(right, y)
            }
        }
    }
}
