import AppKit
import PaintCore

/// The gray margin and canvas handles sit outside the bitmap's coordinate system.
final class LegacyPaperFrame: NSView {
    let paper: Paper
    private var handlesVisible = false
    private var drag: Handle?
    private let guide = Guide()

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(paper: Paper) {
        self.paper = paper
        super.init(frame: .zero)
        addSubview(paper)
        paper.setFrameOrigin(NSPoint(x: 3, y: 3))
        fitPaper()
    }

    required init?(coder: NSCoder) { nil }

    func fitPaper() {
        setFrameSize(NSSize(width: paper.bounds.width + 6, height: paper.bounds.height + 6))
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }

    func updateHandles() {
        let editor = paper.editor
        let visible = editor.selection == nil && editor.marquee == nil && editor.textDraft == nil
        if visible != handlesVisible {
            handlesVisible = visible
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
        }
    }

    private struct Handle {
        let frame: NSRect
        let horizontal, vertical: Bool
        var active: Bool { horizontal || vertical }
    }

    private var handles: [Handle] {
        guard handlesVisible else { return [] }
        var result: [Handle] = []
        let xs = [0, floor(bounds.midX) - 1, bounds.maxX - 3]
        let ys = [0, floor(bounds.midY) - 1, bounds.maxY - 3]
        for (i, x) in xs.enumerated() {
            for (j, y) in ys.enumerated() where i != 1 || j != 1 {
                result.append(Handle(frame: NSRect(x: x, y: y, width: 3, height: 3),
                                     horizontal: i == 2 && j != 0, vertical: j == 2 && i != 0))
            }
        }
        return result
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(LegacyStyle.shadow).setFill()
        dirtyRect.fill()
        for handle in handles {
            NSColor(LegacyStyle.blue).setFill()
            handle.frame.fill()
            if !handle.active {
                NSColor.white.setFill()
                NSRect(x: handle.frame.minX + 1, y: handle.frame.minY + 1, width: 2, height: 2).fill()
            }
        }
    }

    override func resetCursorRects() {
        for handle in handles where handle.active {
            let cursor: NSCursor = handle.horizontal && handle.vertical ? .crosshair :
                (handle.horizontal ? .resizeLeftRight : .resizeUpDown)
            addCursorRect(handle.frame, cursor: cursor)
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard paper.editor.canPresent, !paper.editor.hasActiveGesture,
              let handle = handles.first(where: { $0.active && $0.frame.contains(point) }) else { return }
        drag = handle
        window?.makeFirstResponder(self)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let drag, let scroll = enclosingScrollView else { return }
        let editor = paper.editor
        let point = paper.convert(event.locationInWindow, from: nil)
        let zoom = CGFloat(editor.zoom)
        let width = drag.horizontal ? max(1, Int(floor(point.x / zoom))) : editor.image.width
        let height = drag.vertical ? max(1, Int(floor(point.y / zoom))) : editor.image.height
        guard Bitmap.isValidSize(width: width, height: height) else {
            editor.canvasPreviewSize = nil
            guide.removeFromSuperview()
            return
        }
        let size = CGSize(width: width, height: height)
        editor.canvasPreviewSize = size
        if guide.superview == nil { scroll.addSubview(guide) }
        guide.frame = scroll.contentView.frame
        guide.outline = paper.convert(NSRect(origin: .zero, size: CGSize(width: size.width * zoom,
                                                                         height: size.height * zoom)), to: guide)
    }

    override func mouseUp(with event: NSEvent) {
        guard drag != nil else { return }
        let editor = paper.editor
        let size = editor.canvasPreviewSize
        endDrag()
        if let size, editor.canPresent {
            editor.setAttributes(width: Int(size.width), height: Int(size.height), monochrome: editor.monochrome)
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { endDrag() }
        else { super.keyDown(with: event) }
    }

    override func rightMouseDown(with event: NSEvent) {
        if drag != nil { endDrag() }
    }

    private func endDrag() {
        drag = nil
        guide.removeFromSuperview()
        paper.editor.canvasPreviewSize = nil
        paper.focusEditor()
    }

    private final class Guide: NSView {
        var outline = NSRect.zero { didSet { needsDisplay = true } }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func draw(_ dirtyRect: NSRect) {
            let path = NSBezierPath(rect: outline.insetBy(dx: 0.5, dy: 0.5))
            NSColor(LegacyStyle.face).setStroke()
            path.stroke()
            NSColor(LegacyStyle.shadow).setStroke()
            path.setLineDash([1, 1], count: 2, phase: 0)
            path.stroke()
        }
    }
}
